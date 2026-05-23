
// // FlatmatePhotos.dart
// import 'dart:io';
// import 'package:flutter/material.dart';
// import 'package:http/http.dart' as http;
// import 'package:image_picker/image_picker.dart';
// import 'package:rentit/screen/Flatmate/FlatmateSchedule.dart';
// import 'package:shared_preferences/shared_preferences.dart';

// class FlatmatePhotosScreen extends StatefulWidget {
//   const FlatmatePhotosScreen({super.key});

//   @override
//   State<FlatmatePhotosScreen> createState() => _FlatmatePhotosScreenState();
// }

// class _FlatmatePhotosScreenState extends State<FlatmatePhotosScreen> {
//   final String API_BASE = "http://10.128.3.103:5000";




// PGPhotosScreen.dart

import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:rentit/pg_page/pg_post/PGContactDetailsScreen.dart';
import 'package:rentit/screen/Flatmate/FlatmateSchedule.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FlatmatePhotosScreen extends StatefulWidget {
  const FlatmatePhotosScreen({super.key});

  @override
  State<FlatmatePhotosScreen> createState() => _FlatmatePhotosScreenState();
}

class _FlatmatePhotosScreenState extends State<FlatmatePhotosScreen> {
  final String API_BASE = "http://10.128.3.103:5000";

  // ✅ Existing images from server (URLs)
  List<String> existingImageUrls = [];
  final int currentStep = 5; // Property details = step 2

  // ✅ Newly picked images (Files)
  List<File> newImages = [];

  File? video;
  String? existingVideoUrl;

  bool loading = false;
  bool loadingData = true;

  final ImagePicker _picker = ImagePicker();

  // ── Lifecycle ─────────────────────────────
  @override
  void initState() {
    super.initState();
    loadExistingData(); // ✅ Load saved images on screen open
  }

  // ── API: Load existing photos ─────────────
  Future<void> loadExistingData() async {
    final prefs = await SharedPreferences.getInstance();
    final flatmateId =
    prefs.getInt("flatmateId");
    final token = prefs.getString("token");

    if (flatmateId == null || token == null) {
      debugPrint("❌ flatmateId or token missing");
      setState(() => loadingData = false);
      return;
    }

    try {
      final res = await http.get(
        Uri.parse("$API_BASE/flatmate/$flatmateId"),
        headers: {"Authorization": "Bearer $token"},
      );

      debugPrint("📦 PHOTOS RESPONSE: ${res.body}");

      if (!mounted) return;

      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);

        setState(() {
          // ✅ Load existing image URLs
          if (data["images"] != null && data["images"] is List) {
            existingImageUrls = List<String>.from(
              data["images"].map((e) => e.toString()),
            );
          }

          // ✅ Load existing video URL
          if (data["video"] != null && data["video"].toString().isNotEmpty) {
            existingVideoUrl = data["video"].toString();
          }

          loadingData = false;
        });
      } else {
        debugPrint("❌ Load failed: ${res.statusCode}");
        setState(() => loadingData = false);
      }
    } catch (e) {
      debugPrint("❌ loadExistingData error: $e");
      if (mounted) setState(() => loadingData = false);
    }
  }

  // ── Total images count ────────────────────
  int get totalImageCount => existingImageUrls.length + newImages.length;

  // ── Pick images ───────────────────────────
  Future<void> pickImages() async {
    final int remaining = 6 - totalImageCount;
    if (remaining <= 0) {
      showSnack("Maximum 6 images allowed");
      return;
    }

    final List<XFile> picked = await _picker.pickMultiImage();
    if (picked.isEmpty) return;

    final List<XFile> limited = picked.length > remaining
        ? picked.sublist(0, remaining)
        : picked;

    if (picked.length > remaining) {
      showSnack(
        "Only $remaining more image(s) can be added. Extra images ignored.",
      );
    }

    setState(() {
      newImages.addAll(limited.map((x) => File(x.path)));
    });
  }

  // ── Pick video ────────────────────────────
  Future<void> pickVideo() async {
    final XFile? picked = await _picker.pickVideo(source: ImageSource.gallery);
    if (picked != null) {
      setState(() {
        video = File(picked.path);
        existingVideoUrl = null; // replaced by new file
      });
    }
  }

  // ── Remove image ──────────────────────────
  void removeExistingImage(int index) {
    setState(() => existingImageUrls.removeAt(index));
  }

  void removeNewImage(int index) {
    setState(() => newImages.removeAt(index));
  }

  // ── Remove video ──────────────────────────
  void removeVideo() {
    setState(() {
      video = null;
      existingVideoUrl = null;
    });
  }

  // ── Upload new images ─────────────────────
Future<void> uploadImages(
  int flatmateId,
  String token,
)async {

  final request = http.MultipartRequest(
    "POST",
    Uri.parse(
      "$API_BASE/flatmate/$flatmateId/upload-images",
    ),
  );

  request.headers["Authorization"] =
      "Bearer $token";

  // IMPORTANT
  // Existing images also send pannum
  request.fields["existingImages"] =
      jsonEncode(existingImageUrls);

  for (final file in newImages) {

    request.files.add(
      await http.MultipartFile.fromPath(
        "files",
        file.path,
      ),
    );
  }

  final response = await request.send();

  final body =
      await response.stream.bytesToString();

  debugPrint(
    "IMAGE STATUS: ${response.statusCode}",
  );

  debugPrint(
    "IMAGE RESPONSE: $body",
  );

  if (response.statusCode < 200 ||
      response.statusCode >= 300) {

    throw Exception(
      "Image upload failed",
    );
  }
}
  // ── Upload video ──────────────────────────
 Future<void> uploadVideo(
  int flatmateId,
  String token,
)async {

  if (video == null) return;

  final request = http.MultipartRequest(
    "POST",
    Uri.parse(
      "$API_BASE/flatmate/$flatmateId/upload-video",
    ),
  );

  request.headers["Authorization"] =
      "Bearer $token";

  request.files.add(
    await http.MultipartFile.fromPath(
      "file",
      video!.path,
    ),
  );

  final response = await request.send();

  final body =
      await response.stream.bytesToString();

  debugPrint(
    "VIDEO STATUS: ${response.statusCode}",
  );

  debugPrint(
    "VIDEO RESPONSE: $body",
  );

  if (response.statusCode < 200 ||
      response.statusCode >= 300) {

    throw Exception(
      "Video upload failed",
    );
  }
}

  // ── Handle Next ───────────────────────────
  Future<void> handleNext() async {
    final prefs = await SharedPreferences.getInstance();
    final flatmateId =
    prefs.getInt("flatmateId");
    final token = prefs.getString("token");

    if (token == null) {
      showSnack("Session expired. Please login again.");
      return;
    }
    if (flatmateId == null || token == null) {
      showSnack("Flatmate ID missing.");
      return;
    }

    try {
      setState(() => loading = true);

      // Upload only newly picked images
      if (newImages.isNotEmpty) {
        await uploadImages(flatmateId, token);
      }

      // Upload video only if a new one was picked
      if (video != null) {
        await uploadVideo(flatmateId, token);
      }

      if (!mounted) return;

      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const FlatmateScheduleForm()),
      );
    } catch (e) {
      debugPrint("❌ handleNext error: $e");
      if (mounted) showSnack("Upload failed: $e");
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  // ── Snackbar ──────────────────────────────
  void showSnack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  final List<Map<String, dynamic>> steps1 = [
    {"label": "Basic", "index": 0},
    {"label": "Property details", "index": 1},
    {"label": "Amenities", "index": 2},
    {"label": "Price details", "index": 3},
    {"label": "Photos", "index": 4},
    {"label": "Contact", "index": 5},
    {"label": "Verify", "index": 6},
  ];

  // ── Progress Card ─────────────────────────────────────────────────────────
  Widget _progressBar() {
    final totalSteps = steps1.length;
    final current = currentStep + 1;
    final pct = currentStep == 0 ? 0.0 : currentStep / (totalSteps - 1);

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Color(0xffffffff),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            /// 🔹 Top Row
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                /// LEFT TEXT
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      "PROGRESS",
                      style: TextStyle(
                        fontSize: 11,
                        color: Color(0xff3D4947),
                        letterSpacing: 1,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Text(
                          "${(pct * 100).round()}%",
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            color: Color(0xff2f4253),
                          ),
                        ),
                        const SizedBox(width: 6),
                        const Text(
                          "Completed",
                          style: TextStyle(fontSize: 14, color: Colors.black54),
                        ),
                      ],
                    ),
                  ],
                ),

                /// RIGHT CIRCLE INDICATOR
                SizedBox(
                  width: 50,
                  height: 50,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      CircularProgressIndicator(
                        value: pct,
                        strokeWidth: 5,
                        backgroundColor: const Color(0xffe5e7eb),
                        color: const Color(0xff2f4253),
                      ),
                      Text(
                        "$current/$totalSteps",
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ── Step Pills ────────────────────────────
  Widget _stepPills() {
    final visibleSteps = [
      "Room Details",
      "Locality details",
      "Amenities",
      "Photos",
      "Contact",
    ];
    const activeIndex = 3; // "Photos"

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Row(
        children: visibleSteps.asMap().entries.map((entry) {
          final i = entry.key;
          final label = entry.value;
          final isCurrent = i == activeIndex;
          final isCompleted = i < activeIndex;

          Color bg;
          Color fg;
          BorderSide border;

          if (isCurrent) {
            bg = const Color(0xff2f4253);
            fg = Colors.white;
            border = BorderSide.none;
          } else if (isCompleted) {
            bg = const Color(0xffe6f4f1);
            fg = const Color(0xff2f4253);
            border = const BorderSide(color: Color(0xff2f4253), width: 1);
          } else {
            bg = Colors.grey.shade100;
            fg = Colors.grey.shade500;
            border = BorderSide(color: Colors.grey.shade300, width: 1);
          }

          return Container(
            margin: const EdgeInsets.only(right: 10),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(30),
              border: Border.fromBorderSide(border),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (isCompleted) ...[
                  const Icon(
                    Icons.check_circle,
                    size: 13,
                    color: Color(0xff2f4253),
                  ),
                  const SizedBox(width: 4),
                ],
                Text(
                  label,
                  style: TextStyle(
                    color: fg,
                    fontSize: 12,
                    fontWeight: isCurrent ? FontWeight.w600 : FontWeight.w500,
                  ),
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  // ── Image Grid ────────────────────────────
  Widget _imageGrid() {
    // Combine existing URLs + new files into a unified list of 6 slots
    final List<dynamic> allImages = [...existingImageUrls, ...newImages];

    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: const Color(0xffbbbbbb), width: 1.5),
        borderRadius: BorderRadius.circular(8),
      ),
      padding: const EdgeInsets.all(12),
      child: GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 3,
          crossAxisSpacing: 8,
          mainAxisSpacing: 8,
          childAspectRatio: 1,
        ),
        itemCount: 6,
        itemBuilder: (context, i) {
          final hasImage = i < allImages.length;
          final isExisting = hasImage && allImages[i] is String;
          final isNew = hasImage && allImages[i] is File;

          return Container(
            decoration: BoxDecoration(
              color: const Color(0xffe5e7eb),
              borderRadius: BorderRadius.circular(6),
            ),
            clipBehavior: Clip.antiAlias,
            child: hasImage
                ? Stack(
                    fit: StackFit.expand,
                    children: [
                      // ✅ Show network image for existing, file image for new
                      isExisting
                          ? Image.network(
                              allImages[i] as String,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => const Center(
                                child: Icon(
                                  Icons.broken_image,
                                  color: Colors.grey,
                                ),
                              ),
                            )
                          : Image.file(allImages[i] as File, fit: BoxFit.cover),
                      // Remove button
                      Positioned(
                        top: 4,
                        right: 4,
                        child: GestureDetector(
                          onTap: () {
                            if (isExisting) {
                              removeExistingImage(i);
                            } else if (isNew) {
                              removeNewImage(i - existingImageUrls.length);
                            }
                          },
                          child: Container(
                            width: 22,
                            height: 22,
                            decoration: BoxDecoration(
                              color: Colors.black54,
                              borderRadius: BorderRadius.circular(11),
                            ),
                            child: const Icon(
                              Icons.close,
                              size: 14,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ],
                  )
                : const Center(
                    child: Icon(Icons.add, color: Colors.grey, size: 28),
                  ),
          );
        },
      ),
    );
  }

  // ── Video Preview ─────────────────────────
  Widget _videoPreview() {
    final hasVideo = video != null || existingVideoUrl != null;
    final videoName = video != null
        ? video!.path.split("/").last
        : existingVideoUrl != null
        ? existingVideoUrl!.split("/").last
        : "";

    return Container(
      height: 180,
      width: double.infinity,
      decoration: BoxDecoration(
        border: Border.all(color: const Color(0xffbbbbbb), width: 1.5),
        borderRadius: BorderRadius.circular(8),
        color: const Color(0xffe5e7eb),
      ),
      child: hasVideo
          ? Stack(
              children: [
                Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.videocam,
                        size: 48,
                        color: Color(0xff2f4253),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        videoName,
                        style: const TextStyle(
                          fontSize: 13,
                          color: Colors.black87,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      if (existingVideoUrl != null && video == null)
                        const Padding(
                          padding: EdgeInsets.only(top: 4),
                          child: Text(
                            "Saved video",
                            style: TextStyle(
                              fontSize: 11,
                              color: Colors.black45,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                Positioned(
                  top: 8,
                  right: 8,
                  child: GestureDetector(
                    onTap: removeVideo,
                    child: Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: Colors.black54,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Icon(
                        Icons.close,
                        size: 16,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ],
            )
          : const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.play_circle_outline, size: 48, color: Colors.grey),
                  SizedBox(height: 8),
                  Text(
                    "No video uploaded yet",
                    style: TextStyle(color: Colors.grey),
                  ),
                ],
              ),
            ),
    );
  }

  // ── Build ─────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xfff3f4f6),
      appBar: AppBar(
        title: const Text(
          "Post property",
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.normal),
        ),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0,
        surfaceTintColor: Colors.white,
        leading: const BackButton(color: Colors.black),
      ),
      body: loadingData
          ? const Center(
              child: CircularProgressIndicator(color: Color(0xff2f4253)),
            )
          : CustomScrollView(
              slivers: [
                // Progress
                SliverToBoxAdapter(child: _progressBar()),

                // Step pills
                // SliverToBoxAdapter(child: _stepPills()),

                // const SliverToBoxAdapter(child: SizedBox(height: 20)),
                SliverPadding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  sliver: SliverList(
                    delegate: SliverChildListDelegate([
                      // ── Photos Section ────────────────────
                      const Text(
                        "Property Photos",
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        "Upload up to 6 photos  •  ${totalImageCount}/6 added",
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.grey,
                        ),
                      ),
                      const SizedBox(height: 12),

                      _imageGrid(),

                      const SizedBox(height: 10),

                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: totalImageCount >= 6 ? null : pickImages,
                          icon: const Icon(
                            Icons.upload_file,
                            color: Color(0xff2f4253),
                          ),
                          label: const Text(
                            "Upload Photos",
                            style: TextStyle(color: Color(0xff2f4253)),
                          ),
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(color: Color(0xff2f4253)),
                            padding: const EdgeInsets.symmetric(vertical: 13),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(height: 30),

                      // ── Video Section ──────────────────────
                      const Text(
                        "Property Video",
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        "Upload 1 video (MP4 · max 30 MB)",
                        style: TextStyle(fontSize: 12, color: Colors.grey),
                      ),
                      const SizedBox(height: 12),

                      _videoPreview(),

                      const SizedBox(height: 10),

                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: pickVideo,
                          icon: const Icon(
                            Icons.upload_file,
                            color: Color(0xff2f4253),
                          ),
                          label: const Text(
                            "Upload Video",
                            style: TextStyle(color: Color(0xff2f4253)),
                          ),
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(color: Color(0xff2f4253)),
                            padding: const EdgeInsets.symmetric(vertical: 13),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(height: 30),
                    ]),
                  ),
                ),

                // ── Next Button ───────────────────────────
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
                  sliver: SliverToBoxAdapter(
                    child: ElevatedButton(
                      onPressed: loading ? null : handleNext,
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 15),
                        backgroundColor: const Color(0xff2f4253),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        elevation: 0,
                      ),
                      child: Text(
                        loading ? "Uploading..." : "Next Step",
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}
