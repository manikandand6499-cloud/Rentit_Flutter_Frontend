import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:rentit/pg_page/pg_post/PGLocationDetails.dart';
import 'package:shared_preferences/shared_preferences.dart';

class PGPropertyDetailsScreen extends StatefulWidget {
  final String selectedCity;
  const PGPropertyDetailsScreen({super.key, required this.selectedCity});

  @override
  State<PGPropertyDetailsScreen> createState() =>
      _PGPropertyDetailsScreenState();
}

class _PGPropertyDetailsScreenState extends State<PGPropertyDetailsScreen> {
  final String API_BASE = "https://rentit-vp5s.onrender.com";

  final nameController = TextEditingController();
  final noticeController = TextEditingController();
  final landmarkController = TextEditingController();
  String? preferredTenant;
  String? preferredGuest;
  DateTime? availableFrom;
  TimeOfDay? gateClosingTime;
  bool loading = false;

  // ── Steps ─────────────────────────────────────────────────────────────────
  final List<String> steps = [
    "Room Details",
    "Property details",
    "Locality details",
  ];
  final int currentStep = 1; // Property details = step 2

  // ── Progress Card ─────────────────────────────────────────────────────────
  Widget _progressCard() {
    const totalSteps = 7;
    const current = 2;
    const pct = (current - 1) / (totalSteps - 1); // ~14% but image shows 28%
    const displayPct = 28;

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                "PROGRESS",
                style: TextStyle(
                  fontSize: 10,
                  color: Color(0xff3D4947),
                  letterSpacing: 1,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              Row(
                children: const [
                  Text(
                    "28%",
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: Color(0xff0f766e),
                    ),
                  ),
                  SizedBox(width: 6),
                  Text(
                    "Completed",
                    style: TextStyle(fontSize: 13, color: Colors.black54),
                  ),
                ],
              ),
            ],
          ),
          SizedBox(
            width: 46,
            height: 46,
            child: Stack(
              alignment: Alignment.center,
              children: [
                CircularProgressIndicator(
                  value: 0.28,
                  strokeWidth: 4.5,
                  backgroundColor: const Color(0xffe5e7eb),
                  color: const Color(0xff0f766e),
                ),
                const Text(
                  "2/7",
                  style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── Step Pills ────────────────────────────────────────────────────────────
  Widget _stepPills() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Row(
        children: steps.asMap().entries.map((entry) {
          final i = entry.key;
          final label = entry.value;
          final isCurrent = i == currentStep;
          final isCompleted = i < currentStep;

          Color bg;
          Color fg;
          BorderSide border;

          if (isCurrent) {
            bg = const Color(0xff0f766e);
            fg = Colors.white;
            border = BorderSide.none;
          } else if (isCompleted) {
            bg = const Color(0xffe6f4f1);
            fg = const Color(0xff0f766e);
            border = const BorderSide(color: Color(0xff0f766e), width: 1);
          } else {
            bg = Colors.grey.shade100;
            fg = Colors.grey.shade600;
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
                  Icon(
                    Icons.check_circle,
                    size: 14,
                    color: const Color(0xff0f766e),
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

  // ── Section Label ─────────────────────────────────────────────────────────
  Widget _sectionLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        text,
        style: const TextStyle(
          fontWeight: FontWeight.w600,
          fontSize: 14,
          color: Color(0xff0f766e),
        ),
      ),
    );
  }

  // ── Styled TextField ──────────────────────────────────────────────────────
  Widget _styledField({
    required TextEditingController controller,
    required String hint,
    TextInputType keyboardType = TextInputType.text,
    List<TextInputFormatter>? formatters,
    Widget? suffix,
  }) {
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      inputFormatters: formatters,
      style: const TextStyle(fontSize: 14),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(color: Colors.grey.shade400, fontSize: 14),
        suffixIcon: suffix,
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: Colors.grey.shade300),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: Colors.grey.shade300),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: Color(0xff0f766e), width: 1.5),
        ),
      ),
    );
  }

  // ── Preferred Tenant Checkbox Chips ───────────────────────────────────────
  Widget _tenantChip(String label) {
    final isSelected = preferredTenant == label;
    return GestureDetector(
      onTap: () => setState(() => preferredTenant = label),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            width: 20,
            height: 20,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(4),
              border: Border.all(
                color: isSelected
                    ? const Color(0xff0f766e)
                    : Colors.grey.shade400,
                width: 1.5,
              ),
              color: isSelected ? const Color(0xff0f766e) : Colors.white,
            ),
            child: isSelected
                ? const Icon(Icons.check, size: 13, color: Colors.white)
                : null,
          ),
          const SizedBox(width: 7),
          Text(
            label,
            style: TextStyle(
              fontSize: 14,
              color: isSelected ? const Color(0xff0f766e) : Colors.black87,
              fontWeight: isSelected ? FontWeight.w500 : FontWeight.normal,
            ),
          ),
        ],
      ),
    );
  }

  // ── Preferred Guests Dropdown ─────────────────────────────────────────────
  Widget _guestsDropdown() {
    final items = ["Immediately", "Later"];
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: DropdownButtonFormField<String>(
        value: preferredGuest,
        decoration: InputDecoration(
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 4,
          ),
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
        ),
        hint: Text(
          "Immediately",
          style: TextStyle(color: Colors.grey.shade500, fontSize: 14),
        ),
        icon: const Icon(
          Icons.keyboard_arrow_up_rounded,
          color: Colors.black54,
        ),
        isExpanded: true,
        items: items
            .map(
              (e) => DropdownMenuItem(
                value: e,
                child: Text(
                  e,
                  style: TextStyle(
                    fontSize: 14,
                    color: preferredGuest == e
                        ? const Color(0xff0f766e)
                        : Colors.black87,
                    fontWeight: preferredGuest == e
                        ? FontWeight.w500
                        : FontWeight.normal,
                  ),
                ),
              ),
            )
            .toList(),
        selectedItemBuilder: (context) => items
            .map(
              (e) => Text(
                e,
                style: const TextStyle(
                  fontSize: 14,
                  color: Color(0xff0f766e),
                  fontWeight: FontWeight.w500,
                ),
              ),
            )
            .toList(),
        onChanged: (v) => setState(() => preferredGuest = v),
      ),
    );
  }

  // ── Date Picker Field ─────────────────────────────────────────────────────
  Widget _datePicker() {
    final display = availableFrom != null
        ? "${availableFrom!.day.toString().padLeft(2, '0')}/"
              "${availableFrom!.month.toString().padLeft(2, '0')}/"
              "${availableFrom!.year}"
        : "DD/MM/YYYY";

    return GestureDetector(
      onTap: () async {
        final date = await showDatePicker(
          context: context,
          firstDate: DateTime.now(),
          lastDate: DateTime(2100),
          initialDate: DateTime.now(),
          builder: (context, child) => Theme(
            data: Theme.of(context).copyWith(
              colorScheme: const ColorScheme.light(primary: Color(0xff0f766e)),
            ),
            child: child!,
          ),
        );
        if (date != null) setState(() => availableFrom = date);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Colors.grey.shade300),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              display,
              style: TextStyle(
                fontSize: 14,
                color: availableFrom != null
                    ? Colors.black87
                    : Colors.grey.shade400,
              ),
            ),
            Icon(
              Icons.calendar_today_outlined,
              size: 18,
              color: Colors.grey.shade500,
            ),
          ],
        ),
      ),
    );
  }

  // ── Notice Period Field ───────────────────────────────────────────────────
  Widget _noticePeriodField() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: noticeController,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              style: const TextStyle(fontSize: 14),
              decoration: InputDecoration(
                hintText: "15 days",
                hintStyle: TextStyle(color: Colors.grey.shade400, fontSize: 14),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 14,
                ),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
              ),
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            child: Text(
              "Days",
              style: TextStyle(
                fontSize: 13,
                color: Colors.grey.shade500,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Gate Closing Time Field ───────────────────────────────────────────────
  Widget _gateTimePicker() {
    final display = gateClosingTime != null
        ? gateClosingTime!.format(context)
        : "HH / MM / SS";

    return GestureDetector(
      onTap: () async {
        final time = await showTimePicker(
          context: context,
          initialTime: TimeOfDay.now(),
          builder: (context, child) => Theme(
            data: Theme.of(context).copyWith(
              colorScheme: const ColorScheme.light(primary: Color(0xff0f766e)),
            ),
            child: child!,
          ),
        );
        if (time != null) setState(() => gateClosingTime = time);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        decoration: BoxDecoration(
          color: gateClosingTime != null
              ? const Color(0xff0f766e)
              : Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: gateClosingTime != null
                ? const Color(0xff0f766e)
                : Colors.grey.shade300,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              display,
              style: TextStyle(
                fontSize: 14,
                color: gateClosingTime != null
                    ? Colors.white
                    : Colors.grey.shade400,
              ),
            ),
            Icon(
              Icons.access_time_rounded,
              size: 18,
              color: gateClosingTime != null
                  ? Colors.white
                  : Colors.grey.shade500,
            ),
          ],
        ),
      ),
    );
  }

  // ── API Call ──────────────────────────────────────────────────────────────
  Future<void> handleNext() async {
    setState(() => loading = true);

    final prefs = await SharedPreferences.getInstance();
    final propertyId = prefs.getInt("propertyId");
    final token = prefs.getString("token");

    if (propertyId == null) return;

    final payload = {
      "propertyName": nameController.text.trim().isNotEmpty
          ? nameController.text.trim()
          : null,

      "preferredTenant": preferredTenant != null ? [preferredTenant] : null,
      "preferredGuests": preferredGuest != null ? [preferredGuest] : null,

      "landmark": landmarkController.text.trim().isNotEmpty
          ? landmarkController.text.trim()
          : null,

      "roomType": [
        {
          "sharing": "2 Sharing",
          "amenities": ["WiFi", "Fan"],
        },
      ],

      "availableFrom": availableFrom?.toIso8601String(),
      "noticePeriod": int.tryParse(noticeController.text),

      "gateClosingTime": gateClosingTime != null
          ? "${gateClosingTime!.hour.toString().padLeft(2, '0')}:${gateClosingTime!.minute.toString().padLeft(2, '0')}"
          : null,

      "currentStep": 2,
    };

    final res = await http.put(
      Uri.parse("$API_BASE/property/$propertyId/details"),
      headers: {
        "Authorization": "Bearer $token",
        "Content-Type": "application/json",
      },
      body: jsonEncode(payload),
    );

    setState(() => loading = false);

    if (res.statusCode == 200) {
      print("✅ SAVED SUCCESS");

      // 🔥🔥 ADD THIS (MAIN FIX)
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (context) =>
              PGLocationDetailsScreen(selectedCity: widget.selectedCity),
        ),
      );
    } else {
      print("❌ ERROR: ${res.body}");

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text("Failed to save. Try again")));
    }
  }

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
          // Progress card
          SliverToBoxAdapter(child: _progressCard()),

          // Step pills
          SliverToBoxAdapter(child: _stepPills()),

          SliverToBoxAdapter(child: const SizedBox(height: 20)),

          // ── Form fields ─────────────────────────────────────────────────
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                // Property Name
                _sectionLabel("Property Name"),
                _styledField(
                  controller: nameController,
                  hint: "e.g. Zuntra PG",
                ),

                const SizedBox(height: 24),

                // Preferred Tenant
                _sectionLabel("Preferred Tenant"),
                Row(
                  children: [
                    _tenantChip("Boys"),
                    const SizedBox(width: 24),
                    _tenantChip("Girls"),
                    const SizedBox(width: 24),
                    _tenantChip("Anyone"),
                  ],
                ),

                const SizedBox(height: 24),

                // Preferred Guests
                _sectionLabel("Preferred Guests"),
                _guestsDropdown(),

                const SizedBox(height: 24),

                // Available From
                _sectionLabel("Available From"),
                _datePicker(),

                const SizedBox(height: 24),

                // Notice Period
                _sectionLabel("Notice Period"),
                _noticePeriodField(),

                const SizedBox(height: 24),

                // Gate Closing Time
                _sectionLabel("Gate Closing Time"),
                _gateTimePicker(),

                const SizedBox(height: 28),
              ]),
            ),
          ),

          // Next button
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
            sliver: SliverToBoxAdapter(
              child: ElevatedButton(
                onPressed: loading ? null : handleNext,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xff0f766e),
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
