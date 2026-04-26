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
  final String API_BASE = "https://rentit-vp5s.onrender.com";

  List<Map<String, dynamic>> rooms = [_emptyRoom()];
  bool loading = false;

  static Map<String, dynamic> _emptyRoom() => {
    "sharing": "",
    "rent": "",
    "deposit": "",
    "amenities": <String>[],
  };

  final List<String> sharingOptions = [
    "Single room",
    "Double sharing",
    "Three sharing",
    "4+ sharing",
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

  final int currentStep = 0;

  final List<Map<String, dynamic>> amenitiesList = [
    {"label": "Cupboard", "icon": Icons.door_sliding_outlined},
    {"label": "AC", "icon": Icons.ac_unit},
    {"label": "Attached\nBathroom", "icon": Icons.bathroom_outlined},
    {"label": "Bedding", "icon": Icons.bed_outlined},
    {"label": "TV", "icon": Icons.tv_outlined},
  ];

  List<String> getAvailableOptions(int currentIndex) {
    return sharingOptions.where((option) {
      for (int i = 0; i < rooms.length; i++) {
        if (i != currentIndex && rooms[i]["sharing"] == option) return false;
      }
      return true;
    }).toList();
  }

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

  Future<void> handleNext() async {
    final prefs = await SharedPreferences.getInstance();
    final propertyId = prefs.getInt("propertyId");
    final token = prefs.getString("token");
    try {
      setState(() => loading = true);
      await http.put(
        Uri.parse("$API_BASE/property/$propertyId/details"),
        headers: {
          "Authorization": "Bearer $token",
          "Content-Type": "application/json",
        },
        body: jsonEncode({"roomType": rooms}),
      );
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) =>
              PGPropertyDetailsScreen(selectedCity: widget.selectedCity),
        ),
      );
    } catch (e) {
      debugPrint(e.toString());
    } finally {
      setState(() => loading = false);
    }
  }

  // ── Progress Card ─────────────────────────────────────────────────────────
  Widget _progressCard() {
    final totalSteps = steps.length;
    final pct = currentStep == 0 ? 0.0 : currentStep / (totalSteps - 1);

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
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
                      color: Color(0xff0f766e),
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
                  color: const Color(0xff0f766e),
                ),
                Text(
                  "${currentStep + 1}/$totalSteps",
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
    );
  }

  // ── Step Pills ────────────────────────────────────────────────────────────
  Widget _stepPills() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Row(
        children: steps.asMap().entries.map((entry) {
          final i = entry.key;
          final label = entry.value["label"] as String;
          final isCurrent = i == currentStep;
          final isCompleted = i < currentStep;

          Color bg;
          Color fg;
          if (isCurrent || isCompleted) {
            bg = const Color(0xff0F9D8A);
            fg = Colors.white;
          } else {
            bg = const Color(0xffBCC9C6);
            fg = const Color(0xff555555);
          }

          return Container(
            margin: const EdgeInsets.only(right: 10),
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(30),
              border: Border.all(
                width: 1.5,
                color: isCurrent ? const Color(0xff065C54) : Colors.transparent,
              ),
            ),
            child: Text(
              label,
              style: TextStyle(
                color: fg,
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  // ── Room Card ─────────────────────────────────────────────────────────────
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
                  onTap: () => setState(() => rooms.removeAt(index)),
                  child: const Text(
                    "Delete",
                    style: TextStyle(
                      color: Color(0xff0f766e),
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
                    color: selected ? const Color(0xff0f766e) : Colors.white,
                    border: Border.all(
                      color: selected
                          ? const Color(0xff0f766e)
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
          _rupeeField(
            hint: "₹ 10000",
            helperText: "₹10,000 per month",
            onChanged: (v) => room["rent"] = double.tryParse(v) ?? 0,
          ),

          const SizedBox(height: 16),

          const Text(
            "Deposit",
            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
          ),
          const SizedBox(height: 8),
          _rupeeField(
            hint: "₹ 20000",
            helperText: "₹20,000 deposit",
            onChanged: (v) => room["deposit"] = double.tryParse(v) ?? 0,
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
                          ? const Color(0xff0f766e)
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
                            ? const Color(0xff0f766e)
                            : Colors.grey.shade600,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        label,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 11,
                          color: selected
                              ? const Color(0xff0f766e)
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

  Widget _rupeeField({
    required String hint,
    required String helperText,
    required ValueChanged<String> onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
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
              borderSide: const BorderSide(color: Color(0xff0f766e)),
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
      // ── Single full-page scroll ──────────────────────────────────────────
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(child: _progressCard()),
          SliverToBoxAdapter(child: _stepPills()),
          SliverToBoxAdapter(child: const SizedBox(height: 16)),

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
                    : () => setState(() => rooms.add(_emptyRoom())),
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
                  backgroundColor: const Color(0xff0f766e),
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
