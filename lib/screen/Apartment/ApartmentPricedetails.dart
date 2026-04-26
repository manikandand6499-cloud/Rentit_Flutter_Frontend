import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class ApartmentRentalDetailsScreen extends StatefulWidget {
  const ApartmentRentalDetailsScreen({super.key});

  @override
  State<ApartmentRentalDetailsScreen> createState() =>
      _ApartmentRentalDetailsScreenState();
}

class _ApartmentRentalDetailsScreenState
    extends State<ApartmentRentalDetailsScreen> {
  final String API_BASE = "https://rentit-vp5s.onrender.com";

  // ── Form state ─────────────────────────────────────────────────────────────
  String rentType = "rent";
  String expectedRent = "";
  String deposit = "";
  String maintenanceAmount = "";
  String maintenance = "";
  String availableFrom = "";
  bool rentNegotiable = false;
  List<String> preferredTenant = [];
  String furnishing = "";
  String parking = "";
  String description = "";
  bool saving = false;

  final List<String> tenants = [
    "Anyone",
    "Family",
    "Bachelor Male",
    "Bachelor Female",
    "Company",
  ];

  // ── Toggle tenant ──────────────────────────────────────────────────────────
  void toggleTenant(String val) {
    setState(() {
      preferredTenant.contains(val)
          ? preferredTenant.remove(val)
          : preferredTenant.add(val);
    });
  }

  // ── Submit ─────────────────────────────────────────────────────────────────
  Future<void> handleSubmit() async {
    try {
      setState(() => saving = true);

      final prefs = await SharedPreferences.getInstance();
      final propertyId = prefs.getInt("propertyId");
      final token = prefs.getString("token");

      if (propertyId == null) {
        showSnack("Property ID missing");
        return;
      }

      final payload = <String, dynamic>{
        "rentType": rentType,
        "expectedRent": int.tryParse(expectedRent) ?? 0,
        "deposit": int.tryParse(deposit) ?? 0,
        if (maintenanceAmount.isNotEmpty)
          "maintenanceAmount": maintenanceAmount,
        if (maintenance.isNotEmpty) "maintenance": maintenance,
        "rentNegotiable": rentNegotiable,
        if (availableFrom.isNotEmpty) "availableFrom": availableFrom,
        if (preferredTenant.isNotEmpty) "preferredTenant": preferredTenant,
        if (furnishing.isNotEmpty) "furnishing": furnishing,
        if (parking.isNotEmpty) "parking": parking,
        if (description.isNotEmpty) "description": description,
      };

      final res = await http.put(
        Uri.parse("$API_BASE/property/$propertyId/rent"),
        headers: {
          "Authorization": "Bearer $token",
          "Content-Type": "application/json",
        },
        body: jsonEncode(payload),
      );

      if (res.statusCode == 200) {
        showSnack("Saved 🚀");
        if (mounted) Navigator.pushNamed(context, "/apartmentAmenities");
      } else {
        final data = jsonDecode(res.body);
        throw Exception(data["message"] ?? "Failed");
      }
    } catch (e) {
      showSnack("Error: $e");
    } finally {
      setState(() => saving = false);
    }
  }

  void showSnack(String msg) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));

  // ── Reusable widgets ───────────────────────────────────────────────────────

  Widget _label(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 7),
    child: Text(
      text,
      style: const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: Color(0xff444444),
      ),
    ),
  );

  Widget _inputField({
    required String hint,
    TextInputType keyboard = TextInputType.text,
    required void Function(String) onChanged,
  }) => TextField(
    keyboardType: keyboard,
    style: const TextStyle(fontSize: 14),
    decoration: InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(color: Color(0xffaaaaaa), fontSize: 14),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: Color(0xffcccccc)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: Color(0xffcccccc)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: Color(0xff0f766e), width: 1.5),
      ),
    ),
    onChanged: onChanged,
  );

  Widget _dropdown({
    required String value,
    required List<String> items,
    required void Function(String) onChanged,
    String hint = "Select",
  }) => DropdownButtonFormField<String>(
    value: value.isEmpty ? null : value,
    style: const TextStyle(fontSize: 14, color: Colors.black87),
    decoration: InputDecoration(
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: Color(0xffcccccc)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: Color(0xffcccccc)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: Color(0xff0f766e), width: 1.5),
      ),
    ),
    hint: Text(
      hint,
      style: const TextStyle(color: Color(0xffaaaaaa), fontSize: 14),
    ),
    items: items
        .map((e) => DropdownMenuItem(value: e, child: Text(e)))
        .toList(),
    onChanged: (val) => onChanged(val ?? ""),
  );

  /// Two-column row
  Widget _row(Widget left, Widget right) => Row(
    children: [
      Expanded(child: left),
      const SizedBox(width: 14),
      Expanded(child: right),
    ],
  );

  Widget _divider() => const Padding(
    padding: EdgeInsets.symmetric(vertical: 20),
    child: Divider(color: Color(0xffeeeeee), thickness: 1),
  );

  // ── Build ──────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xfff0f2f5),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 28, 20, 40),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 600),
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
                padding: const EdgeInsets.all(24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // ── Title ─────────────────────────────────────────────
                    const Text(
                      "Rent & Price Details",
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),

                    const SizedBox(height: 22),

                    // ── Rent type radios ──────────────────────────────────
                    Row(
                      children: [
                        Radio<String>(
                          value: "rent",
                          groupValue: rentType,
                          activeColor: const Color(0xff0f766e),
                          onChanged: (v) => setState(() => rentType = v!),
                        ),
                        const Text("Only Rent", style: TextStyle(fontSize: 14)),
                        const SizedBox(width: 20),
                        Radio<String>(
                          value: "lease",
                          groupValue: rentType,
                          activeColor: const Color(0xff0f766e),
                          onChanged: (v) => setState(() => rentType = v!),
                        ),
                        const Text(
                          "Only Lease",
                          style: TextStyle(fontSize: 14),
                        ),
                      ],
                    ),

                    const SizedBox(height: 18),

                    // ── Row 1: Expected Rent | Deposit ────────────────────
                    _row(
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _label("Expected Rent"),
                          _inputField(
                            hint: "Rent",
                            keyboard: TextInputType.number,
                            onChanged: (v) => setState(() => expectedRent = v),
                          ),
                        ],
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _label("Deposit"),
                          _inputField(
                            hint: "Deposit",
                            keyboard: TextInputType.number,
                            onChanged: (v) => setState(() => deposit = v),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 16),

                    // ── Row 2: Maintenance Amount | Maintenance Type ───────
                    _row(
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _label("Maintenance Amount"),
                          _inputField(
                            hint: "Maintenance",
                            keyboard: TextInputType.number,
                            onChanged: (v) =>
                                setState(() => maintenanceAmount = v),
                          ),
                        ],
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _label("Maintenance Type"),
                          _dropdown(
                            value: maintenance,
                            items: ["Included", "500", "1000"],
                            hint: "Select",
                            onChanged: (v) => setState(() => maintenance = v),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 16),

                    // ── Row 3: Available From | Rent Negotiable ───────────
                    _row(
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _label("Available From"),
                          GestureDetector(
                            onTap: () async {
                              final picked = await showDatePicker(
                                context: context,
                                initialDate: DateTime.now(),
                                firstDate: DateTime.now(),
                                lastDate: DateTime.now().add(
                                  const Duration(days: 730),
                                ),
                                builder: (ctx, child) => Theme(
                                  data: Theme.of(ctx).copyWith(
                                    colorScheme: const ColorScheme.light(
                                      primary: Color(0xff0f766e),
                                    ),
                                  ),
                                  child: child!,
                                ),
                              );
                              if (picked != null) {
                                setState(
                                  () => availableFrom =
                                      "${picked.year}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}",
                                );
                              }
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 13,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                border: Border.all(
                                  color: const Color(0xffcccccc),
                                ),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    availableFrom.isEmpty
                                        ? "Select date"
                                        : availableFrom,
                                    style: TextStyle(
                                      fontSize: 14,
                                      color: availableFrom.isEmpty
                                          ? const Color(0xffaaaaaa)
                                          : Colors.black87,
                                    ),
                                  ),
                                  const Icon(
                                    Icons.calendar_today,
                                    size: 16,
                                    color: Color(0xff888888),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      // Rent Negotiable checkbox
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _label(""),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Checkbox(
                                value: rentNegotiable,
                                activeColor: const Color(0xff0f766e),
                                onChanged: (v) =>
                                    setState(() => rentNegotiable = v ?? false),
                              ),
                              const Text(
                                "Rent Negotiable",
                                style: TextStyle(fontSize: 14),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    _divider(),

                    // ── Preferred Tenants ─────────────────────────────────
                    const Text(
                      "Preferred Tenants",
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),

                    const SizedBox(height: 14),

                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: tenants.map((t) {
                        final selected = preferredTenant.contains(t);
                        return GestureDetector(
                          onTap: () => toggleTenant(t),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: selected
                                  ? const Color(0xff0f766e)
                                  : Colors.white,
                              border: Border.all(
                                color: selected
                                    ? const Color(0xff0f766e)
                                    : const Color(0xffcccccc),
                              ),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              t,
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

                    _divider(),

                    // ── Row 4: Furnishing | Parking ───────────────────────
                    _row(
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _label("Furnishing"),
                          _dropdown(
                            value: furnishing,
                            items: [
                              "Fully furnished",
                              "Semi-furnished",
                              "Unfurnished",
                            ],
                            hint: "Select",
                            onChanged: (v) => setState(() => furnishing = v),
                          ),
                        ],
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _label("Parking"),
                          _dropdown(
                            value: parking,
                            items: ["Bike", "Car", "Both", "None"],
                            hint: "Select",
                            onChanged: (v) => setState(() => parking = v),
                          ),
                        ],
                      ),
                    ),

                    _divider(),

                    // ── Description ───────────────────────────────────────
                    _label("Description"),
                    TextField(
                      maxLines: 4,
                      style: const TextStyle(fontSize: 14),
                      decoration: InputDecoration(
                        hintText: "Write something about your property...",
                        hintStyle: const TextStyle(
                          color: Color(0xffaaaaaa),
                          fontSize: 14,
                        ),
                        contentPadding: const EdgeInsets.all(14),
                        filled: true,
                        fillColor: Colors.white,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: const BorderSide(
                            color: Color(0xffcccccc),
                          ),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: const BorderSide(
                            color: Color(0xffcccccc),
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: const BorderSide(
                            color: Color(0xff0f766e),
                            width: 1.5,
                          ),
                        ),
                      ),
                      onChanged: (v) => setState(() => description = v),
                    ),

                    const SizedBox(height: 28),

                    // ── Save & Continue button ────────────────────────────
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: saving ? null : handleSubmit,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xff0f766e),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                          elevation: 0,
                        ),
                        child: saving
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
