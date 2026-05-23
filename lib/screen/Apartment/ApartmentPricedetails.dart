// ApartmentPricedetails.dart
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
  @override
  void initState() {
    super.initState();
    loadExistingData();
  }

  final String API_BASE = "http://10.128.3.103:5000";

  // ── Theme color ─────────────────────────────────────────────────────────────
  static const Color kPrimary = Color(0xff2F3E4D);
  static const Color kPrimaryLight = Color(0xff3d5166);
  static const Color kBackground = Color(0xfff0f2f5);
  static const Color kBorder = Color(0xffcccccc);
  static const Color kHint = Color(0xffaaaaaa);
  static const Color kLabel = Color(0xff444444);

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

  Future<void> handleSubmit() async {
    try {
      setState(() => saving = true);

      final prefs = await SharedPreferences.getInstance();

      // ✅ Correct apartment ID key
      final int? apartmentId = prefs.getInt("apartmentId");

      // ✅ Read token from all possible keys
      final String? token =
          prefs.getString("accessToken") ??
          prefs.getString("access_token") ??
          prefs.getString("token");

      if (apartmentId == null) {
        showSnack("Apartment ID missing");
        return;
      }

      if (token == null || token.isEmpty) {
        showSnack("Please login again");
        return;
      }

      final payload = {
        "rentType": rentType,

        if (expectedRent.trim().isNotEmpty)
          "expectedRent": int.tryParse(expectedRent),

        if (deposit.trim().isNotEmpty) "deposit": int.tryParse(deposit),

        if (maintenance == "Maintenance Extra" &&
            maintenanceAmount.trim().isNotEmpty)
          "maintenanceAmount": int.tryParse(maintenanceAmount),

        if (maintenance.trim().isNotEmpty) "maintenance": maintenance.trim(),

        "rentNegotiable": rentNegotiable,

        if (availableFrom.trim().isNotEmpty)
          "availableFrom": availableFrom.trim(),

        if (preferredTenant.isNotEmpty) "preferredTenant": preferredTenant,

        if (furnishing.trim().isNotEmpty) "furnishing": furnishing.trim(),

        if (parking.trim().isNotEmpty) "parking": parking.trim(),

        if (description.trim().isNotEmpty) "description": description.trim(),
      };

      print("🏢 APARTMENT ID => $apartmentId");
      print("🔑 TOKEN => $token");
      print("📦 PAYLOAD => ${jsonEncode(payload)}");

      final res = await http.put(
        Uri.parse("$API_BASE/apartment/$apartmentId"),
        headers: {
          "Authorization": "Bearer $token",
          "Content-Type": "application/json",
        },
        body: jsonEncode(payload),
      );

      print("📡 STATUS => ${res.statusCode}");
      print("📡 BODY => ${res.body}");

      if (res.statusCode == 200 || res.statusCode == 201) {
        showSnack("Saved Successfully 🚀");

        if (mounted) {
          Navigator.pushNamed(context, "/apartmentAmenities");
        }
      } else if (res.statusCode == 401 || res.statusCode == 403) {
        showSnack(
          "Unauthorized. This apartment does not belong to the logged-in user.",
        );
      } else {
        final data = jsonDecode(res.body);
        showSnack(data["message"]?.toString() ?? "Failed to save property");
      }
    } catch (e) {
      print("ERROR 👉 $e");
      showSnack("Error: $e");
    } finally {
      if (mounted) {
        setState(() => saving = false);
      }
    }
  }

  Future<void> loadExistingData() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      // ✅ Apartment ID
      final int? apartmentId = prefs.getInt("apartmentId");

      // ✅ Try both token keys
      final String? token =
          prefs.getString(
            "accessToken",
          ) ?? // ← your app likely stores token here
          prefs.getString("access_token") ??
          prefs.getString("token");

      if (apartmentId == null) {
        debugPrint("❌ apartmentId not found");
        showSnack("Apartment ID missing");
        return;
      }

      if (token == null || token.isEmpty) {
        debugPrint("❌ token not found");
        showSnack("Please login again");
        return;
      }

      print("🏢 apartmentId: $apartmentId");
      print("🔑 token: $token");

      final response = await http.get(
        Uri.parse("$API_BASE/apartment/$apartmentId"),
        headers: {
          "Authorization": "Bearer $token",
          "Content-Type": "application/json",
        },
      );

      print("📦 STATUS: ${response.statusCode}");
      print("📦 BODY: ${response.body}");

      if (response.statusCode == 200) {
        final Map<String, dynamic> data = jsonDecode(response.body);

        if (!mounted) return;

        setState(() {
          rentType = data["rentType"]?.toString() ?? "rent";

          expectedRent = data["expectedRent"]?.toString() ?? "";

          deposit = data["deposit"]?.toString() ?? "";

          maintenance = data["maintenance"]?.toString() ?? "";

          maintenanceAmount = data["maintenanceAmount"]?.toString() ?? "";

          availableFrom = data["availableFrom"]?.toString() ?? "";

          rentNegotiable = data["rentNegotiable"] == true;

          preferredTenant = data["preferredTenant"] != null
              ? List<String>.from(data["preferredTenant"])
              : [];

          furnishing = data["furnishing"]?.toString() ?? "";

          parking = data["parking"]?.toString() ?? "";

          description = data["description"]?.toString() ?? "";
        });

        print("✅ Apartment price details loaded successfully");
      } else if (response.statusCode == 401) {
        debugPrint("❌ Unauthorized");
        showSnack("Unauthorized. Please login again.");
      } else {
        debugPrint("❌ Failed to load data: ${response.statusCode}");
        debugPrint(response.body);
      }
    } catch (e) {
      debugPrint("❌ loadExistingData() error: $e");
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
        color: kLabel,
      ),
    ),
  );

  Widget _inputField({
    required String hint,
    required String value,
    TextInputType keyboard = TextInputType.text,
    required void Function(String) onChanged,
    int maxLines = 1,
  }) {
    final controller = TextEditingController(text: value);

    // Keep cursor at end
    controller.selection = TextSelection.fromPosition(
      TextPosition(offset: controller.text.length),
    );

    return TextField(
      controller: controller,
      keyboardType: keyboard,
      maxLines: maxLines,
      style: const TextStyle(fontSize: 14),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(color: kHint, fontSize: 14),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 13,
        ),
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: kBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: kBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: kPrimary, width: 1.5),
        ),
      ),
      onChanged: onChanged,
    );
  }

  Widget _dropdown({
    required String value,
    required List<String> items,
    required void Function(String) onChanged,
    String hint = "Select",
  }) {
    // ✅ Use value only if it exists in the dropdown items.
    final String? safeValue = (value.isNotEmpty && items.contains(value))
        ? value
        : null;

    return DropdownButtonFormField<String>(
      value: safeValue,
      isExpanded: true,
      style: const TextStyle(fontSize: 14, color: Colors.black87),
      decoration: InputDecoration(
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 13,
        ),
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: kBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: kBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: kPrimary, width: 1.5),
        ),
      ),
      hint: Text(hint, style: const TextStyle(color: kHint, fontSize: 14)),
      items: items
          .map(
            (item) => DropdownMenuItem<String>(value: item, child: Text(item)),
          )
          .toList(),
      onChanged: (val) {
        if (val != null) {
          onChanged(val);
        }
      },
    );
  }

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
      backgroundColor: kBackground,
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
      "Rent & Price Details..",
      style: TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.bold,
        color: kPrimary,
      ),
    ),

    const SizedBox(height: 22),

    // ── Rent Type Radios ──────────────────────────────────
    Row(
      children: [
        Radio<String>(
          value: "rent",
          groupValue: rentType,
          activeColor: kPrimary,
          onChanged: (v) => setState(() => rentType = v!),
        ),
        const Text("Only Rent", style: TextStyle(fontSize: 14)),

        const SizedBox(width: 20),

        Radio<String>(
          value: "lease",
          groupValue: rentType,
          activeColor: kPrimary,
          onChanged: (v) => setState(() => rentType = v!),
        ),
        const Text("Only Lease", style: TextStyle(fontSize: 14)),
      ],
    ),

    const SizedBox(height: 18),

    // ── Expected Rent | Deposit ───────────────────────────
    _row(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _label("Expected Rent"),
          _inputField(
            hint: "Expected Rent",
            value: expectedRent,
            keyboard: TextInputType.number,
            onChanged: (v) =>
                setState(() => expectedRent = v),
          ),
        ],
      ),
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _label("Deposit"),
          _inputField(
            hint: "Deposit",
            value: deposit,
            keyboard: TextInputType.number,
            onChanged: (v) =>
                setState(() => deposit = v),
          ),
        ],
      ),
    ),

    const SizedBox(height: 16),

    // ── Maintenance Type ──────────────────────────────────
    _label("Maintenance Type"),
    _dropdown(
      value: maintenance,
      items: const [
        "Maintenance Included",
        "Maintenance Extra",
      ],
      hint: "Select",
      onChanged: (v) {
        setState(() {
          maintenance = v;

          // Clear amount if not extra
          if (v != "Maintenance Extra") {
            maintenanceAmount = "";
          }
        });
      },
    ),

    // ── Maintenance Amount ────────────────────────────────
    if (maintenance == "Maintenance Extra") ...[
      const SizedBox(height: 16),
      _label("Maintenance Amount"),
      _inputField(
        hint: "Enter maintenance amount",
        value: maintenanceAmount,
        keyboard: TextInputType.number,
        onChanged: (v) =>
            setState(() => maintenanceAmount = v),
      ),
    ],

    const SizedBox(height: 16),

    // ── Available From | Rent Negotiable ─────────────────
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
                      primary: kPrimary,
                    ),
                  ),
                  child: child!,
                ),
              );

              if (picked != null) {
                setState(() {
                  availableFrom =
                      "${picked.year}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}";
                });
              }
            },
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 13,
              ),
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border.all(color: kBorder),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                mainAxisAlignment:
                    MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    availableFrom.isEmpty
                        ? "Select date"
                        : availableFrom.split("T").first,
                    style: TextStyle(
                      fontSize: 14,
                      color: availableFrom.isEmpty
                          ? kHint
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

      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _label(""),
          const SizedBox(height: 6),
          Row(
            children: [
              Checkbox(
                value: rentNegotiable,
                activeColor: kPrimary,
                onChanged: (v) => setState(
                  () => rentNegotiable = v ?? false,
                ),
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

    // ── Preferred Tenants ────────────────────────────────
    const Text(
      "Preferred Tenants",
      style: TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w600,
        color: kPrimary,
      ),
    ),

    const SizedBox(height: 14),

    Wrap(
      spacing: 10,
      runSpacing: 10,
      children: tenants.map((t) {
        final selected =
            preferredTenant.contains(t);

        return GestureDetector(
          onTap: () => toggleTenant(t),
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 10,
            ),
            decoration: BoxDecoration(
              color:
                  selected ? kPrimary : Colors.white,
              border: Border.all(
                color:
                    selected ? kPrimary : kBorder,
              ),
              borderRadius:
                  BorderRadius.circular(20),
            ),
            child: Text(
              t,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: selected
                    ? Colors.white
                    : Colors.black87,
              ),
            ),
          ),
        );
      }).toList(),
    ),

    _divider(),

    // ── Furnishing | Parking ─────────────────────────────
    _row(
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _label("Furnishing"),
          _dropdown(
            value: furnishing,
            items: const [
              "Fully furnished",
              "Semi-furnished",
              "Unfurnished",
            ],
            hint: "Select",
            onChanged: (v) =>
                setState(() => furnishing = v),
          ),
        ],
      ),
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _label("Parking"),
          _dropdown(
            value: parking,
            items: const [
              "Bike",
              "Car",
              "Both",
              "None",
            ],
            hint: "Select",
            onChanged: (v) =>
                setState(() => parking = v),
          ),
        ],
      ),
    ),

    _divider(),

    // ── Description ─────────────────────────────────────
    _label("Description"),
    _inputField(
      hint: "Write something about your property...",
      value: description,
      maxLines: 4,
      onChanged: (v) =>
          setState(() => description = v),
    ),

    const SizedBox(height: 28),

    // ── Save & Continue Button ──────────────────────────
    SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        onPressed: saving ? null : handleSubmit,
        style: ElevatedButton.styleFrom(
          backgroundColor: kPrimary,
          foregroundColor: Colors.white,
          disabledBackgroundColor:
              kPrimary.withOpacity(0.6),
          padding: const EdgeInsets.symmetric(
            vertical: 16,
          ),
          shape: RoundedRectangleBorder(
            borderRadius:
                BorderRadius.circular(8),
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
)
              ),
            ),
          ),
        ),
      ),
    );
  }
}
