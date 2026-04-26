import 'dart:convert';

import 'package:dropdown_button2/dropdown_button2.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:rentit/screen/Apartment/Apartmentpropertydetails.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:rentit/pg_page/pg_post/PGRoomTypeDetailsScreen.dart';
import 'package:rentit/screen/OfficeSpace/OfficeSpacePropertydetails.dart';
import 'package:rentit/screen/Apartment/ApartmentPropertydetails.dart'
    hide PropertyDetailsScreen;
import 'package:rentit/screen/Housing/CommercialPropertydetails.dart';

class PostPropertyScreen extends StatefulWidget {
  const PostPropertyScreen({super.key});

  @override
  State<PostPropertyScreen> createState() => _PostPropertyScreenState();
}

class _PostPropertyScreenState extends State<PostPropertyScreen> {
  final String baseUrl = "https://rentit-vp5s.onrender.com";

  String mainType = "";
  String subType = "";
  bool loading = false;

  String selectedCity = "";

  final List<String> cities = [
    "Chennai",
    "Coimbatore",
    "Hyderabad",
    "Bengaluru",
  ];

  final List<Map<String, dynamic>> steps = [
    {"label": "Basic", "index": 0},
    {"label": "Property details", "index": 1},
    {"label": "Amenities", "index": 2},
    {"label": "Price details", "index": 3},
    {"label": "Photos", "index": 4},
    {"label": "Contact", "index": 5},
    {"label": "Verify", "index": 6},
  ];

  final int currentStep = 0; // Step 1 of 6 → index 0

  @override
  void initState() {
    super.initState();

    mainType = "Residential";
    subType = "PG/Hostel"; // ✅ default selected
  }

  // ─── API ────────────────────────────────────────────────────────────────────

  Future<int?> createBasic(String selectedSubType) async {
    if (selectedSubType.isEmpty) {
      _showMsg("Please select property type");
      return null;
    }
    if (selectedCity.trim().isEmpty) {
      _showMsg("City is required");
      return null;
    }

    try {
      setState(() => loading = true);

      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString("token");

      if (token == null) {
        _showMsg("User not logged in");
        return null;
      }

      final response = await http.post(
        Uri.parse("$baseUrl/property/basic"),
        headers: {
          "Content-Type": "application/json",
          "Authorization": "Bearer $token",
        },
        body: jsonEncode({
          "city": selectedCity.trim(),
          "propertyType": selectedSubType,
        }),
      );

      print("STATUS 👉 ${response.statusCode}");
      print("BODY 👉 ${response.body}");

      final data = jsonDecode(response.body);

      if (response.statusCode == 200 || response.statusCode == 201) {
        final int propertyId = data["id"];
        await prefs.setInt("propertyId", propertyId);
        await prefs.setString("selectedCity", selectedCity.trim());
        return propertyId;
      } else {
        _showMsg(data["message"] ?? "Failed to create property");
        return null;
      }
    } catch (e) {
      _showMsg("Something went wrong");
      return null;
    } finally {
      setState(() => loading = false);
    }
  }

  // ─── Navigation ─────────────────────────────────────────────────────────────

  void navigateToDetails(String type) {
    if (type == "Apartment") {
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const PropertyDetailsScreen()),
      );
    } else if (type == "Housing") {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => const CommercialPropertyDetailsScreen(),
        ),
      );
    } else if (type == "PG/Hostel") {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => PGRoomTypeDetailsScreen(selectedCity: selectedCity),
        ),
      );
    } else if (type == "Commercial") {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => const CommercialPropertyDetailsScreen(),
        ),
      );
    }
  }

  // ─── Helpers ────────────────────────────────────────────────────────────────

  void _showMsg(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  // ─── Widgets ────────────────────────────────────────────────────────────────

  /// Top header bar (matches the React white header)
  Widget _header() {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => Navigator.pop(context),
            child: const Icon(Icons.arrow_back, size: 20),
          ),
          const SizedBox(width: 12),
          const Text(
            "Post property",
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.normal),
          ),
        ],
      ),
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
          color: Color(0xffEFF5F2),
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
                        color: const Color(0xff0f766e),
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

  /// Step pill row (scrollable)
  Widget _stepPills() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(0, 16, 0, 0),
      child: Row(
        children: steps.asMap().entries.map((entry) {
          final i = entry.key;
          final label = entry.value["label"] as String;
          final isCurrent = i == currentStep;
          final isCompleted = i < currentStep;

          Color bg;
          Color fg;
          if (isCurrent) {
            bg = const Color(0xff0F9D8A);
            fg = Colors.white;
          } else if (isCompleted) {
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

  Widget _cityDropdown() {
    return DropdownButtonFormField2<String>(
      value: selectedCity.isEmpty ? null : selectedCity, // ✅ ONLY THIS

      isExpanded: true,

      decoration: InputDecoration(
        labelText: "City",
        labelStyle: const TextStyle(fontSize: 13, color: Color(0xff6B7280)),
        filled: true,
        fillColor: const Color(0xffF9FAFB),

        prefixIcon: const Icon(
          Icons.location_city_outlined,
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
        maxHeight: 260,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          color: Colors.white,
        ),
        elevation: 8,
      ),

      menuItemStyleData: const MenuItemStyleData(padding: EdgeInsets.zero),

      selectedItemBuilder: (context) {
        return cities.map((city) {
          return Align(
            alignment: Alignment.centerLeft,
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    city,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.normal,
                      color: Color(0xff111827),
                    ),
                  ),
                ),
              ],
            ),
          );
        }).toList();
      },

      /// ✅ ONLY THIS (OLD API)
      items: cities.map((city) {
        final isSelected = city == selectedCity;

        return DropdownMenuItem<String>(
          value: city,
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
                  Icons.location_on_outlined,
                  size: 18,
                  color: isSelected
                      ? const Color(0xff6366F1)
                      : const Color(0xff9CA3AF),
                ),
                const SizedBox(width: 10),

                Expanded(
                  child: Text(
                    city,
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
        setState(() => selectedCity = value);
      },
    );
  }

  // ─── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xffffffff),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Header ──────────────────────────────────────────────────────
            _header(),

            // ── Progress + Pills ─────────────────────────────────────────────
            _progressBar(),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0),
              child: _stepPills(),
            ),

            const SizedBox(height: 20),

            // ── White card body ──────────────────────────────────────────────
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // City dropdown
                      _cityDropdown(),

                      // const SizedBox(height: 24),

                      // // "Property Type" label
                      // const Text(
                      //   "Property Type",
                      //   style: TextStyle(
                      //     fontSize: 15,
                      //     fontWeight: FontWeight.w600,
                      //   ),
                      // ),

                      // const SizedBox(height: 14),

                      // Container(
                      //   padding: const EdgeInsets.symmetric(
                      //     horizontal: 22,
                      //     vertical: 12,
                      //   ),
                      //   decoration: BoxDecoration(
                      //     color: const Color(0xff0f766e), // active color
                      //     borderRadius: BorderRadius.circular(8),
                      //   ),
                      //   child: const Text(
                      //     "PG/Hostel",
                      //     style: TextStyle(
                      //       color: Colors.white,
                      //       fontWeight: FontWeight.w500,
                      //       fontSize: 14,
                      //     ),
                      //   ),
                      // ),
                      const SizedBox(height: 30),

                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: loading
                              ? null
                              : () async {
                                  final propertyId = await createBasic(
                                    "PG/Hostel",
                                  );
                                  if (propertyId != null) {
                                    navigateToDetails("PG/Hostel");
                                  }
                                },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xff0F9D8A),
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          child: const Text(
                            "Continue",
                            style: TextStyle(fontSize: 15, color: Colors.white),
                          ),
                        ),
                      ),

                      // Loading indicator
                      if (loading) ...[
                        const SizedBox(height: 24),
                        const Center(child: CircularProgressIndicator()),
                      ],
                    ],
                  ),
                ),
              ),
            ),

            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }
}
