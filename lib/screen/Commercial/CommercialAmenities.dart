// CommercialAmenities.dart
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

// ── Palette (matches CommercialProvideRentalDetails) ─────────────────────────
const Color kPrimary = Color(0xFF2F3E4D);
const Color kSurface = Color(0xFF3A4D5C);
const Color kText    = Colors.white;
const Color kSubText = Color(0xFFB0BEC5);
// ─────────────────────────────────────────────────────────────────────────────

class CommercialAmenities extends StatefulWidget {
  const CommercialAmenities({super.key});

  @override
  State<CommercialAmenities> createState() => _CommercialAmenitiesState();
}

class _CommercialAmenitiesState extends State<CommercialAmenities> {
  static const String _apiBase = "http://10.128.3.103:5000";

  // ── Controllers ────────────────────────────────────────────────────────────
TextEditingController _slotsController      = TextEditingController();
TextEditingController _directionsController = TextEditingController();

  // ── Form State ─────────────────────────────────────────────────────────────
  final Map<String, dynamic> _form = {
    "powerBackup":      null,
    "lift":             null,
    "parking":          null,
    "washroom":         null,
    "slots":            "",
    "waterStorage":     null,
    "security":         null,
    "propertyCondition":null,
    "business":         null,
    "similar":          false,
    "directions":       "",
  };

  bool _isLoading  = false;
  bool _dataLoading = true;

  // ── Lifecycle ──────────────────────────────────────────────────────────────
  @override
  void initState() {
    super.initState();
    _slotsController      = TextEditingController();
    _directionsController = TextEditingController();
    _loadExistingData();
  }

  @override
  void dispose() {
    _slotsController.dispose();
    _directionsController.dispose();
    super.dispose();
  }

  // ── Helpers ────────────────────────────────────────────────────────────────
  void _update(String key, dynamic value) =>
      setState(() => _form[key] = value);

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: kSurface),
    );
  }

  // ── Load Existing Data ─────────────────────────────────────────────────────
  Future<void> _loadExistingData() async {
    try {
      final prefs        = await SharedPreferences.getInstance();
      final commercialId = prefs.getInt("commercialId");
      final token        = prefs.getString("token");

      if (commercialId == null || token == null) {
        if (mounted) setState(() => _dataLoading = false);
        return;
      }

      final res = await http.get(
        Uri.parse("$_apiBase/commercial/$commercialId"),
        headers: {
          "Authorization": "Bearer $token",
          "Content-Type": "application/json",
        },
      );

      debugPrint("📦 AMENITIES RESPONSE => ${res.body}");

      if (!mounted) return;
      if (res.statusCode != 200) {
        setState(() => _dataLoading = false);
        return;
      }

      final data  = jsonDecode(res.body);
      final other = (data["otherFeatures"] as Map<String, dynamic>?) ?? {};

      setState(() {
        // ── otherFeatures nested object
        _form["powerBackup"]       = other["powerBackup"];
        _form["lift"]              = other["lift"];
        _form["parking"]           = other["parking"];
        _form["washroom"]          = other["washroom"];
        _form["waterStorage"]      = other["waterStorage"];
        _form["security"]          = other["security"];
        _form["propertyCondition"] = other["propertyCondition"];
        _form["business"]          = other["business"];
        _form["similar"]           = other["similarUnitsAvailable"] ?? false;

        // ── Top-level fields
        _form["slots"]      = data["slots"]?.toString() ?? "";
        _form["directions"] = data["addOthertags"]?.toString() ?? "";

        // ── Sync controllers
        _slotsController.text      = _form["slots"];
        _directionsController.text = _form["directions"];

        _dataLoading = false;
      });
    } catch (e) {
      debugPrint("❌ Amenities load error: $e");
      if (mounted) setState(() => _dataLoading = false);
    }
  }

  // ── Submit ─────────────────────────────────────────────────────────────────
  Future<void> _handleSubmit() async {
    try {
      setState(() => _isLoading = true);

      final prefs        = await SharedPreferences.getInstance();
      final commercialId = prefs.getInt("commercialId");
      final token        = prefs.getString("token");

      if (commercialId == null) {
        _showSnack("Commercial ID not found.");
        return;
      }
      if (token == null) {
        _showSnack("Session expired. Please login again.");
        return;
      }

      final slotsValue = _slotsController.text.trim();

      final payload = {
        "otherFeatures": {
          "parking":              _form["parking"],
          "powerBackup":          _form["powerBackup"],
          "lift":                 _form["lift"],
          "washroom":             _form["washroom"],
          "waterStorage":         _form["waterStorage"],
          "security":             _form["security"],
          "propertyCondition":    _form["propertyCondition"],
          "business":             _form["business"],
          "similarUnitsAvailable":_form["similar"],
        },
        "slots":       slotsValue.isNotEmpty ? slotsValue : null,
        "addOthertags":_directionsController.text.trim(),
        "currentStep": 5,
      };

      debugPrint("📤 PAYLOAD => ${jsonEncode(payload)}");

      final res = await http.put(
        Uri.parse("$_apiBase/commercial/$commercialId"),
        headers: {
          "Content-Type": "application/json",
          "Authorization": "Bearer $token",
        },
        body: jsonEncode(payload),
      );

      debugPrint("STATUS => ${res.statusCode}");
      debugPrint("BODY   => ${res.body}");

      if (!mounted) return;

      if (res.statusCode == 200) {
        Navigator.pushNamed(context, "/commercialPhotos");
      } else {
        _showSnack("Failed to save amenities. Please try again.");
      }
    } catch (e) {
      debugPrint("❌ Save amenities error: $e");
      if (mounted) _showSnack("Network error. Check your connection.");
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // ── Styled Widget Helpers ──────────────────────────────────────────────────
  InputDecoration _inputDecoration({String? hint}) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: kSubText),
      filled: true,
      fillColor: kSurface,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: Colors.lightBlueAccent),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    );
  }

  Widget _sectionLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        text,
        style: const TextStyle(
          color: kSubText,
          fontWeight: FontWeight.w600,
          fontSize: 14,
        ),
      ),
    );
  }

  Widget _buildDropdown(String label, String key, List<String> items) {
    final value = _form[key];
    final safeValue = items.contains(value) ? value as String? : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionLabel(label),
        DropdownButtonFormField<String>(
          value: safeValue,
          isExpanded: true,
          dropdownColor: kSurface,
          style: const TextStyle(color: kText),
          decoration: _inputDecoration(hint: "Select $label"),
          icon: const Icon(Icons.keyboard_arrow_down, color: kSubText),
          items: items
              .map((item) => DropdownMenuItem(
                    value: item,
                    child: Text(item, style: const TextStyle(color: kText)),
                  ))
              .toList(),
          onChanged: (v) => _update(key, v),
        ),
        const SizedBox(height: 16),
      ],
    );
  }

  Widget _buildTextField(
    String label,
    TextEditingController controller, {
    int maxLines = 1,
    TextInputType keyboardType = TextInputType.text,
    required String formKey,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionLabel(label),
        TextField(
          controller: controller,
          maxLines: maxLines,
          keyboardType: keyboardType,
          style: const TextStyle(color: kText),
          decoration: _inputDecoration(hint: "Enter $label"),
          onChanged: (v) => _update(formKey, v),
        ),
        const SizedBox(height: 16),
      ],
    );
  }

  Widget _buildSimilarUnits() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionLabel("Similar Units Available?"),
        Row(
          children: [
            _choiceChip("No",  false),
            const SizedBox(width: 10),
            _choiceChip("Yes", true),
          ],
        ),
        const SizedBox(height: 16),
      ],
    );
  }

  Widget _choiceChip(String label, bool chipValue) {
    final selected = _form["similar"] == chipValue;
    return GestureDetector(
      onTap: () => _update("similar", chipValue),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? Colors.lightBlueAccent : kSurface,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: selected ? Colors.lightBlueAccent : Colors.transparent,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? kPrimary : kText,
            fontWeight: FontWeight.w600,
            fontSize: 13,
          ),
        ),
      ),
    );
  }

  // ── Build ──────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kPrimary,
      appBar: AppBar(
        backgroundColor: kPrimary,
        elevation: 0,
        iconTheme: const IconThemeData(color: kText),
        title: const Text(
          "Commercial Amenities",
          style: TextStyle(color: kText, fontWeight: FontWeight.bold),
        ),
      ),
      body: _dataLoading
          ? const Center(
              child: CircularProgressIndicator(color: Colors.lightBlueAccent),
            )
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ── Dropdowns ─────────────────────────────────────────────
                  _buildDropdown("Power Backup", "powerBackup", const [
                    "None",
                    "Partial Backup",
                    "Full Backup",
                    "DG Backup",
                  ]),
                  _buildDropdown("Lift", "lift", const [
                    "None",
                    "Personal",
                    "Common",
                  ]),
                  _buildDropdown("Parking", "parking", const [
                    "None",
                    "Public",
                    "Reserved",
                    "Public And Reserved",
                  ]),
                  _buildDropdown("Washroom", "washroom", const [
                    "None",
                    "Shared",
                    "Private",
                  ]),

                  // ── Slots ─────────────────────────────────────────────────
                  _buildTextField(
                    "No. of Available Slots",
                    _slotsController,
                    keyboardType: TextInputType.number,
                    formKey: "slots",
                  ),

                  // ── More Dropdowns ────────────────────────────────────────
                  _buildDropdown("Water Storage", "waterStorage", const [
                    "No Storage",
                    "Overhead Tank",
                    "Underground Tank",
                    "24/7 Water Supply",
                  ]),
                  _buildDropdown("Security", "security", const [
                    "No Security",
                    "Security Guard",
                    "CCTV",
                    "Gated Security",
                    "24/7 Security",
                  ]),
                  _buildDropdown(
                    "Current Property Condition",
                    "propertyCondition",
                    const [
                      "Vacant",
                      "Currently rented/leased",
                      "Own Business",
                      "New Property",
                    ],
                  ),
                  _buildDropdown(
                    "Current Running Business",
                    "business",
                    const [
                      "None",
                      "Office",
                      "Restaurant/Cafe",
                      "Store/Showroom",
                      "Cloud Kitchen",
                      "Clinic",
                      "School/Institute",
                      "Industrial Use",
                      "Other Business",
                    ],
                  ),

                  // ── Similar Units ─────────────────────────────────────────
                  _buildSimilarUnits(),

                  // ── Directions ────────────────────────────────────────────
                  _buildTextField(
                    "Directions to Property",
                    _directionsController,
                    maxLines: 3,
                    formKey: "directions",
                  ),

                  const SizedBox(height: 10),

                  // ── Submit ────────────────────────────────────────────────
                  SizedBox(
                    width: double.infinity,
                    height: 55,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.lightBlueAccent,
                        foregroundColor: kPrimary,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: _isLoading ? null : _handleSubmit,
                      child: _isLoading
                          ? const SizedBox(
                              height: 22,
                              width: 22,
                              child: CircularProgressIndicator(
                                color: kPrimary,
                                strokeWidth: 2.5,
                              ),
                            )
                          : const Text(
                              "Save & Continue",
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                    ),
                  ),

                  const SizedBox(height: 24),
                ],
              ),
            ),
    );
  }
}