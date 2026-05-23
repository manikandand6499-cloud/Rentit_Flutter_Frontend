// PGAmenitiesScreen.dart

import 'dart:convert';
import 'package:dropdown_button2/dropdown_button2.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class PGAmenitiesScreen extends StatefulWidget {
  const PGAmenitiesScreen({super.key});

  @override
  State<PGAmenitiesScreen> createState() => _PGAmenitiesScreenState();
}

class _PGAmenitiesScreenState extends State<PGAmenitiesScreen> {
  final String API_BASE = "http://10.128.3.103:5000";

  String parking = "";
  bool foodIncluded = false;

  Map<String, bool> foodType = {
    "breakfast": false,
    "lunch": false,
    "dinner": false,
  };

  Map<String, bool> restrictions = {
    "smoking": false,
    "drinking": false,
    "nonVegAllowed": false,
    "girlsEntry": false,
    "loudMusic": false,
  };

  Map<String, bool> amenities = {
    "laundry": false,
    "roomCleaning": false,
    "wifi": false,
    "commonTV": false,
    "lift": false,
    "powerBackup": false,
    "refrigerator": false,
    "mess": false,
  };

  final Map<String, IconData> amenityIcons = {
    "laundry": Icons.local_laundry_service_outlined,
    "roomCleaning": Icons.cleaning_services_outlined,
    "wifi": Icons.wifi,
    "commonTV": Icons.tv_outlined,
    "lift": Icons.elevator_outlined,
    "powerBackup": Icons.bolt_outlined,
    "refrigerator": Icons.kitchen_outlined,
    "mess": Icons.restaurant_outlined,
  };

  final Map<String, String> amenityLabels = {
    "laundry": "Laundry",
    "roomCleaning": "Room cleaning",
    "wifi": "Wifi",
    "commonTV": "Common TV",
    "lift": "Lift",
    "powerBackup": "Power Backup",
    "refrigerator": "Refrigerator",
    "mess": "Mess",
  };

  final TextEditingController propertyDescriptionController =
      TextEditingController();
  bool loading = false;

  // ── Steps ─────────────────────────────────
  final int currentStep = 4;

  final List<String> stepLabels = [
    "Room Details",
    "Property details",
    "Locality details",
    "Amenities",
    "Photos",
    "Contact",
    "Verify",
  ];

  // ── Lifecycle ─────────────────────────────
  @override
  void initState() {
    super.initState();
    loadExistingData(); // ✅ Correctly inside State class
  }

  @override
  void dispose() {
    propertyDescriptionController.dispose();
    super.dispose();
  }

  // ── API: Load existing data ───────────────
  Future<void> loadExistingData() async {
    final prefs = await SharedPreferences.getInstance();
    final propertyId = prefs.getInt("propertyId");
    final token = prefs.getString("token");

    if (propertyId == null || token == null) {
      debugPrint("❌ propertyId or token missing");
      return;
    }

    try {
      final res = await http.get(
        Uri.parse("$API_BASE/property/$propertyId"),
        headers: {"Authorization": "Bearer $token"},
      );

      debugPrint("📦 AMENITIES RESPONSE: ${res.body}");

      if (!mounted) return;

      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);

        setState(() {
          // ✅ Parking
          parking = data["parking"] ?? "";

          // ✅ Food
          foodIncluded = data["foodIncluded"] ?? false;

          if (data["foodType"] != null) {
            foodType["breakfast"] = data["foodType"]["breakfast"] ?? false;
            foodType["lunch"] = data["foodType"]["lunch"] ?? false;
            foodType["dinner"] = data["foodType"]["dinner"] ?? false;
          }

          // ✅ Amenities
          if (data["pgAmenities"] != null) {
            amenities.forEach((key, _) {
              amenities[key] = data["pgAmenities"][key] ?? false;
            });
          }

          // ✅ Restrictions
          if (data["restrictions"] != null) {
            restrictions["smoking"] = data["restrictions"]["smoking"] ?? false;
            restrictions["drinking"] =
                data["restrictions"]["drinking"] ?? false;
            restrictions["nonVegAllowed"] =
                data["restrictions"]["nonVeg"] ?? false;
            restrictions["girlsEntry"] =
                data["restrictions"]["girlsEntry"] ?? false;
            restrictions["loudMusic"] =
                data["restrictions"]["loudMusic"] ?? false;
          }

          // ✅ Description
          propertyDescriptionController.text =
              data["propertyDescription"] ?? "";
        });
      } else {
        debugPrint("❌ Load failed: ${res.statusCode}");
      }
    } catch (e) {
      debugPrint("❌ amenities load error: $e");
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

    try {
      setState(() => loading = true);

      final payload = {
        "foodIncluded": foodIncluded,
        "foodType": foodIncluded
            ? {
                "breakfast": foodType["breakfast"],
                "lunch": foodType["lunch"],
                "dinner": foodType["dinner"],
              }
            : null,
        "pgAmenities": {
          "laundry": amenities["laundry"],
          "roomCleaning": amenities["roomCleaning"],
          "wifi": amenities["wifi"],
          "commonTV": amenities["commonTV"],
          "lift": amenities["lift"],
          "powerBackup": amenities["powerBackup"],
          "refrigerator": amenities["refrigerator"],
          "mess": amenities["mess"],
        },
        "restrictions": {
          "smoking": restrictions["smoking"],
          "drinking": restrictions["drinking"],
          "nonVeg": restrictions["nonVegAllowed"],
          "girlsEntry": restrictions["girlsEntry"],
          "loudMusic": restrictions["loudMusic"],
        },
        "parking": parking,
        "propertyDescription": propertyDescriptionController.text.trim(),
      };

      final response = await http.put(
        Uri.parse("$API_BASE/property/$propertyId/amenities"),
        headers: {
          "Authorization": "Bearer $token",
          "Content-Type": "application/json",
        },
        body: jsonEncode(payload),
      );

      debugPrint("STATUS: ${response.statusCode}");
      debugPrint("BODY: ${response.body}");

      if (!mounted) return;

      if (response.statusCode == 200) {
        Navigator.pushNamed(context, "/pgPhotos");
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Save failed: ${response.statusCode}")),
        );
      }
    } catch (e) {
      debugPrint("❌ handleNext error: $e");
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text("Error saving")));
      }
    } finally {
      if (mounted) setState(() => loading = false);
    }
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
    const activeIndex = 2; // "Amenities"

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

  // ── Section Label ─────────────────────────
  Widget _sectionLabel(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Text(
      text,
      style: const TextStyle(
        fontWeight: FontWeight.w600,
        fontSize: 14,
        color: Colors.black87,
      ),
    ),
  );

  // ── Checkbox Row Item ─────────────────────
  Widget _checkItem(String label, bool value, Function(bool) onChanged) {
    return GestureDetector(
      onTap: () => onChanged(!value),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 20,
            height: 20,
            child: Checkbox(
              value: value,
              onChanged: (v) => onChanged(v!),
              activeColor: const Color(0xff2f4253),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(4),
              ),
              side: BorderSide(color: Colors.grey.shade400),
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              visualDensity: VisualDensity.compact,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(fontSize: 13, color: Colors.black87),
          ),
        ],
      ),
    );
  }

  // ── Parking Dropdown ──────────────────────
  Widget _parkingDropdown() {
    final items = ["Bike", "Car", "Both", "None"];

    return DropdownButtonFormField2<String>(
      value: parking.isEmpty ? null : parking,
      isExpanded: true,

      decoration: InputDecoration(
        labelText: "Parking",
        labelStyle: const TextStyle(fontSize: 13, color: Color(0xff6B7280)),
        filled: true,
        fillColor: const Color(0xffF9FAFB),

        prefixIcon: const Icon(
          Icons.local_parking_outlined,
          size: 20,
          color: Color(0xff6B7280),
        ),

        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 14,
        ),

        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      ),

      iconStyleData: const IconStyleData(
        icon: Icon(Icons.expand_more_rounded),
        iconSize: 22,
        iconEnabledColor: Color(0xff6B7280),
      ),

      dropdownStyleData: DropdownStyleData(
        maxHeight: 220,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          color: Colors.white,
        ),
        elevation: 8,
      ),

      menuItemStyleData: const MenuItemStyleData(padding: EdgeInsets.zero),

      selectedItemBuilder: (context) {
        return items.map((item) {
          return Align(
            alignment: Alignment.centerLeft,
            child: Text(
              item,
              style: const TextStyle(
                fontSize: 15,
                color: Color(0xff111827),
                fontWeight: FontWeight.normal,
              ),
            ),
          );
        }).toList();
      },

      items: items.map((item) {
        final isSelected = item == parking;

        return DropdownMenuItem<String>(
          value: item,
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              color: isSelected ? const Color(0xffEEF2FF) : Colors.transparent,
            ),
            child: Row(
              children: [
                Icon(
                  item == "Bike"
                      ? Icons.two_wheeler_outlined
                      : item == "Car"
                      ? Icons.directions_car_outlined
                      : item == "Both"
                      ? Icons.directions
                      : Icons.block,
                  size: 18,
                  color: isSelected
                      ? const Color(0xff6366F1)
                      : const Color(0xff9CA3AF),
                ),
                const SizedBox(width: 10),

                Expanded(
                  child: Text(
                    item,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: isSelected
                          ? FontWeight.w600
                          : FontWeight.w400,
                      color: isSelected
                          ? const Color(0xff111827)
                          : const Color(0xff374151),
                    ),
                  ),
                ),

                if (isSelected)
                  const Icon(
                    Icons.check_rounded,
                    size: 18,
                    color: Color(0xff6366F1),
                  ),
              ],
            ),
          ),
        );
      }).toList(),

      onChanged: (value) {
        if (value == null) return;
        setState(() => parking = value);
      },
    );
  }

  // ── Amenity Icon Tile ─────────────────────
  Widget _amenityTile(String key) {
    final selected = amenities[key]!;
    final label = amenityLabels[key]!;
    final icon = amenityIcons[key]!;

    return GestureDetector(
      onTap: () => setState(() => amenities[key] = !selected),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: selected ? const Color(0xff2f4253) : Colors.grey.shade300,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 26,
              color: selected ? const Color(0xff2f4253) : Colors.grey.shade500,
            ),
            const SizedBox(height: 6),
            Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 11,
                color: selected ? const Color(0xff2f4253) : Colors.black87,
                fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
              ),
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
          // Progress
          SliverToBoxAdapter(child: _progressBar()),

          // Step pills
          // SliverToBoxAdapter(child: _stepPills()),

          // const SliverToBoxAdapter(child: SizedBox(height: 20)),

          // ── Form ──────────────────────────────────
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                // ── Parking ──────────────────────────
                _sectionLabel("Parking"),
                _parkingDropdown(),

                const SizedBox(height: 24),

                // ── Food Included ─────────────────────
                _sectionLabel("Food Included"),
                Row(
                  children: [
                    _checkItem("No", !foodIncluded, (v) {
                      setState(() {
                        foodIncluded = false;
                        foodType.updateAll((k, val) => false);
                      });
                    }),
                    const SizedBox(width: 24),
                    _checkItem("Yes", foodIncluded, (v) {
                      setState(() => foodIncluded = true);
                    }),
                  ],
                ),

                if (foodIncluded) ...[
                  const SizedBox(height: 14),
                  _sectionLabel("Food Type"),
                  Wrap(
                    spacing: 20,
                    runSpacing: 10,
                    children: [
                      _checkItem(
                        "Breakfast",
                        foodType["breakfast"]!,
                        (v) => setState(() => foodType["breakfast"] = v),
                      ),
                      _checkItem(
                        "Lunch",
                        foodType["lunch"]!,
                        (v) => setState(() => foodType["lunch"] = v),
                      ),
                      _checkItem(
                        "Dinner",
                        foodType["dinner"]!,
                        (v) => setState(() => foodType["dinner"] = v),
                      ),
                    ],
                  ),
                ],

                const SizedBox(height: 24),

                // ── Restrictions ──────────────────────
                _sectionLabel("Restrictions"),
                Wrap(
                  spacing: 20,
                  runSpacing: 12,
                  children: [
                    _checkItem(
                      "Smoking",
                      restrictions["smoking"]!,
                      (v) => setState(() => restrictions["smoking"] = v),
                    ),
                    _checkItem(
                      "Alcohol",
                      restrictions["drinking"]!,
                      (v) => setState(() => restrictions["drinking"] = v),
                    ),
                    _checkItem(
                      "Loud Music",
                      restrictions["loudMusic"]!,
                      (v) => setState(() => restrictions["loudMusic"] = v),
                    ),
                    _checkItem(
                      "Non-Veg",
                      restrictions["nonVegAllowed"]!,
                      (v) => setState(() => restrictions["nonVegAllowed"] = v),
                    ),
                    _checkItem(
                      "Girl's Entry",
                      restrictions["girlsEntry"]!,
                      (v) => setState(() => restrictions["girlsEntry"] = v),
                    ),
                  ],
                ),

                const SizedBox(height: 24),

                // ── Description ───────────────────────
                _sectionLabel("Description"),
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.grey.shade300),
                  ),
                  child: TextField(
                    controller: propertyDescriptionController,
                    maxLines: 4,
                    style: const TextStyle(fontSize: 14),
                    decoration: InputDecoration(
                      hintText: "Write a few lines about your property",
                      hintStyle: TextStyle(
                        color: Colors.grey.shade400,
                        fontSize: 14,
                      ),
                      contentPadding: const EdgeInsets.all(14),
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                    ),
                  ),
                ),

                const SizedBox(height: 24),

                // ── Common Amenities ──────────────────
                const Text(
                  "Add Common Amenities",
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 15,
                    color: Colors.black87,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  "Common Amenities",
                  style: TextStyle(
                    fontWeight: FontWeight.w500,
                    fontSize: 13,
                    color: Colors.black54,
                  ),
                ),

                const SizedBox(height: 12),

                // ── Amenity Grid (3 cols) ─────────────
                GridView.count(
                  crossAxisCount: 3,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                  childAspectRatio: 1.1,
                  children: amenityLabels.keys
                      .map((key) => _amenityTile(key))
                      .toList(),
                ),

                const SizedBox(height: 28),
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
