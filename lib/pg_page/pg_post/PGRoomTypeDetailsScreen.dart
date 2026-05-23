// PGRoomTypeDetailsScreen.dart

import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:rentit/pg_page/pg_post/PGPropertyDetailsScreen.dart';
import 'package:shared_preferences/shared_preferences.dart';

class PGRoomTypeDetailsScreen extends StatefulWidget {
  final String selectedCity;

  const PGRoomTypeDetailsScreen({super.key, required this.selectedCity});

  @override
  State<PGRoomTypeDetailsScreen> createState() =>
      _PGRoomTypeDetailsScreenState();
}

class _PGRoomTypeDetailsScreenState extends State<PGRoomTypeDetailsScreen> {
  final String API_BASE = "http://10.128.3.103:5000";

  List<Map<String, dynamic>> rooms = [];
  bool loading = false;
  int currentStep = 1; // ✅ Property details active
  // ✅ Controllers for rent & deposit fields
  final Map<int, TextEditingController> rentControllers = {};
  final Map<int, TextEditingController> depositControllers = {};

  static Map<String, dynamic> _emptyRoom() => {
    "sharing": "",
    "rent": null,
    "deposit": null,
    "amenities": <String>[],
  };

  final List<String> sharingOptions = [
    "Single room",
    "Double sharing",
    "Three sharing",
    "Four sharing",
  ];

  final List<Map<String, dynamic>> steps = [
    {"label": "Basic"},
    {"label": "Property details"},
    {"label": "Amenities"},
    {"label": "Price details"},
    {"label": "Photos"},
    {"label": "Contact"},
    {"label": "Verify"},
  ];

  final List<Map<String, dynamic>> amenitiesList = [
    {"label": "Cupboard", "icon": Icons.door_sliding_outlined},
    {"label": "AC", "icon": Icons.ac_unit},
    {"label": "Attached\nBathroom", "icon": Icons.bathroom_outlined},
    {"label": "Bedding", "icon": Icons.bed_outlined},
    {"label": "TV", "icon": Icons.tv_outlined},
  ];

  // ── Lifecycle ─────────────────────────────
  @override
  void initState() {
    super.initState();
    loadExistingData();
    loadExistingData();
  }

  @override
  void dispose() {
    // Dispose all controllers to avoid memory leaks
    for (final c in rentControllers.values) {
      c.dispose();
    }
    for (final c in depositControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  // ── Helpers ───────────────────────────────
  void _initControllers(List<Map<String, dynamic>> roomList) {
    // Dispose old ones first
    for (final c in rentControllers.values) {
      c.dispose();
    }
    for (final c in depositControllers.values) {
      c.dispose();
    }
    rentControllers.clear();
    depositControllers.clear();

    for (int i = 0; i < roomList.length; i++) {
      rentControllers[i] = TextEditingController(
        text: roomList[i]["rent"]?.toString() ?? "",
      );
      depositControllers[i] = TextEditingController(
        text: roomList[i]["deposit"]?.toString() ?? "",
      );
    }
  }

  void _addEmptyRoomControllers(int index) {
    rentControllers[index] = TextEditingController();
    depositControllers[index] = TextEditingController();
  }

  void _removeRoomControllers(int index) {
    rentControllers[index]?.dispose();
    depositControllers[index]?.dispose();
    rentControllers.remove(index);
    depositControllers.remove(index);

    // Re-index controllers after removal
    final Map<int, TextEditingController> newRent = {};
    final Map<int, TextEditingController> newDeposit = {};
    for (int i = 0; i < rooms.length; i++) {
      newRent[i] =
          rentControllers[i > index ? i + 1 : i] ??
          TextEditingController(text: rooms[i]["rent"]?.toString() ?? "");
      newDeposit[i] =
          depositControllers[i > index ? i + 1 : i] ??
          TextEditingController(text: rooms[i]["deposit"]?.toString() ?? "");
    }
    rentControllers
      ..clear()
      ..addAll(newRent);
    depositControllers
      ..clear()
      ..addAll(newDeposit);
  }

  // ── API: Load existing data ───────────────
  Future<void> loadExistingData() async {
    final prefs = await SharedPreferences.getInstance();
    final propertyId = prefs.getInt("propertyId");
    final token = prefs.getString("token");

    if (propertyId == null || token == null) {
      setState(() {
        rooms = [_emptyRoom()];
        _initControllers(rooms);
      });
      return;
    }

    try {
      final res = await http.get(
        Uri.parse("$API_BASE/property/$propertyId"),
        headers: {"Authorization": "Bearer $token"},
      );

      if (!mounted) return;

      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);

        if (data["roomType"] != null &&
            data["roomType"] is List &&
            (data["roomType"] as List).isNotEmpty) {
          final loadedRooms = List<Map<String, dynamic>>.from(
            (data["roomType"] as List).map(
              (room) => {
                "sharing": room["sharing"] ?? "",
                "rent": room["rent"],
                "deposit": room["deposit"],
                "amenities": List<String>.from(room["amenities"] ?? []),
              },
            ),
          );

          setState(() {
            rooms = loadedRooms;
            _initControllers(rooms); // ✅ Prefill TextFields
          });
        } else {
          setState(() {
            rooms = [_emptyRoom()];
            _initControllers(rooms);
          });
        }
      } else {
        setState(() {
          rooms = [_emptyRoom()];
          _initControllers(rooms);
        });
      }
    } catch (e) {
      debugPrint("❌ loadExistingData error: $e");
      if (mounted) {
        setState(() {
          rooms = [_emptyRoom()];
          _initControllers(rooms);
        });
      }
    }
  }

  // ── API: Save & Navigate ──────────────────
  Future<void> handleNext() async {
    final prefs = await SharedPreferences.getInstance();
    final propertyId = prefs.getInt("propertyId");
    final token = prefs.getString("token");

    if (token == null) {
      debugPrint("❌ token missing");
      return;
    }
    if (propertyId == null) {
      debugPrint("❌ propertyId missing");
      return;
    }

    final validRooms = rooms
        .where(
          (room) =>
              room["sharing"] != "" &&
              room["rent"] != null &&
              room["deposit"] != null,
        )
        .toList();

    if (validRooms.isEmpty) {
      debugPrint("❌ No valid rooms");
      return;
    }

    try {
      setState(() => loading = true);

      debugPrint("======== DEBUG START ========");
      debugPrint("TOKEN: $token");
      debugPrint("PROPERTY ID: $propertyId");
      debugPrint("VALID ROOMS: $validRooms");

      final response = await http.put(
        Uri.parse("$API_BASE/property/$propertyId/details"),
        headers: {
          "Authorization": "Bearer $token",
          "Content-Type": "application/json",
        },
        body: jsonEncode({"roomType": validRooms}),
      );

      debugPrint("STATUS: ${response.statusCode}");
      debugPrint("BODY: ${response.body}");

      if (!mounted) return;

      if (response.statusCode == 200) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) =>
                PGPropertyDetailsScreen(selectedCity: widget.selectedCity),
          ),
        );
      } else {
        debugPrint("❌ Save failed: ${response.body}");
      }
    } catch (e) {
      debugPrint("❌ handleNext error: $e");
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  // ── Available sharing options ─────────────
  List<String> getAvailableOptions(int currentIndex) {
    return sharingOptions.where((option) {
      for (int i = 0; i < rooms.length; i++) {
        if (i != currentIndex && rooms[i]["sharing"] == option) return false;
      }
      return true;
    }).toList();
  }

  // ── Toggle amenity ────────────────────────
  void toggleAmenity(int index, String amenity) {
    final list = rooms[index]["amenities"] as List<String>;
    setState(() {
      if (list.contains(amenity)) {
        list.remove(amenity);
      } else {
        list.add(amenity);
      }
    });
  }

  // ── Step Pills ────────────────────────────
  /// Step pill row (scrollable)
  // Widget _stepPills() {
  //   return SingleChildScrollView(
  //     scrollDirection: Axis.horizontal,
  //     padding: const EdgeInsets.fromLTRB(16, 16, 0, 0),
  //     child: Row(
  //       children: steps.asMap().entries.map((entry) {
  //         final i = entry.key;
  //         final label = entry.value["label"] as String;
  //         final isCurrent = i == currentStep;
  //         final isCompleted = i < currentStep;

  //         Color bg;
  //         Color fg;
  //         if (isCurrent) {
  //           bg = const Color(0xff2F4253);
  //           fg = Colors.white;
  //         } else if (isCompleted) {
  //           bg = const Color.fromARGB(255, 193, 223, 249);
  //           fg = Colors.white;
  //         } else {
  //           bg = const Color(0xffBCC9C6);
  //           fg = const Color(0xff555555);
  //         }

  //         return Container(
  //           margin: const EdgeInsets.only(right: 10),
  //           padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
  //           decoration: BoxDecoration(
  //             color: bg,
  //             borderRadius: BorderRadius.circular(30),
  //             border: Border.all(
  //               width: 1.5,
  //               color: isCurrent ? const Color(0xff2F4253) : Colors.transparent,
  //             ),
  //           ),
  //           child: Text(
  //             label,
  //             style: TextStyle(
  //               color: fg,
  //               fontSize: 13,
  //               fontWeight: FontWeight.w500,
  //             ),
  //           ),
  //         );
  //       }).toList(),
  //     ),
  //   );
  // }

  // ── Room Card ─────────────────────────────
  Widget _roomCard(int index) {
    final room = rooms[index];
    final availableOptions = getAvailableOptions(index);

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Room N + Delete
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                "Room ${index + 1}",
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
              ),
              if (index != 0)
                GestureDetector(
                  onTap: () {
                    setState(() {
                      rooms.removeAt(index);
                      _removeRoomControllers(index);
                    });
                  },
                  child: const Text(
                    "Delete",
                    style: TextStyle(
                      color: Color(0xff2f4253),
                      fontWeight: FontWeight.w500,
                      fontSize: 13,
                    ),
                  ),
                ),
            ],
          ),

          const SizedBox(height: 12),
          const Text(
            "Room Type",
            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
          ),
          const SizedBox(height: 10),

          // Sharing grid 2 columns
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            childAspectRatio: 3.2,
            children: availableOptions.map((type) {
              final selected = room["sharing"] == type;
              return GestureDetector(
                onTap: () {
                  setState(() {
                    room["sharing"] = type;
                    for (int i = index + 1; i < rooms.length; i++) {
                      if (!getAvailableOptions(
                        i,
                      ).contains(rooms[i]["sharing"])) {
                        rooms[i]["sharing"] = "";
                      }
                    }
                  });
                },
                child: Container(
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    color: selected ? const Color(0xff2f4253) : Colors.white,
                    border: Border.all(
                      color: selected
                          ? const Color(0xff2f4253)
                          : Colors.grey.shade300,
                    ),
                  ),
                  child: Text(
                    type,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: selected ? Colors.white : Colors.black87,
                    ),
                  ),
                ),
              );
            }).toList(),
          ),

          const SizedBox(height: 20),

          const Text(
            "Rent",
            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
          ),
          const SizedBox(height: 8),

          // ✅ Rent field with controller
          _rupeeField(
            hint: "₹ 10000",
            helperText: "₹10,000 per month",
            controller: rentControllers[index],
            onChanged: (v) {
              room["rent"] = v.isEmpty ? null : double.tryParse(v);
            },
          ),

          const SizedBox(height: 16),

          const Text(
            "Deposit",
            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
          ),
          const SizedBox(height: 8),

          // ✅ Deposit field with controller
          _rupeeField(
            hint: "₹ 20000",
            helperText: "₹20,000 deposit",
            controller: depositControllers[index],
            onChanged: (v) {
              room["deposit"] = v.isEmpty ? null : double.tryParse(v);
            },
          ),

          const SizedBox(height: 20),

          const Text(
            "Room Amenities",
            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
          ),
          const SizedBox(height: 12),

          // Amenities grid 3 columns
          GridView.count(
            crossAxisCount: 3,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: 1.1,
            children: amenitiesList.map((amenity) {
              final label = amenity["label"] as String;
              final icon = amenity["icon"] as IconData;
              final selected = (room["amenities"] as List<String>).contains(
                label,
              );

              return GestureDetector(
                onTap: () => toggleAmenity(index, label),
                child: Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: selected
                          ? const Color(0xff2f4253)
                          : Colors.grey.shade300,
                      width: selected ? 1.5 : 1,
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        icon,
                        size: 26,
                        color: selected
                            ? const Color(0xff2f4253)
                            : Colors.grey.shade600,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        label,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 11,
                          color: selected
                              ? const Color(0xff2f4253)
                              : Colors.black87,
                          fontWeight: selected
                              ? FontWeight.w600
                              : FontWeight.normal,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  // ── Rupee Text Field ──────────────────────
  Widget _rupeeField({
    required String hint,
    required String helperText,
    required ValueChanged<String> onChanged,
    TextEditingController? controller, // ✅ Added controller
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          controller: controller, // ✅ Applied controller
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          onChanged: onChanged,
          style: const TextStyle(fontSize: 14),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: TextStyle(color: Colors.grey.shade400, fontSize: 14),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 14,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: Colors.grey.shade300),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: Colors.grey.shade300),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: Color(0xff2f4253)),
            ),
          ),
        ),
        const SizedBox(height: 4),
        Text(
          helperText,
          style: TextStyle(fontSize: 11, color: Colors.grey.shade500),
        ),
      ],
    );
  }

  Widget _progressBar() {
    final totalSteps = steps.length;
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
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(child: _progressBar()),
          const SliverToBoxAdapter(child: SizedBox(height: 12)),

          // Room cards
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: SliverList(
              delegate: SliverChildBuilderDelegate(
                (_, i) => _roomCard(i),
                childCount: rooms.length,
              ),
            ),
          ),

          // Add room button
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            sliver: SliverToBoxAdapter(
              child: OutlinedButton(
                onPressed: rooms.length >= 4
                    ? null
                    : () {
                        setState(() {
                          final newIndex = rooms.length;
                          rooms.add(_emptyRoom());
                          _addEmptyRoomControllers(newIndex); // ✅
                        });
                      },
                style: OutlinedButton.styleFrom(
                  side: BorderSide(color: Colors.grey.shade400),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: Text(
                  rooms.length >= 4 ? "Max 4 rooms added" : "+ Add room",
                  style: TextStyle(
                    color: rooms.length >= 4 ? Colors.grey : Colors.black87,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ),
          ),

          // Next button
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
            sliver: SliverToBoxAdapter(
              child: ElevatedButton(
                onPressed: loading ? null : handleNext,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xff2f4253),
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  elevation: 0,
                ),
                child: Text(
                  loading ? "Saving..." : "Next",
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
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
