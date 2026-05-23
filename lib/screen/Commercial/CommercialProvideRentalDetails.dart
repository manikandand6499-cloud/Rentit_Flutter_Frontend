// CommercialProvideRentalDetails.dart
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

const Color kPrimary = Color(0xFF2F3E4D);
const Color kSurface = Color(0xFF3A4D5C);
const Color kText = Colors.white;
const Color kSubText = Color(0xFFB0BEC5);

class CommercialProvideRentalDetails extends StatefulWidget {
  const CommercialProvideRentalDetails({super.key});

  @override
  State<CommercialProvideRentalDetails> createState() =>
      _CommercialProvideRentalDetailsState();
}

class _CommercialProvideRentalDetailsState
    extends State<CommercialProvideRentalDetails> {
  final String API_BASE = "http://10.128.3.103:5000";

  bool loading = false;
  bool dataLoading = true;

  // ── Controllers ────────────────────────────────────────────────────────────
  late TextEditingController expectedRentCtrl;
  late TextEditingController depositCtrl;
  late TextEditingController maintenanceCtrl;
  late TextEditingController otherTagsCtrl;

  // ── Form State ─────────────────────────────────────────────────────────────
  final Map<String, dynamic> form = {
    "expectedRent": "",
    "deposit": "",
    "rentNegotiable": false,
    "depositNegotiable": false,
    "maintenanceExtra": false,
    "maintenanceAmount": "",
    "leaseDuration": "",
    "lockinPeriod": "",
    "availableFrom": "",
    "idealFor": <String>[],
    "addOthertags": "",
  };

  // ── Lifecycle ──────────────────────────────────────────────────────────────
  @override
  void initState() {
    super.initState();

    expectedRentCtrl = TextEditingController();
    depositCtrl      = TextEditingController();
    maintenanceCtrl  = TextEditingController();
    otherTagsCtrl    = TextEditingController();

    loadExistingData();
  }

  @override
  void dispose() {
    expectedRentCtrl.dispose();
    depositCtrl.dispose();
    maintenanceCtrl.dispose();
    otherTagsCtrl.dispose();
    super.dispose();
  }

  // ── Load Existing Data ─────────────────────────────────────────────────────
  Future<void> loadExistingData() async {
    try {
      final prefs      = await SharedPreferences.getInstance();
      final propertyId = prefs.getInt("commercialId");
      final token      = prefs.getString("token");

      if (propertyId == null || token == null) {
        if (mounted) setState(() => dataLoading = false);
        return;
      }

      final res = await http.get(
        Uri.parse("$API_BASE/commercial/$propertyId"),
        headers: {
          "Authorization": "Bearer $token",
          "Content-Type": "application/json",
        },
      );

      debugPrint("📦 RENTAL RESPONSE => ${res.body}");

      if (!mounted) return;

      if (res.statusCode != 200) {
        setState(() => dataLoading = false);
        return;
      }

      final data = jsonDecode(res.body);

      setState(() {
        // ── Numeric fields
        form["expectedRent"]    = data["expectedRent"]?.toString() ?? "";
        form["deposit"]         = data["deposit"]?.toString() ?? "";
        form["maintenanceAmount"] = data["maintenanceAmount"]?.toString() ?? "";

        expectedRentCtrl.text = form["expectedRent"];
        depositCtrl.text      = form["deposit"];
        maintenanceCtrl.text  = form["maintenanceAmount"];

        // ── Boolean fields
        form["rentNegotiable"]    = data["rentNegotiable"]    ?? false;
        form["depositNegotiable"] = data["depositNegotiable"] ?? false;
        form["maintenanceExtra"]  = data["maintenanceExtra"]  ?? false;

        // ── Dropdowns
        form["leaseDuration"] = data["leaseDuration"]?.toString() ?? "";
        form["lockinPeriod"]  = data["lockinPeriod"]?.toString()  ?? "";

        // ── Date — strip time portion if present (e.g. "2025-06-01T00:00:00.000Z")
        final rawDate = data["availableFrom"]?.toString() ?? "";
        form["availableFrom"] = rawDate.length >= 10
            ? rawDate.substring(0, 10)
            : rawDate;

        // ── Ideal For — API may return { "types": [...] } or plain list
        if (data["idealFor"] is Map &&
            data["idealFor"]["types"] is List) {
          form["idealFor"] =
              List<String>.from(data["idealFor"]["types"]);
        } else if (data["idealFor"] is List) {
          form["idealFor"] = List<String>.from(data["idealFor"]);
        } else {
          form["idealFor"] = <String>[];
        }

        // ── Other tags
        form["addOthertags"] = data["addOthertags"]?.toString() ?? "";
        otherTagsCtrl.text   = form["addOthertags"];

        dataLoading = false;
      });
    } catch (e) {
      debugPrint("❌ Rental load error => $e");
      if (mounted) setState(() => dataLoading = false);
    }
  }

  // ── Helpers ────────────────────────────────────────────────────────────────
  void showSnack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: kSurface),
    );
  }

  void update(String key, dynamic value) {
    setState(() => form[key] = value);
  }

  void toggleIdeal(String value) {
    setState(() {
      final List<String> current = List<String>.from(form["idealFor"]);
      current.contains(value) ? current.remove(value) : current.add(value);
      form["idealFor"] = current;
    });
  }

  // ── Submit ─────────────────────────────────────────────────────────────────
  Future<void> handleSubmit() async {
    try {
      if (mounted) setState(() => loading = true);

      final prefs      = await SharedPreferences.getInstance();
      final propertyId = prefs.getInt("commercialId");
      final token      = prefs.getString("token");

      if (propertyId == null) {
        if (mounted) showSnack("Property ID Missing");
        return;
      }
      if (token == null) {
        if (mounted) showSnack("Login Required");
        return;
      }

      final payload = {
        "expectedRent":     int.tryParse(form["expectedRent"].toString()),
        "deposit":          int.tryParse(form["deposit"].toString()),
        "maintenanceAmount":int.tryParse(form["maintenanceAmount"].toString()),
        "rentNegotiable":   form["rentNegotiable"],
        "depositNegotiable":form["depositNegotiable"],
        "maintenanceExtra": form["maintenanceExtra"],
        "leaseDuration":    form["leaseDuration"],
        "lockinPeriod":     form["lockinPeriod"],
        "availableFrom":    form["availableFrom"],
        "idealFor":         {"types": form["idealFor"]},
        "addOthertags":     form["addOthertags"],
        "currentStep":      4,
      };

      final response = await http.put(
        Uri.parse("$API_BASE/commercial/$propertyId"),
        headers: {
          "Authorization": "Bearer $token",
          "Content-Type": "application/json",
        },
        body: jsonEncode(payload),
      );

      debugPrint("STATUS => ${response.statusCode}");
      debugPrint("BODY   => ${response.body}");

      if (!mounted) return;

      if (response.statusCode == 200) {
        Navigator.pushNamed(context, "/commercialAmenities");
      } else {
        showSnack("Save Failed");
      }
    } catch (e) {
      debugPrint("ERROR => $e");
      if (mounted) showSnack("Something went wrong");
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  // ── Styled Widgets ─────────────────────────────────────────────────────────
  InputDecoration _inputDecoration({String? label}) {
    return InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(color: kSubText),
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

  Widget _numberField(
    String label,
    String key,
    TextEditingController controller,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionLabel(label),
        TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          style: const TextStyle(color: kText),
          decoration: _inputDecoration(),
          onChanged: (v) => update(key, v),
        ),
        const SizedBox(height: 16),
      ],
    );
  }

  Widget _dropdown(String label, String key, List<String> items) {
    // Ensure the current value is in the items list; otherwise null
    final currentValue =
        items.contains(form[key]) ? form[key] as String : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionLabel(label),
        DropdownButtonFormField<String>(
          value: currentValue,
          dropdownColor: kSurface,
          style: const TextStyle(color: kText),
          decoration: _inputDecoration(),
          items: items.map((item) {
            return DropdownMenuItem(
              value: item,
              child: Text(item, style: const TextStyle(color: kText)),
            );
          }).toList(),
          onChanged: (value) => update(key, value ?? ""),
        ),
        const SizedBox(height: 16),
      ],
    );
  }

  Widget _styledCheckbox(String label, String key) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: kSurface,
        borderRadius: BorderRadius.circular(10),
      ),
      child: CheckboxListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 12),
        value: form[key] == true,
        title: Text(
          label,
          style: const TextStyle(color: kText, fontSize: 14),
        ),
        checkColor: kPrimary,
        side: const BorderSide(color: kSubText),
        onChanged: (value) => update(key, value ?? false),
      ),
    );
  }

  Widget _datePicker(String label, String key) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionLabel(label),
        GestureDetector(
          onTap: () async {
            final currentDate = form[key] != null &&
                    (form[key] as String).length == 10
                ? DateTime.tryParse(form[key]) ?? DateTime.now()
                : DateTime.now();

            final picked = await showDatePicker(
              context: context,
              firstDate: DateTime(2024),
              lastDate: DateTime(2035),
              initialDate: currentDate,
              builder: (context, child) {
                return Theme(
                  data: Theme.of(context).copyWith(
                    colorScheme: const ColorScheme.dark(
                      primary: Colors.lightBlueAccent,
                      surface: kSurface,
                    ),
                  ),
                  child: child!,
                );
              },
            );
            if (picked != null) {
              final formatted =
                  "${picked.year}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}";
              update(key, formatted);
            }
          },
          child: AbsorbPointer(
            child: TextField(
              readOnly: true,
              style: const TextStyle(color: kText),
              decoration: _inputDecoration().copyWith(
                hintText: form[key] != null && form[key] != ""
                    ? form[key]
                    : "Select date",
                hintStyle: TextStyle(
                  color: form[key] != null && form[key] != ""
                      ? kText
                      : kSubText,
                ),
                suffixIcon: const Icon(
                  Icons.calendar_today,
                  color: kSubText,
                  size: 18,
                ),
              ),
              controller: TextEditingController(
                text: form[key]?.toString() ?? "",
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
      ],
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
          "Provide Rental Details",
          style: TextStyle(color: kText, fontWeight: FontWeight.bold),
        ),
      ),
      body: dataLoading
          ? const Center(
              child: CircularProgressIndicator(color: Colors.lightBlueAccent),
            )
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ── Rent & Deposit ────────────────────────────────────────
                  _numberField("Expected Rent (₹)", "expectedRent", expectedRentCtrl),
                  _numberField("Deposit (₹)", "deposit", depositCtrl),

                  // ── Checkboxes ────────────────────────────────────────────
                  _styledCheckbox("Rent Negotiable", "rentNegotiable"),
                  _styledCheckbox("Deposit Negotiable", "depositNegotiable"),
                  _styledCheckbox("Maintenance Extra", "maintenanceExtra"),

                  // ── Conditional Maintenance Field ─────────────────────────
                  if (form["maintenanceExtra"] == true) ...[
                    const SizedBox(height: 8),
                    _numberField(
                      "Monthly Maintenance (₹)",
                      "maintenanceAmount",
                      maintenanceCtrl,
                    ),
                  ],

                  const SizedBox(height: 8),

                  // ── Dropdowns ─────────────────────────────────────────────
                  _dropdown("Lease Duration", "leaseDuration", [
                    "1 year",
                    "2 years",
                    "3 years",
                  ]),
                  _dropdown("Lock-in Period", "lockinPeriod", [
                    "6 months",
                    "1 year",
                  ]),

                  // ── Date Picker ───────────────────────────────────────────
                  _datePicker("Available From", "availableFrom"),

                  const SizedBox(height: 4),

                  // ── Ideal For ─────────────────────────────────────────────
                  const Text(
                    "Ideal For",
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: kText,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      "Bank",
                      "Service Center",
                      "Show Room",
                      "ATM",
                      "Retail",
                    ].map((item) {
                      final selected =
                          List<String>.from(form["idealFor"]).contains(item);
                      return ChoiceChip(
                        label: Text(
                          item,
                          style: TextStyle(
                            color: selected ? kPrimary : kText,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        selected: selected,
                        selectedColor: Colors.lightBlueAccent,
                        backgroundColor: kSurface,
                        side: BorderSide(
                          color: selected
                              ? Colors.lightBlueAccent
                              : Colors.transparent,
                        ),
                        onSelected: (_) => toggleIdeal(item),
                      );
                    }).toList(),
                  ),

                  const SizedBox(height: 20),

                  // ── Other Tags ────────────────────────────────────────────
                  _sectionLabel("Add Other Tags"),
                  TextField(
                    controller: otherTagsCtrl,
                    style: const TextStyle(color: kText),
                    decoration: _inputDecoration(),
                    onChanged: (v) => update("addOthertags", v),
                  ),

                  const SizedBox(height: 30),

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
                      onPressed: loading ? null : handleSubmit,
                      child: loading
                          ? const CircularProgressIndicator(color: kPrimary)
                          : const Text(
                              "Save & Continue",
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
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