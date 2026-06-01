// ApartmentPropertydetails.dart
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

// ── Design tokens (reference image) ────────────────────────────────────────
const Color _kScaffold    = Color(0xFFFFFFFF);
const Color _kCardBg      = Color(0xFFFFFFFF);
const Color _kCardBorder  = Color(0xFFE8ECF0);
const Color _kLabelColor  = Color(0xFF8A97A8);
const Color _kHintColor   = Color(0xFFB0BAC5);
const Color _kPrimaryText = Color(0xFF1A2332);
const Color _kInputBg     = Color(0xFFF8FAFC);
const Color _kInputBorder = Color(0xFFE4E9F0);
const Color _kAccent      = Color(0xFF2C3E50); // dark navy
const Color _kProgressFg  = Color(0xFF2C3E50);
const Color _kProgressBg  = Color(0xFFE4E9F0);

class ApartmentPropertyDetailsScreen extends StatefulWidget {
  final int apartmentId;

  const ApartmentPropertyDetailsScreen({
    super.key,
    required this.apartmentId,
  });

  @override
  State<ApartmentPropertyDetailsScreen> createState() =>
      _ApartmentPropertyDetailsScreenState();
}

class _ApartmentPropertyDetailsScreenState
    extends State<ApartmentPropertyDetailsScreen> {
  final String API_BASE = "https://rentit-18-05.onrender.com";

  // ── All existing state — untouched ──────────────────────────────────────────
  final Map<String, dynamic> formData = {
    "propertyType2": "",
    "apartmentType": "",
    "buildingType":  "",
    "furnishing":    "",
    "bhkType":       "",
    "floor":         "",
    "totalFloor":    "",
    "builtUpArea":   "",
    "propertyAge":   "",
    "facing":        "",
  };

  List<String> features = [];
  bool loading = false;

  // ── Lifecycle — untouched ───────────────────────────────────────────────────
  @override
  void initState() {
    super.initState();
    loadPropertyDetails();
  }

  // ── API: Load existing property details — untouched ─────────────────────────
  Future<void> loadPropertyDetails() async {
    try {
      final prefs      = await SharedPreferences.getInstance();
      final token      = prefs.getString("token");
      final propertyId = widget.apartmentId;

      debugPrint("PROPERTY ID 👉 $propertyId");
      debugPrint("TOKEN 👉 $token");

      if (token == null || token.isEmpty) return;

      setState(() => loading = true);

      final response = await http.get(
        Uri.parse("$API_BASE/apartment/$propertyId"),
        headers: {
          "Authorization": "Bearer $token",
          "Content-Type": "application/json",
        },
      );

      debugPrint("LOAD STATUS 👉 ${response.statusCode}");
      debugPrint("LOAD BODY 👉 ${response.body}");

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        if (!mounted) return;

        setState(() {
          formData["propertyType2"] = data["propertyType2"]?.toString() ?? "";
          formData["apartmentType"] = data["apartmentType"]?.toString() ?? "";
          formData["buildingType"]  = data["buildingType"]?.toString()  ?? "";
          formData["bhkType"]       = data["bhkType"]?.toString()       ?? "";
          formData["floor"]         = data["floor"]?.toString()         ?? "";
          formData["totalFloor"]    = data["totalFloor"]?.toString()    ?? "";
          formData["builtUpArea"]   = data["builtUpArea"]?.toString()   ?? "";
          formData["propertyAge"]   = data["propertyAge"]?.toString()   ?? "";
          formData["facing"]        = data["facing"]?.toString()        ?? "";
          formData["furnishing"]    = data["furnishing"]?.toString()    ?? "";

          if (data["otherFeatures"] is Map &&
              data["otherFeatures"]["features"] is List) {
            features = List<String>.from(data["otherFeatures"]["features"]);
          }
        });
      }
    } catch (e) {
      debugPrint("loadPropertyDetails error 👉 $e");
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  // ── API: Save & continue — untouched ────────────────────────────────────────
  void handleChange(String key, String value) {
    setState(() => formData[key] = value);
  }

  Future<void> handleNext() async {
      if (formData["apartmentType"].toString().trim().isEmpty) {
    showSnack("Please select Apartment Type");
    return;
  }

  if (formData["bhkType"].toString().trim().isEmpty) {
    showSnack("Please select BHK Type");
    return;
  }

  if (formData["builtUpArea"].toString().trim().isEmpty) {
    showSnack("Please enter Property Size");
    return;
  }

  if (formData["propertyAge"].toString().trim().isEmpty) {
    showSnack("Please select Property Age");
    return;
  }

  if (formData["floor"].toString().trim().isEmpty) {
    showSnack("Please enter Floor");
    return;
  }

  if (formData["totalFloor"].toString().trim().isEmpty) {
    showSnack("Please enter Total Floor");
    return;
  }

  // Apartment Name mandatory except Independent House/Villa
  if (formData["apartmentType"] != "Independent House/Villa" &&
      formData["buildingType"].toString().trim().isEmpty) {
    showSnack("Please enter Apartment Name");
    return;
  }
    try {
      setState(() => loading = true);

      final prefs      = await SharedPreferences.getInstance();
      final token      = prefs.getString("token");
      final propertyId = widget.apartmentId;

      debugPrint("PROPERTY ID USED FOR PUT 👉 $propertyId");
      debugPrint("TOKEN 👉 $token");

      if (token == null || token.isEmpty) {
        showSnack("Session expired. Please login again ❌");
        return;
      }

      final payload = {
        if (formData["propertyType2"] != "")
          "propertyType2": formData["propertyType2"],
        if (formData["apartmentType"] != "")
          "apartmentType": formData["apartmentType"],
        if (formData["buildingType"] != "")
          "buildingType": formData["buildingType"],
        if (formData["bhkType"] != "")
          "bhkType": formData["bhkType"],
        if (formData["floor"] != "")
          "floor": int.tryParse(formData["floor"]),
        if (formData["totalFloor"] != "")
          "totalFloor": int.tryParse(formData["totalFloor"]),
        if (formData["builtUpArea"] != "")
          "builtUpArea": int.tryParse(formData["builtUpArea"]),
        if (formData["propertyAge"] != "")
          "propertyAge": formData["propertyAge"],
        "facing": formData["facing"],
        if (formData["furnishing"] != "")
          "furnishing": formData["furnishing"],
        if (features.isNotEmpty)
          "otherFeatures": {"features": features},
      };

      debugPrint("PAYLOAD 👉 $payload");

      final res = await http.put(
        Uri.parse("$API_BASE/apartment/$propertyId"),
        headers: {
          "Authorization": "Bearer $token",
          "Content-Type": "application/json",
        },
        body: jsonEncode(payload),
      );

      debugPrint("PUT STATUS 👉 ${res.statusCode}");
      debugPrint("PUT BODY 👉 ${res.body}");

      if (res.statusCode == 200) {
        showSnack("Saved 🚀");
        if (mounted) {
          Navigator.pushNamed(
            context,
            "/apartmentlocationdetails",
            arguments: {"apartmentId": propertyId},
          );
        }
      } else {
        final data = jsonDecode(res.body);
        throw Exception(data["message"] ?? "Unknown error");
      }
    } catch (e) {
      showSnack("Error: $e");
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  void showSnack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg, style: const TextStyle(color: Colors.white)),
        backgroundColor: _kAccent,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }

  // ══════════════════════════════════════════════════════════════════════════════
  // UI HELPERS — redesigned to match reference image
  // ══════════════════════════════════════════════════════════════════════════════

  /// Progress bar — 2 of 7 filled (matches "2 / 7" in AppBar)
  Widget _progressBar() {
    const total   = 7;
    const current = 2;
    return Row(
      children: List.generate(total, (i) {
        final active = i < current;
        return Expanded(
          child: Container(
            margin: EdgeInsets.only(right: i < total - 1 ? 5 : 0),
            height: 3.5,
            decoration: BoxDecoration(
              color: active ? _kProgressFg : _kProgressBg,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
        );
      }),
    );
  }

  /// Card wrapper — white card with border + subtle shadow
  Widget _card({required Widget child}) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      decoration: BoxDecoration(
        color: _kCardBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _kCardBorder, width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.035),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: child,
    );
  }

  /// Uppercase label with optional asterisk — matches reference image exactly
  Widget _label(String text, {bool required = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Text(
            text.toUpperCase(),
            style: const TextStyle(
              color: _kLabelColor,
              fontSize: 11,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.7,
            ),
          ),
          if (required)
            const Text(
              " *",
              style: TextStyle(
                color: _kLabelColor,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
        ],
      ),
    );
  }

  /// Input decoration — matches reference: light fill, rounded, subtle border
  InputDecoration _inputDec({String? hint, Widget? suffix}) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: _kHintColor, fontSize: 14),
      filled: true,
      fillColor: _kInputBg,
      suffixIcon: suffix,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: _kInputBorder),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: _kInputBorder),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: _kAccent, width: 1.5),
      ),
    );
  }

  /// Text input field — same logic, new look
  Widget _inputField(
    String label,
    String key, {
    String hint = "",
    TextInputType type = TextInputType.text,
    bool required = false,
  }) {
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _label(label, required: required),
          TextField(
            keyboardType: type,
            controller: TextEditingController(text: formData[key] as String)
              ..selection = TextSelection.collapsed(
                offset: (formData[key] as String).length,
              ),
            style: const TextStyle(
              color: _kPrimaryText,
              fontSize: 15,
              fontWeight: FontWeight.w500,
            ),
            decoration: _inputDec(hint: hint.isEmpty ? label : hint),
            onChanged: (val) => handleChange(key, val),
          ),
        ],
      ),
    );
  }

  /// Dropdown field — same logic, new look
  Widget _dropdownField(
    String label,
    String key,
    List<String> items, {
    String hint = "Select",
    bool required = false,
  }) {
    final currentValue = formData[key] == "" ? null : formData[key] as String;
    final safeValue =
        (currentValue != null && items.contains(currentValue))
            ? currentValue
            : null;

    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _label(label, required: required),
          DropdownButtonFormField<String>(
            value: safeValue,
            hint: Text(
              hint,
              style: const TextStyle(color: _kHintColor, fontSize: 14),
            ),
            icon: const Icon(
              Icons.keyboard_arrow_down_rounded,
              color: _kLabelColor,
            ),
            dropdownColor: _kCardBg,
            style: const TextStyle(
              color: _kPrimaryText,
              fontSize: 15,
              fontWeight: FontWeight.w500,
            ),
            decoration: _inputDec(),
            items: items
                .map(
                  (e) => DropdownMenuItem(
                    value: e,
                    child: Text(
                      e,
                      style: const TextStyle(
                        color: _kPrimaryText,
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                )
                .toList(),
            onChanged: (val) => handleChange(key, val ?? ""),
          ),
        ],
      ),
    );
  }

  /// Two fields side-by-side inside a single card — matches Floor/Total Floor card
  Widget _twoColumnCard({
    required String leftLabel,
    required String leftKey,
    required String leftHint,
    required String rightLabel,
    required String rightKey,
    required String rightHint,
    bool leftRequired  = false,
    bool rightRequired = false,
    TextInputType type = TextInputType.number,
  }) {
    return _card(
      child: Row(
        children: [
          // Left
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _label(leftLabel, required: leftRequired),
                TextField(
                  keyboardType: type,
                  controller:
                      TextEditingController(text: formData[leftKey] as String)
                        ..selection = TextSelection.collapsed(
                          offset: (formData[leftKey] as String).length,
                        ),
                  style: const TextStyle(
                    color: _kPrimaryText,
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                  ),
                  decoration: _inputDec(hint: leftHint),
                  onChanged: (val) => handleChange(leftKey, val),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          // Right
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _label(rightLabel, required: rightRequired),
                TextField(
                  keyboardType: type,
                  controller:
                      TextEditingController(text: formData[rightKey] as String)
                        ..selection = TextSelection.collapsed(
                          offset: (formData[rightKey] as String).length,
                        ),
                  style: const TextStyle(
                    color: _kPrimaryText,
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                  ),
                  decoration: _inputDec(hint: rightHint),
                  onChanged: (val) => handleChange(rightKey, val),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── Build ───────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _kScaffold,
      appBar: AppBar(
        backgroundColor: _kCardBg,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        // Back button — rounded square pill matching reference
        leading: GestureDetector(
          onTap: () => Navigator.maybePop(context),
          child: Container(
            margin: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: const Color(0xFFF4F6F9),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: _kCardBorder),
            ),
            child: const Icon(
              Icons.chevron_left_rounded,
              color: _kPrimaryText,
              size: 22,
            ),
          ),
        ),
        title: const Text(
          "Property Details",
          style: TextStyle(
            color: _kPrimaryText,
            fontSize: 17,
            fontWeight: FontWeight.w700,
          ),
        ),
        centerTitle: true,
        // "2 / 7" counter on right — matches reference
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Center(
              child: Text(
                "2 / 7",
                style: TextStyle(
                  color: _kLabelColor,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
        // Segmented progress bar below AppBar title
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(14),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: _progressBar(),
          ),
        ),
      ),
      body: loading
          ? const Center(
              child: CircularProgressIndicator(
                color: _kAccent,
                strokeWidth: 2,
              ),
            )
          : Column(
              children: [
                // ── Scrollable form ───────────────────────────────────────
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Apartment Type
                        _dropdownField(
                          "Apartment Type",
                          "apartmentType",
                          [
                            "Apartment",
                            "Independent House/Villa",
                            "Gated Community Villa",
                          ],
                          hint: "Select apartment type",
                          required: true,
                        ),

                        // Apartment Name — hidden for Independent House/Villa
                        if (formData["apartmentType"] != "Independent House/Villa" &&
                            formData["apartmentType"] != "")
                          _inputField(
                            "Apartment Name",
                            "buildingType",
                            hint: "Enter apartment name...",
                          ),

                        // BHK Type
                        _dropdownField(
                          "BHK Type",
                          "bhkType",
                          ["1 RK", "2 BHK", "3 BHK", "4 BHK", "4+ BHK"],
                          hint: "Select BHK type",
                          required: true,
                        ),

                        // Property Size (Built-up Area)
                        _inputField(
                          "Property Size",
                          "builtUpArea",
                          hint: "Built Up Area (Sq. Ft.)",
                          type: TextInputType.number,
                          required: true,
                        ),

                        // Facing
                        _dropdownField(
                          "Facing",
                          "facing",
                          [
                            "North",
                            "South",
                            "East",
                            "West",
                            "North-East",
                            "South-East",
                            "North-West",
                            "South-West",
                            "Don't Know",
                          ],
                          hint: "Select",
                        ),

                        // Property Age
                        _dropdownField(
                          "Property Age",
                          "propertyAge",
                          [
                            "Less than a year",
                            "1 to 3 year",
                            "3 to 5 year",
                            "5 to 10 year",
                            "more than 10 year",
                          ],
                          hint: "Select Property Age",
                          required: true,
                        ),

                        // Floor + Total Floor — side by side in one card
                        _twoColumnCard(
                          leftLabel:     "Floor",
                          leftKey:       "floor",
                          leftHint:      "Select",
                          leftRequired:  true,
                          rightLabel:    "Total Floor",
                          rightKey:      "totalFloor",
                          rightHint:     "Select",
                          rightRequired: true,
                        ),

                        const SizedBox(height: 8),
                      ],
                    ),
                  ),
                ),

                // ── Sticky "Save and Continue" button — matches reference ──
                Container(
                  color: _kCardBg,
                  padding: EdgeInsets.fromLTRB(
                    16,
                    12,
                    16,
                    12 + MediaQuery.of(context).padding.bottom,
                  ),
                  child: SizedBox(
                    width: double.infinity,
                    height: 54,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _kAccent,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: loading ? null : handleNext,
                      child: loading
                          ? const SizedBox(
                              width: 22,
                              height: 22,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2,
                              ),
                            )
                          : const Text(
                              "Save and Continue",
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.3,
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