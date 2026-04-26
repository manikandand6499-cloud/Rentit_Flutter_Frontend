import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class PropertyDetailsScreen extends StatefulWidget {
  const PropertyDetailsScreen({super.key});

  @override
  State<PropertyDetailsScreen> createState() => _PropertyDetailsScreenState();
}

class _PropertyDetailsScreenState extends State<PropertyDetailsScreen> {
  final String API_BASE = "https://rentit-vp5s.onrender.com";

  final Map<String, dynamic> formData = {
    "propertyType2": "",
    "buildingType": "",
    "furnishing": "",
    "bhkType": "",
    "floor": "",
    "totalFloor": "",
    "builtUpArea": "",
    "propertyAge": "",
    "facing": "",
  };

  List<String> features = [];
  bool loading = false;

  void handleChange(String key, String value) {
    setState(() => formData[key] = value);
  }

  Future<void> handleNext() async {
    try {
      setState(() => loading = true);

      final prefs = await SharedPreferences.getInstance();
      final propertyId = prefs.getInt("propertyId");
      final token = prefs.getString("token");

      if (propertyId == null) {
        showSnack("Property ID missing ❌");
        return;
      }

      final payload = {
        if (formData["propertyType2"] != "")
          "propertyType2": formData["propertyType2"],
        if (formData["buildingType"] != "")
          "buildingType": formData["buildingType"],
        if (formData["bhkType"] != "") "bhkType": formData["bhkType"],
        if (formData["floor"] != "") "floor": int.tryParse(formData["floor"]),
        if (formData["totalFloor"] != "")
          "totalFloor": int.tryParse(formData["totalFloor"]),
        if (formData["builtUpArea"] != "")
          "builtUpArea": int.tryParse(formData["builtUpArea"]),
        if (formData["propertyAge"] != "")
          "propertyAge": formData["propertyAge"],
        "facing": formData["facing"],
        if (formData["furnishing"] != "")
          "furnishing": {"type": formData["furnishing"]},
        if (features.isNotEmpty) "otherFeatures": {"features": features},
      };

      final res = await http.put(
        Uri.parse("$API_BASE/property/$propertyId/amenities"),
        headers: {
          "Authorization": "Bearer $token",
          "Content-Type": "application/json",
        },
        body: jsonEncode(payload),
      );

      if (res.statusCode == 200) {
        showSnack("Saved 🚀");
        if (mounted) Navigator.pushNamed(context, "/apartmentlocationdetails");
      } else {
        final data = jsonDecode(res.body);
        throw Exception(data["message"]);
      }
    } catch (e) {
      showSnack("Error: $e");
    } finally {
      setState(() => loading = false);
    }
  }

  void showSnack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  // ── Field builders ──────────────────────────────────────────────────────────

  /// Small grey label above the field — matches React `<label>` style
  Widget _label(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w500,
          color: Color(0xff555555),
        ),
      ),
    );
  }

  /// Outlined text input — matches React `<input>` style
  Widget _inputField(
    String label,
    String key, {
    String hint = "",
    TextInputType type = TextInputType.text,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _label(label),
        TextField(
          keyboardType: type,
          style: const TextStyle(fontSize: 14),
          decoration: InputDecoration(
            hintText: hint.isEmpty ? label : hint,
            hintStyle: const TextStyle(color: Color(0xffaaaaaa), fontSize: 14),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 13,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(6),
              borderSide: const BorderSide(color: Color(0xffcccccc)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(6),
              borderSide: const BorderSide(color: Color(0xffcccccc)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(6),
              borderSide: const BorderSide(
                color: Color(0xff0f766e),
                width: 1.5,
              ),
            ),
          ),
          onChanged: (val) => handleChange(key, val),
        ),
      ],
    );
  }

  /// Outlined dropdown — matches React `<select>` style
  Widget _dropdownField(
    String label,
    String key,
    List<String> items, {
    String hint = "Select",
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _label(label),
        DropdownButtonFormField<String>(
          value: formData[key] == "" ? null : formData[key] as String,
          style: const TextStyle(fontSize: 14, color: Colors.black87),
          decoration: InputDecoration(
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 13,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(6),
              borderSide: const BorderSide(color: Color(0xffcccccc)),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(6),
              borderSide: const BorderSide(color: Color(0xffcccccc)),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(6),
              borderSide: const BorderSide(
                color: Color(0xff0f766e),
                width: 1.5,
              ),
            ),
          ),
          hint: Text(
            hint,
            style: const TextStyle(color: Color(0xffaaaaaa), fontSize: 14),
          ),
          items: items
              .map((e) => DropdownMenuItem(value: e, child: Text(e)))
              .toList(),
          onChanged: (val) => handleChange(key, val ?? ""),
        ),
      ],
    );
  }

  // ── 2-column row helper ─────────────────────────────────────────────────────
  Widget _row(Widget left, Widget right) {
    return Row(
      children: [
        Expanded(child: left),
        const SizedBox(width: 16),
        Expanded(child: right),
      ],
    );
  }

  // ── Build ───────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xfff0f2f5),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(vertical: 30, horizontal: 20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.06),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                padding: const EdgeInsets.all(28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // ── Title ────────────────────────────────────────────────
                    const Text(
                      "Property Details",
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                    const SizedBox(height: 6),

                    const Text(
                      "Basic Info",
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                        color: Color(0xff555555),
                      ),
                    ),

                    const SizedBox(height: 24),

                    // ── Row 1: Apartment Type | Building Type ────────────────
                    _row(
                      _dropdownField(
                        "Apartment Type",
                        "propertyType2",
                        [
                          "Apartment",
                          "Independent House/Villa",
                          "Gated Community Villa",
                        ],
                        hint: "Select apartment type",
                      ),
                      _inputField(
                        "Building Type",
                        "buildingType",
                        hint: "Type building type...",
                      ),
                    ),

                    const SizedBox(height: 16),

                    // ── Row 2: BHK Type | Floor ──────────────────────────────
                    _row(
                      _dropdownField("BHK Type", "bhkType", [
                        "1 RK",
                        "2 BHK",
                        "3 BHK",
                        "4 BHK",
                        "4+ BHK",
                      ], hint: "Select"),
                      _inputField(
                        "Floor",
                        "floor",
                        hint: "Floor",
                        type: TextInputType.number,
                      ),
                    ),

                    const SizedBox(height: 16),

                    // ── Row 3: Total Floors | Built-up Area ──────────────────
                    _row(
                      _inputField(
                        "Total Floors",
                        "totalFloor",
                        hint: "Total Floor",
                        type: TextInputType.number,
                      ),
                      _inputField(
                        "Built-up Area (sqft)",
                        "builtUpArea",
                        hint: "Area",
                        type: TextInputType.number,
                      ),
                    ),

                    const SizedBox(height: 16),

                    // ── Row 4: Property Age | Facing ─────────────────────────
                    _row(
                      _dropdownField("Property Age", "propertyAge", [
                        "Less than a year",
                        "1 to 3 year",
                        "3 to 5 year",
                        "5 to 10 year",
                        "more than 10 year",
                      ], hint: "Select"),
                      _dropdownField("Facing", "facing", [
                        "North",
                        "South",
                        "East",
                        "West",
                        "North-East",
                        "South-East",
                        "North-West",
                        "South-West",
                        "Don't Know",
                      ], hint: "Select"),
                    ),

                    const SizedBox(height: 30),

                    // ── Save & Continue button ───────────────────────────────
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: loading ? null : handleNext,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xff0f766e),
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                          elevation: 0,
                        ),
                        child: loading
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2,
                                ),
                              )
                            : const Text(
                                "Save & Continue",
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.white,
                                ),
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
