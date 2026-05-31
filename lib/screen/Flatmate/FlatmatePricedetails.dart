// FlatmateRentScreen.dart
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:rentit/screen/Flatmate/FlatmateAmenities.dart';
import 'package:shared_preferences/shared_preferences.dart';

// ─────────────────────────────────────────────────────────────────────────────
// void main() / MyApp kept exactly as original — no logic change
// ─────────────────────────────────────────────────────────────────────────────
void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Rent Form',
      theme: ThemeData(
        primarySwatch: Colors.red,
        fontFamily: 'Roboto',
      ),
      home: const FlatmateRentScreen(),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// WIDGET
// ─────────────────────────────────────────────────────────────────────────────
class FlatmateRentScreen extends StatefulWidget {
  const FlatmateRentScreen({super.key});

  @override
  State<FlatmateRentScreen> createState() => _FlatmateRentScreenState();
}

class _FlatmateRentScreenState extends State<FlatmateRentScreen> {
  // ─── BASE URL ───────────────────────────────────────────────────────────────
  static const String baseUrl = "https://rentit-18-05.onrender.com";

  // ─── CONTROLLERS ────────────────────────────────────────────────────────────
  final TextEditingController rentController              = TextEditingController();
  final TextEditingController depositController           = TextEditingController();
  final TextEditingController maintenanceAmountController = TextEditingController();
  final TextEditingController descriptionController       = TextEditingController();

  // ─── VARIABLES ──────────────────────────────────────────────────────────────
  bool      rentNegotiable  = false;
  String    maintenanceType = "Maintenance Extra";
  String    furnishing      = "Select";
  String    parking         = "Select";
  DateTime? selectedDate;

  @override
  void initState() {
    super.initState();
    loadExistingData();
  }

  // ─── DROPDOWN LISTS ─────────────────────────────────────────────────────────
  final List<String> maintenanceOptions = [
    "Maintenance Extra",
    "Maintenance Included",
  ];

  final List<String> furnishingOptions = [
    "Fully Furnished",
    "Semi Furnished",
    "Unfurnished",
  ];

  final List<String> parkingOptions = [
    "Bike",
    "Car",
    "Both",
    "None",
  ];

  // ─── DATE PICKER ────────────────────────────────────────────────────────────
  Future<void> pickDate() async {
    DateTime now = DateTime.now();
    DateTime? picked = await showDatePicker(
      context: context,
      initialDate: now,
      firstDate: now,
      lastDate: DateTime(2100),
    );
    if (picked != null) {
      setState(() {
        selectedDate = picked;
      });
    }
  }

  // ─── LOAD EXISTING DATA ─────────────────────────────────────────────────────
  Future<void> loadExistingData() async {
    try {
      final prefs      = await SharedPreferences.getInstance();
      final flatmateId = prefs.getInt("flatmateId");
      final token      = prefs.getString("token");

      debugPrint("LOAD flatmateId 👉 $flatmateId");

      if (flatmateId == null) return;
      if (token == null || token.isEmpty) return;

      final response = await http.get(
        Uri.parse("$baseUrl/flatmate/$flatmateId"),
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
          rentController.text =
              data["expectedRent"]?.toString() ?? "";
          depositController.text =
              data["expectedDeposit"]?.toString() ?? "";
          maintenanceAmountController.text =
              data["maintenanceAmount"]?.toString() ?? "";
          descriptionController.text =
              data["description"]?.toString() ?? "";
          maintenanceType =
              data["maintenanceType"]?.toString() ?? "Maintenance Extra";
          furnishing =
              data["furnishing"]?.toString() ?? "Select";
          parking =
              data["parking"]?.toString() ?? "Select";
          if (data["availableFrom"] != null) {
            selectedDate =
                DateTime.tryParse(data["availableFrom"].toString());
          }
        });
      }
    } catch (e) {
      debugPrint("loadExistingData error 👉 $e");
    }
  }

  // ─── SAVE API ───────────────────────────────────────────────────────────────
  // CHANGE 1 — return type is now Future<bool>, validations moved to top
  Future<bool> saveData() async {

    if (rentController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Please enter expected rent")),
      );
      return false;
    }

    if (depositController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Please enter expected deposit")),
      );
      return false;
    }

    if (maintenanceType == "Maintenance Extra" &&
        maintenanceAmountController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Please enter maintenance amount")),
      );
      return false;
    }

    if (selectedDate == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Please select available from date")),
      );
      return false;
    }

    if (furnishing == "Select") {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Please select furnishing")),
      );
      return false;
    }

    if (parking == "Select") {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Please select parking")),
      );
      return false;
    }

    try {
      final prefs      = await SharedPreferences.getInstance();
      final flatmateId = prefs.getInt("flatmateId") ?? 0;
      final token      = prefs.getString("token");

      if (flatmateId == 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Flatmate ID Missing")),
        );
        return false;
      }
      if (token == null || token.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Login token missing")),
        );
        return false;
      }

      final response = await http.patch(
        Uri.parse("$baseUrl/flatmate/$flatmateId"),
        headers: {
          "Authorization": "Bearer $token",
          "Content-Type": "application/json",
        },
        body: jsonEncode({
          "expectedRent":    int.tryParse(rentController.text) ?? 0,
          "expectedDeposit": int.tryParse(depositController.text) ?? 0,
          "maintenanceType": maintenanceType,
          "maintenanceAmount":
              int.tryParse(maintenanceAmountController.text) ?? 0,
          "availableFrom": selectedDate?.toIso8601String(),
          "furnishing":    furnishing,
          "parking":       parking,
          "description":   descriptionController.text.trim(),
        }),
      );

      debugPrint("STATUS CODE 👉 ${response.statusCode}");
      debugPrint("RESPONSE BODY 👉 ${response.body}");

      // CHANGE 2 — return true on success
      if (response.statusCode == 200 || response.statusCode == 201) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text("Saved Successfully")),
        );
        return true;
      } else {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(response.body)));
        return false;
      }
    } catch (e) {
      debugPrint("SAVE ERROR 👉 $e");
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.toString())));
      return false;
    }
  }

  // ═══════════════════════════════════════════════════════════════════════════
  //  DESIGN SYSTEM  — matches reference image exactly
  //
  //  Page bg      : #F2F2F7
  //  Card bg      : #FFFFFF
  //  Card border  : #E5E5EA
  //  Label        : #8E8E93  (11sp, uppercase, ls 0.6)
  //  Value        : #1C1C1E
  //  Hint / icon  : #C7C7CC / #8E8E93
  //  Inner field  : #F9F9FB  bg, #E5E5EA border, radius 10
  //  Save button  : #1C1C1E
  // ═══════════════════════════════════════════════════════════════════════════

  static const Color _pageBg      = Color(0xFFF2F2F7);
  static const Color _cardBg      = Color(0xFFFFFFFF);
  static const Color _cardBorder  = Color(0xFFE5E5EA);
  static const Color _labelColor  = Color(0xFF8E8E93);
  static const Color _valueColor  = Color(0xFF1C1C1E);
  static const Color _hintColor   = Color(0xFFC7C7CC);
  static const Color _iconColor   = Color(0xFF8E8E93);
  static const Color _innerBg     = Color(0xFFF9F9FB);
  static const Color _primaryDark = Color(0xFF1C1C1E);

  // ── Outer section card ──────────────────────────────────────────────────────
  Widget _outerCard({required Widget child}) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: _cardBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _cardBorder, width: 1),
        boxShadow: const [
          BoxShadow(
            color: Color(0x09000000),
            blurRadius: 6,
            offset: Offset(0, 2),
          ),
        ],
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: child,
    );
  }

  // ── UPPERCASE label ─────────────────────────────────────────────────────────
  Widget _cardLabel(String text) {
    return Text(
      text,
      style: const TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.65,
        color: _labelColor,
        height: 1,
      ),
    );
  }

  // ── Inner rounded field box (used inside each card) ─────────────────────────
  Widget _innerBox({required Widget child}) {
    return Container(
      decoration: BoxDecoration(
        color: _innerBg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: _cardBorder, width: 1),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 0),
      child: child,
    );
  }

  // ── Money input inner box  (₹ prefix  +  optional /Month suffix) ────────────
  Widget _moneyInputBox({
    required TextEditingController controller,
    required String hint,
    bool showMonthSuffix = false,
  }) {
    return _innerBox(
      child: Row(
        children: [
          const Text(
            "₹",
            style: TextStyle(
              fontSize: 17,
              color: _iconColor,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: controller,
              keyboardType: TextInputType.number,
              style: const TextStyle(
                color: _valueColor,
                fontSize: 15,
                fontWeight: FontWeight.w400,
              ),
              cursorColor: _primaryDark,
              decoration: InputDecoration(
                isCollapsed: true,
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(vertical: 14),
                hintText: hint,
                hintStyle: const TextStyle(
                  color: _hintColor,
                  fontSize: 15,
                  fontWeight: FontWeight.w400,
                ),
              ),
            ),
          ),
          if (showMonthSuffix) ...[
            const SizedBox(width: 8),
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: _cardBg,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: _cardBorder),
              ),
              child: const Text(
                "/Month",
                style: TextStyle(
                  color: _labelColor,
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ── Dropdown inner box ───────────────────────────────────────────────────────
  Widget _dropdownBox({
    required String? value,
    required String hint,
    required List<String> items,
    required ValueChanged<String?> onChanged,
    IconData? prefixIcon,
  }) {
    return _innerBox(
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          isExpanded: true,
          value: (value == null || value == "Select") ? null : value,
          hint: Row(
            children: [
              if (prefixIcon != null) ...[
                Icon(prefixIcon, size: 17, color: _hintColor),
                const SizedBox(width: 8),
              ],
              Text(
                hint,
                style: const TextStyle(
                  color: _hintColor,
                  fontSize: 15,
                  fontWeight: FontWeight.w400,
                ),
              ),
            ],
          ),
          selectedItemBuilder: (ctx) => items.map((e) {
            return Row(
              children: [
                if (prefixIcon != null) ...[
                  Icon(prefixIcon, size: 17, color: _iconColor),
                  const SizedBox(width: 8),
                ],
                Text(
                  e,
                  style: const TextStyle(
                    color: _valueColor,
                    fontSize: 15,
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ],
            );
          }).toList(),
          icon: const Icon(
            Icons.keyboard_arrow_down_rounded,
            color: _iconColor,
            size: 20,
          ),
          dropdownColor: _cardBg,
          borderRadius: BorderRadius.circular(13),
          style: const TextStyle(
            color: _valueColor,
            fontSize: 15,
            fontWeight: FontWeight.w400,
          ),
          items: items
              .map((e) => DropdownMenuItem(value: e, child: Text(e)))
              .toList(),
          onChanged: onChanged,
        ),
      ),
    );
  }

  // ── Date inner box ───────────────────────────────────────────────────────────
  Widget _dateBox() {
    return GestureDetector(
      onTap: pickDate,
      child: _innerBox(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  selectedDate == null
                      ? "dd/mm/yyyy"
                      : DateFormat('dd/MM/yyyy').format(selectedDate!),
                  style: TextStyle(
                    color: selectedDate == null ? _hintColor : _valueColor,
                    fontSize: 15,
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ),
              const Icon(
                Icons.calendar_month_outlined,
                size: 19,
                color: _iconColor,
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── Description multiline inner box ─────────────────────────────────────────
  Widget _descriptionBox() {
    return _innerBox(
      child: TextField(
        controller: descriptionController,
        maxLines: 5,
        style: const TextStyle(
          color: _valueColor,
          fontSize: 15,
          fontWeight: FontWeight.w400,
          height: 1.5,
        ),
        cursorColor: _primaryDark,
        decoration: const InputDecoration(
          isCollapsed: true,
          border: InputBorder.none,
          contentPadding: EdgeInsets.symmetric(vertical: 14),
          hintText:
              "Write a few lines about your property which makes it special. "
              "Please do not mention your contact details in any format.",
          hintStyle: TextStyle(
            color: _hintColor,
            fontSize: 14,
            fontWeight: FontWeight.w400,
            height: 1.55,
          ),
        ),
      ),
    );
  }

  // ── AppBar ───────────────────────────────────────────────────────────────────
  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      backgroundColor: _pageBg,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: true,
      leading: Padding(
        padding: const EdgeInsets.all(8.0),
        child: GestureDetector(
          onTap: () => Navigator.of(context).maybePop(),
          child: Container(
            decoration: BoxDecoration(
              color: _cardBg,
              shape: BoxShape.circle,
              boxShadow: const [
                BoxShadow(
                  color: Color(0x12000000),
                  blurRadius: 6,
                  offset: Offset(0, 2),
                ),
              ],
            ),
            child: const Icon(
              Icons.chevron_left_rounded,
              color: _primaryDark,
              size: 24,
            ),
          ),
        ),
      ),
      title: const Text(
        "Rent/Price details",
        style: TextStyle(
          color: _primaryDark,
          fontSize: 17,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.4,
        ),
      ),
      actions: [
        Padding(
          padding: const EdgeInsets.only(right: 16),
          child: Center(
            child: Text(
              "4/7",
              style: TextStyle(
                color: _primaryDark.withOpacity(0.45),
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ── 7-step progress bar ──────────────────────────────────────────────────────
  Widget _buildProgressBar() {
    const int total     = 7;
    const int completed = 4;
    return Row(
      children: List.generate(total, (i) {
        return Expanded(
          child: Container(
            height: 3,
            margin: EdgeInsets.only(right: i < total - 1 ? 2 : 0),
            decoration: BoxDecoration(
              color: i < completed ? _primaryDark : const Color(0xFFE5E5EA),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        );
      }),
    );
  }

  // ── Sticky save button ───────────────────────────────────────────────────────
  Widget _buildSaveButton() {
    return Container(
      color: _cardBg,
      padding: EdgeInsets.fromLTRB(
        16,
        12,
        16,
        MediaQuery.of(context).padding.bottom + 12,
      ),
      child: SizedBox(
        width: double.infinity,
        height: 54,
        child: ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: _primaryDark,
            foregroundColor: Colors.white,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
          ),
          // CHANGE 3 — navigate only when saveData() returns true
          onPressed: () async {
            final success = await saveData();

            if (!mounted) return;

            if (success) {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const FlatmateAmenitiesScreen(),
                ),
              );
            }
          },
          child: const Text(
            "Save & Continue",
            style: TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.1,
            ),
          ),
        ),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  //  BUILD
  // ═══════════════════════════════════════════════════════════════════════════
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _pageBg,
      appBar: _buildAppBar(),
      body: Column(
        children: [

          // ── Progress strip ─────────────────────────────────────────────
          _buildProgressBar(),

          // ── Scrollable form ────────────────────────────────────────────
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [

                  // ── EXPECTED RENT ──────────────────────────────────────
                  _outerCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _cardLabel("EXPECTED RENT*"),
                        const SizedBox(height: 10),
                        _moneyInputBox(
                          controller: rentController,
                          hint: "Enter Amount",
                          showMonthSuffix: true,
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 12),

                  // ── EXPECTED DEPOSIT ───────────────────────────────────
                  _outerCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _cardLabel("EXPECTED DEPOSIT*"),
                        const SizedBox(height: 10),
                        _moneyInputBox(
                          controller: depositController,
                          hint: "Enter Amount",
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 12),

                  // ── MONTHLY MAINTENANCE ────────────────────────────────
                  _outerCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _cardLabel("MONTHLY MAINTENANCE"),
                        const SizedBox(height: 10),
                        _dropdownBox(
                          value: maintenanceType,
                          hint: "Select",
                          items: maintenanceOptions,
                          onChanged: (v) {
                            setState(() {
                              maintenanceType = v!;
                              if (maintenanceType == "Maintenance Included") {
                                maintenanceAmountController.clear();
                              }
                            });
                          },
                        ),

                        // ── Maintenance Amount (conditional) ────────────
                        if (maintenanceType == "Maintenance Extra") ...[
                          const SizedBox(height: 12),
                          _cardLabel("MAINTENANCE AMOUNT*"),
                          const SizedBox(height: 10),
                          _moneyInputBox(
                            controller: maintenanceAmountController,
                            hint: "Enter Amount",
                            showMonthSuffix: true,
                          ),
                        ],
                      ],
                    ),
                  ),

                  const SizedBox(height: 12),

                  // ── AVAILABLE FROM ─────────────────────────────────────
                  _outerCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _cardLabel("AVAILABLE FROM*"),
                        const SizedBox(height: 10),
                        _dateBox(),
                      ],
                    ),
                  ),

                  const SizedBox(height: 12),

                  // ── FURNISHING ─────────────────────────────────────────
                  _outerCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _cardLabel("FURNISHING*"),
                        const SizedBox(height: 10),
                        _dropdownBox(
                          value: furnishing,
                          hint: "Select furnishing type",
                          items: furnishingOptions,
                          prefixIcon: Icons.chair_alt_outlined,
                          onChanged: (v) => setState(() => furnishing = v!),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 12),

                  // ── PARKING ────────────────────────────────────────────
                  _outerCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _cardLabel("PARKING*"),
                        const SizedBox(height: 10),
                        _dropdownBox(
                          value: parking,
                          hint: "Select parking type",
                          items: parkingOptions,
                          prefixIcon: Icons.directions_car_outlined,
                          onChanged: (v) => setState(() => parking = v!),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 12),

                  // ── PROPERTY DESCRIPTION ───────────────────────────────
                  _outerCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _cardLabel("PROPERTY DESCRIPTION"),
                        const SizedBox(height: 10),
                        _descriptionBox(),
                      ],
                    ),
                  ),

                  const SizedBox(height: 32),
                ],
              ),
            ),
          ),

          // ── Sticky Save button ─────────────────────────────────────────
          _buildSaveButton(),
        ],
      ),
    );
  }
}