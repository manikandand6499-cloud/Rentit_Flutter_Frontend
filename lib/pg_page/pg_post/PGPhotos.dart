import 'dart:io';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:rentit/pg_page/pg_post/PGContactDetailsScreen.dart';
import 'package:shared_preferences/shared_preferences.dart';

class PGPhotosScreen extends StatefulWidget {
  const PGPhotosScreen({super.key});

  @override
  State<PGPhotosScreen> createState() => _PGPhotosScreenState();
}

class _PGPhotosScreenState extends State<PGPhotosScreen> {
  final String API_BASE = "https://rentit-vp5s.onrender.com";

  List<File> images = [];
  File? video;
  bool loading = false;

  final ImagePicker _picker = ImagePicker();

  Future<void> pickImages() async {
    final List<XFile> picked = await _picker.pickMultiImage();
    if (picked.isEmpty) return;

    if (picked.length > 6) {
      showSnack("Maximum 6 images allowed");
      return;
    }

    setState(() {
      images = picked.map((x) => File(x.path)).toList();
    });
  }

  Future<void> pickVideo() async {
    final XFile? picked = await _picker.pickVideo(source: ImageSource.gallery);
    if (picked != null) {
      setState(() => video = File(picked.path));
    }
  }

  void removeImage(int index) {
    setState(() => images.removeAt(index));
  }

  void removeVideo() {
    setState(() => video = null);
  }

  Future<void> uploadImages(int propertyId, String token) async {
    final request = http.MultipartRequest(
      "POST",
      Uri.parse("$API_BASE/property/$propertyId/upload-images"),
    );

    request.headers["Authorization"] = "Bearer $token";

    for (final file in images) {
      final bytes = await file.readAsBytes(); // ✅ correct

      request.files.add(
        http.MultipartFile.fromBytes(
          "files", // ✅ MUST MATCH BACKEND
          bytes,
          filename: file.path.split("/").last,
        ),
      );
    }

    final response = await request.send();

    print("STATUS CODE: ${response.statusCode}");

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception("Image upload failed: ${response.statusCode}");
    }

    print("✅ Images uploaded successfully");
  }

  Future<void> uploadVideo(int propertyId, String token) async {
    if (video == null) return;

    final request = http.MultipartRequest(
      "POST",
      Uri.parse("$API_BASE/property/$propertyId/upload-video"),
    );

    request.headers["Authorization"] = "Bearer $token";

    final bytes = await video!.readAsBytes();

    request.files.add(
      http.MultipartFile.fromBytes(
        "file", // ✅ correct
        bytes,
        filename: video!.path.split("/").last,
      ),
    );

    final response = await request.send();

    print("VIDEO STATUS: ${response.statusCode}");
    
    final respStr = await response.stream.bytesToString();

    print("VIDEO RESPONSE: $respStr");

    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw Exception("Video upload failed");
    }
  }

  Future<void> handleNext() async {
    try {
      if (!mounted) return;
      setState(() => loading = true);

      final prefs = await SharedPreferences.getInstance();
      final propertyId = prefs.getInt("propertyId");
      final token = prefs.getString("token");

      if (propertyId == null) {
        if (mounted) showSnack("Property ID missing");
        return;
      }

      await uploadImages(propertyId, token ?? "");

      if (video != null) {
        await uploadVideo(propertyId, token ?? "");
      }

      // ✅ SAFE NAVIGATION
      if (!mounted) return;

      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const PGContactDetailsScreen()),
      );
    } catch (e) {
      if (mounted) {
        showSnack("Upload failed: $e");
      }
    } finally {
      if (mounted) {
        setState(() => loading = false);
      }
    }
  }

  void showSnack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xfff3f4f6),
      appBar: AppBar(
        title: const Text("Post Property — Photos"),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 1,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // SECTION: IMAGES
            const Text(
              "Property Photos",
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            const Text(
              "Upload up to 6 photos (JPG, PNG, WebP · max 10 MB each)",
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),
            const SizedBox(height: 12),

            // IMAGE GRID
            Container(
              decoration: BoxDecoration(
                border: Border.all(
                  color: const Color(0xffbbbbbb),
                  style: BorderStyle.solid,
                  width: 1.5,
                ),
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
                  final hasFile = i < images.length;
                  return Container(
                    decoration: BoxDecoration(
                      color: const Color(0xffe5e7eb),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: hasFile
                        ? Stack(
                            fit: StackFit.expand,
                            children: [
                              Image.file(images[i], fit: BoxFit.cover),
                              Positioned(
                                top: 4,
                                right: 4,
                                child: GestureDetector(
                                  onTap: () => removeImage(i),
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
                            child: Icon(
                              Icons.add,
                              color: Colors.grey,
                              size: 28,
                            ),
                          ),
                  );
                },
              ),
            ),

            const SizedBox(height: 10),

            // UPLOAD IMAGES BUTTON
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: pickImages,
                icon: const Icon(Icons.upload_file, color: Color(0xff0f766e)),
                label: const Text(
                  "Upload Photos",
                  style: TextStyle(color: Color(0xff0f766e)),
                ),
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: Color(0xff0f766e)),
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
            ),

            const SizedBox(height: 30),

            // SECTION: VIDEO
            const Text(
              "Property Video",
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            const Text(
              "Upload 1 video (MP4 · max 30 MB)",
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),
            const SizedBox(height: 12),

            // VIDEO PREVIEW
            Container(
              height: 180,
              width: double.infinity,
              decoration: BoxDecoration(
                border: Border.all(
                  color: const Color(0xffbbbbbb),
                  style: BorderStyle.solid,
                  width: 1.5,
                ),
                borderRadius: BorderRadius.circular(8),
                color: const Color(0xffe5e7eb),
              ),
              child: video != null
                  ? Stack(
                      children: [
                        Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(
                                Icons.videocam,
                                size: 48,
                                color: Color(0xff0f766e),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                video!.path.split("/").last,
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: Colors.black87,
                                ),
                                textAlign: TextAlign.center,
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
                          Icon(
                            Icons.play_circle_outline,
                            size: 48,
                            color: Colors.grey,
                          ),
                          SizedBox(height: 8),
                          Text(
                            "No video uploaded yet",
                            style: TextStyle(color: Colors.grey),
                          ),
                        ],
                      ),
                    ),
            ),

            const SizedBox(height: 10),

            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: pickVideo,
                icon: const Icon(Icons.upload_file, color: Color(0xff0f766e)),
                label: const Text(
                  "Upload Video",
                  style: TextStyle(color: Color(0xff0f766e)),
                ),
                style: OutlinedButton.styleFrom(
                  side: const BorderSide(color: Color(0xff0f766e)),
                  padding: const EdgeInsets.symmetric(vertical: 13),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
              ),
            ),

            const SizedBox(height: 30),

            // NEXT STEP BUTTON
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: loading ? null : handleNext,
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  backgroundColor: const Color(0xff0f766e),
                ),
                child: Text(
                  loading ? "Uploading..." : "Next Step",
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
