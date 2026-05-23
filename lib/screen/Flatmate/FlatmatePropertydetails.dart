// FlatmatePropertydetails.dart
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:rentit/screen/Flatmate/FlatmateLocationDetails.dart';

class FlatmatePropertyDetailsScreen extends StatefulWidget {
  const FlatmatePropertyDetailsScreen({super.key});

  @override
  State<FlatmatePropertyDetailsScreen> createState() =>
      _FlatmatePropertyDetailsScreenState();
}

class _FlatmatePropertyDetailsScreenState
    extends State<FlatmatePropertyDetailsScreen> {

  // ───────────────── CONFIG ─────────────────

  final String baseUrl = "http://10.128.3.103:5000";

  bool loading = false;

  /// true  → Edit mode  (flatmateId exists in SharedPreferences)
  /// false → Create mode (no flatmateId; page opened fresh)
  bool isEditMode = false;

  // ───────────────── FORM VALUES ─────────────────

  String? apartmentType;
  final TextEditingController apartmentNameController =
      TextEditingController();
  String? bhkType;
  String? floor;
  String? totalFloor;
  String? roomType;
  String? tenantType;
  String? propertyAge;
  String? facing;

  final TextEditingController builtUpAreaController =
      TextEditingController();

  // ───────────────── DROPDOWN DATA ─────────────────

  final List<String> apartmentTypes = [
    'Apartment',
    'Independent House/Villa',
    'Gated Community Villa',
  ];

  final List<String> bhkTypes = [
    '1 RK',
    '1 BHK',
    '2 BHK',
    '3 BHK',
    '4 BHK',
    '4+ BHK',
  ];

  final List<String> floors =
      List.generate(99, (index) => '${index + 1}');

  final List<String> propertyAges = [
    '0-1 Years',
    '1-3 Years',
    '3-5 Years',
    '5+ Years',
  ];

  final List<String> facings = [
    'North',
    'South',
    'East',
    'West',
    'North-East',
    'North-West',
    'South-East',
    'South-West',
  ];

  // ───────────────── LIFECYCLE ─────────────────

  @override
  void initState() {
    super.initState();
    loadFlatmateData();
  }

  @override
  void dispose() {
    apartmentNameController.dispose();
    builtUpAreaController.dispose();
    super.dispose();
  }

  // ───────────────── LOAD EXISTING DATA (EDIT MODE) ─────────────────
  //
  // Fixed bugs vs. the previous version:
  //   1. Removed duplicate `token` variable — was declared once before try
  //      and again inside try, causing the inner value to shadow/override
  //      the outer one and sometimes read as null.
  //   2. Removed _showMsg() call on early null return — widget is not yet
  //      fully mounted at initState time, causing "context after dispose".
  //   3. Token null check now runs AFTER the mounted guard so context is safe.

  Future<void> loadFlatmateData() async {
    // ── Read prefs ONCE — no re-reads or shadowed declarations below ────────
    final prefs      = await SharedPreferences.getInstance();
    final flatmateId = prefs.getInt("flatmateId");
    final token      = prefs.getString("token");

    debugPrint("LOAD — flatmateId: $flatmateId");
    debugPrint("LOAD — token: $token");

    // No flatmateId → create flow, silently skip (no snackbar here,
    // widget may not be visible yet)
    if (flatmateId == null) return;

    // Guard context before any UI call
    if (!mounted) return;

    if (token == null || token.isEmpty) {
      _showMsg("Login token missing. Please login again.");
      return;
    }

    try {
      setState(() {
        loading    = true;
        isEditMode = true; // ← set ONCE, BEFORE the await
      });

      final response = await http.get(
        Uri.parse("$baseUrl/flatmate/$flatmateId"),
        headers: {
          "Authorization": "Bearer $token",
          "Content-Type": "application/json",
        },
      );

      debugPrint("LOAD STATUS 👉 ${response.statusCode}");
      debugPrint("LOAD BODY   👉 ${response.body}");

      if (!mounted) return;

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        setState(() {
          apartmentType               = data["apartmentType"];
          apartmentNameController.text = data["apartmentName"] ?? '';
          bhkType                     = data["bhkType"];
          floor                       = data["floor"];
          totalFloor                  = data["totalFloor"];
          roomType                    = data["roomType"];
          tenantType                  = data["tenantType"];
          propertyAge                 = data["propertyAge"];
          facing                      = data["facing"];
          builtUpAreaController.text  =
              data["builtUpArea"]?.toString() ?? '';
        });
      } else {
        _showMsg("Failed to load data (${response.statusCode})");
      }
    } catch (e) {
      debugPrint("Flatmate load error: $e");
      if (mounted) _showMsg("Error loading data: $e");
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  // ───────────────── SAVE / UPDATE API ─────────────────
  //
  // Token is read ONCE from prefs and used directly in the header.
  // No re-reads, no shadowing, no conditional token logic.

  Future<void> saveFlatmateDetails() async {
    if (!mounted) return;
    setState(() => loading = true);

    try {
      // ── Read prefs ONCE ──────────────────────────────────────────────────
      final prefs      = await SharedPreferences.getInstance();
      final flatmateId = prefs.getInt("flatmateId");
      final token      = prefs.getString("token");

      debugPrint("SAVE — flatmateId: $flatmateId");
      debugPrint("SAVE — token: $token");

      // ── Guard: flatmateId ────────────────────────────────────────────────
      if (flatmateId == null) {
        if (mounted) _showMsg("Flatmate ID missing. Please try again.");
        return;
      }

      // ── Guard: token ─────────────────────────────────────────────────────
      if (token == null || token.isEmpty) {
        if (mounted) _showMsg("Login token missing. Please login again.");
        return;
      }

      // ── Build partial-update body ────────────────────────────────────────
      final Map<String, dynamic> body = {
        if (apartmentType != null)
          "apartmentType": apartmentType,

        if (apartmentNameController.text.trim().isNotEmpty)
          "apartmentName": apartmentNameController.text.trim(),

        if (bhkType != null)
          "bhkType": bhkType,

        if (floor != null)
          "floor": floor,

        if (totalFloor != null)
          "totalFloor": totalFloor,

        if (roomType != null)
          "roomType": roomType,

        if (tenantType != null)
          "tenantType": tenantType,

        if (propertyAge != null)
          "propertyAge": propertyAge,

        if (facing != null)
          "facing": facing,

        if (builtUpAreaController.text.trim().isNotEmpty)
          "builtUpArea":
              double.tryParse(builtUpAreaController.text.trim()) ?? 0.0,
      };

      debugPrint("PATCH URL    👉 $baseUrl/flatmate/$flatmateId");
      debugPrint("REQUEST BODY 👉 ${jsonEncode(body)}");

      // ── PATCH ────────────────────────────────────────────────────────────
      final response = await http.patch(
        Uri.parse("$baseUrl/flatmate/$flatmateId"),
        headers: {
          "Content-Type":  "application/json",
          "Authorization": "Bearer $token", // ← always the token read above
        },
        body: jsonEncode(body),
      );

      debugPrint("STATUS CODE   👉 ${response.statusCode}");
      debugPrint("RESPONSE BODY 👉 ${response.body}");

      if (!mounted) return;

      if (response.statusCode == 200 || response.statusCode == 201) {
        final data = jsonDecode(response.body);
        debugPrint("UPDATED DATA 👉 $data");

        // Clear id so the next open is in create mode
        await prefs.setInt(
  "flatmateId",
  data["id"] ?? flatmateId!,
);

        if (!mounted) return;

        _showMsg(
          isEditMode ? "Updated Successfully ✅" : "Saved Successfully 🚀",
        );

        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => FlatmateLocationDetailsScreen(
              selectedCity: data["city"] ?? "Chennai",
            ),
          ),
        );
      } else if (response.statusCode == 401) {
        _showMsg("Unauthorized. Please login again.");
      } else {
        _showMsg("Failed (${response.statusCode}) 👉 ${response.body}");
      }
    } catch (e) {
      debugPrint("ERROR 👉 $e");
      if (mounted) _showMsg("Error: $e");
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  // ───────────────── HELPERS ─────────────────

  void _showMsg(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg)),
    );
  }

  Widget buildDropdown({
    required String hint,
    required String? value,
    required List<String> items,
    required Function(String?) onChanged,
  }) {
    return Container(
      height: 52,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          isExpanded: true,
          value: value,
          hint: Text(
            hint,
            style: TextStyle(
              color: Colors.grey.shade500,
              fontSize: 15,
            ),
          ),
          icon: const Icon(Icons.keyboard_arrow_down),
          items: items.map((String item) {
            return DropdownMenuItem<String>(
              value: item,
              child: Text(item),
            );
          }).toList(),
          onChanged: onChanged,
        ),
      ),
    );
  }

  Widget buildLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget buildRadioOption({
    required String title,
    required String value,
    required String? groupValue,
    required Function(String?) onChanged,
  }) {
    return Row(
      children: [
        Radio<String>(
          value: value,
          groupValue: groupValue,
          activeColor: Colors.red,
          onChanged: onChanged,
        ),
        Text(
          title,
          style: const TextStyle(fontSize: 15),
        ),
      ],
    );
  }

  // ───────────────── UI ─────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.white,
        centerTitle: true,
        title: Text(
          isEditMode ? 'Edit Flatmate Details' : 'Flatmate Property Details',
          style: const TextStyle(
            color: Colors.black,
            fontWeight: FontWeight.bold,
          ),
        ),
        iconTheme: const IconThemeData(color: Colors.black),
      ),
      body: loading && isEditMode
          // Full-screen loader only during the initial data fetch in edit mode
          ? const Center(
              child: CircularProgressIndicator(color: Colors.red),
            )
          : SingleChildScrollView(
              child: Container(
                width: double.infinity,
                color: Colors.white,
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [

                    Text(
                      isEditMode
                          ? 'Edit Property Details'
                          : 'Property Details',
                      style: const TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                    const SizedBox(height: 30),

                    // ── APARTMENT TYPE ───────────────────────────────────────
                    buildLabel("Apartment Type*"),
                    buildDropdown(
                      hint: "Select",
                      value: apartmentType,
                      items: apartmentTypes,
                      onChanged: (value) {
                        setState(() {
                          apartmentType = value;
                          if (value != 'Gated Community Villa') {
                            apartmentNameController.clear();
                          }
                        });
                      },
                    ),

                    // ── APARTMENT NAME (Gated Community Villa only) ──────────
                    if (apartmentType == 'Gated Community Villa') ...[
                      const SizedBox(height: 20),
                      buildLabel("Apartment Name*"),
                      TextField(
                        controller: apartmentNameController,
                        decoration: const InputDecoration(
                          border: OutlineInputBorder(),
                          hintText: "Enter Apartment Name",
                        ),
                      ),
                    ],

                    const SizedBox(height: 20),

                    // ── BHK TYPE ─────────────────────────────────────────────
                    buildLabel("BHK Type*"),
                    buildDropdown(
                      hint: "Select",
                      value: bhkType,
                      items: bhkTypes,
                      onChanged: (value) =>
                          setState(() => bhkType = value),
                    ),

                    const SizedBox(height: 20),

                    // ── FLOOR ────────────────────────────────────────────────
                    buildLabel("Floor*"),
                    buildDropdown(
                      hint: "Select",
                      value: floor,
                      items: floors,
                      onChanged: (value) =>
                          setState(() => floor = value),
                    ),

                    const SizedBox(height: 20),

                    // ── TOTAL FLOOR ──────────────────────────────────────────
                    buildLabel("Total Floor*"),
                    buildDropdown(
                      hint: "Select",
                      value: totalFloor,
                      items: floors,
                      onChanged: (value) =>
                          setState(() => totalFloor = value),
                    ),

                    const SizedBox(height: 20),

                    // ── ROOM TYPE ────────────────────────────────────────────
                    buildLabel("Room Type*"),
                    Row(
                      children: [
                        buildRadioOption(
                          title: "Single Room",
                          value: "Single Room",
                          groupValue: roomType,
                          onChanged: (value) =>
                              setState(() => roomType = value),
                        ),
                        buildRadioOption(
                          title: "Shared Room",
                          value: "Shared Room",
                          groupValue: roomType,
                          onChanged: (value) =>
                              setState(() => roomType = value),
                        ),
                      ],
                    ),

                    const SizedBox(height: 20),

                    // ── TENANT TYPE ──────────────────────────────────────────
                    buildLabel("Tenant Type*"),
                    Row(
                      children: [
                        buildRadioOption(
                          title: "Male",
                          value: "Male",
                          groupValue: tenantType,
                          onChanged: (value) =>
                              setState(() => tenantType = value),
                        ),
                        buildRadioOption(
                          title: "Female",
                          value: "Female",
                          groupValue: tenantType,
                          onChanged: (value) =>
                              setState(() => tenantType = value),
                        ),
                      ],
                    ),

                    const SizedBox(height: 20),

                    // ── PROPERTY AGE ─────────────────────────────────────────
                    buildLabel("Property Age*"),
                    buildDropdown(
                      hint: "Select",
                      value: propertyAge,
                      items: propertyAges,
                      onChanged: (value) =>
                          setState(() => propertyAge = value),
                    ),

                    const SizedBox(height: 20),

                    // ── FACING ───────────────────────────────────────────────
                    buildLabel("Facing"),
                    buildDropdown(
                      hint: "Select",
                      value: facing,
                      items: facings,
                      onChanged: (value) =>
                          setState(() => facing = value),
                    ),

                    const SizedBox(height: 20),

                    // ── BUILT UP AREA ────────────────────────────────────────
                    buildLabel("Built Up Area"),
                    TextField(
                      controller: builtUpAreaController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        border: OutlineInputBorder(),
                        hintText: "Enter Built Up Area",
                      ),
                    ),

                    const SizedBox(height: 40),

                    // ── SAVE / UPDATE BUTTON ─────────────────────────────────
                    SizedBox(
                      width: double.infinity,
                      height: 52,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.red,
                        ),
                        onPressed: loading ? null : saveFlatmateDetails,
                        child: loading
                            ? const CircularProgressIndicator(
                                color: Colors.white,
                              )
                            : Text(
                                isEditMode
                                    ? "Update & Continue"
                                    : "Save & Continue",
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                      ),
                    ),

                  ],
                ),
              ),
            ),
    );
  }
}