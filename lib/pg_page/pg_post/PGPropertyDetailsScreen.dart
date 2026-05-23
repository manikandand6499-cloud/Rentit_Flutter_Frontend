// PGPropertyDetailsScreen.dart
import 'dart:convert';
import 'package:dropdown_button2/dropdown_button2.dart';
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
  // ✅ CHANGE THIS
final String API_BASE = "http://10.128.3.103:5000";

// ❌ REMOVE THIS OLD IP
// final String API_BASE = "http://10.119.213.103:5000";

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

  final List<Map<String, dynamic>> steps1 = [
    {"label": "Basic", "index": 0},
    {"label": "Property details", "index": 1},
    {"label": "Amenities", "index": 2},
    {"label": "Price details", "index": 3},
    {"label": "Photos", "index": 4},
    {"label": "Contact", "index": 5},
    {"label": "Verify", "index": 6},
  ];
  final int currentStep = 2; // Property details = step 2

  // ── Progress Card ─────────────────────────────────────────────────────────
  Widget _progressBar() {
    final totalSteps = steps1.length;
    final current = currentStep + 1;
    final pct = currentStep == 0 ? 0.0 : currentStep / (totalSteps - 1);

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Color(0xffffffff),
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
                            color: Color(0xff2f4253),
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
                        color: const Color(0xff2f4253),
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

  // ── Section Label ─────────────────────────────────────────────────────────
  Widget _sectionLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        text,
        style: const TextStyle(
          fontWeight: FontWeight.w600,
          fontSize: 14,
          color: Color(0xff2f4253),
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
          borderSide: const BorderSide(color: Color(0xff2f4253), width: 1.5),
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
                    ? const Color(0xff2f4253)
                    : Colors.grey.shade400,
                width: 1.5,
              ),
              color: isSelected ? const Color(0xff2f4253) : Colors.white,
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
              color: isSelected ? const Color(0xff2f4253) : Colors.black87,
              fontWeight: isSelected ? FontWeight.w500 : FontWeight.normal,
            ),
          ),
        ],
      ),
    );
  }

  // ── Preferred Guests Dropdown ─────────────────────────────────────────────
  Widget _guestsDropdown() {
    final items = ["Students", "Working Professionals", "Anyone"];

    return DropdownButtonFormField2<String>(
      value: preferredGuest == null || preferredGuest!.isEmpty
          ? null
          : preferredGuest,

      isExpanded: true,

      decoration: InputDecoration(
        labelText: "Preferred Guests",
        labelStyle: const TextStyle(fontSize: 13, color: Color(0xff6B7280)),
        filled: true,
        fillColor: const Color(0xffF9FAFB),

        prefixIcon: const Icon(
          Icons.people_outline,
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
        maxHeight: 220,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          color: Colors.white,
        ),
        elevation: 8,
      ),

      menuItemStyleData: const MenuItemStyleData(padding: EdgeInsets.zero),

      selectedItemBuilder: (context) {
        return items.map((item) {
          return Align(
            alignment: Alignment.centerLeft,
            child: Text(
              item,
              style: const TextStyle(
                fontSize: 15,
                color: Color(0xff111827),
                fontWeight: FontWeight.normal,
              ),
            ),
          );
        }).toList();
      },

      items: items.map((item) {
        final isSelected = item == preferredGuest;

        return DropdownMenuItem<String>(
          value: item,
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
                  Icons.person_outline,
                  size: 18,
                  color: isSelected
                      ? const Color(0xff6366F1)
                      : const Color(0xff9CA3AF),
                ),
                const SizedBox(width: 10),

                Expanded(
                  child: Text(
                    item,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: isSelected
                          ? FontWeight.w600
                          : FontWeight.w400,
                      color: isSelected
                          ? const Color(0xff111827)
                          : const Color(0xff2f4253),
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
        setState(() => preferredGuest = value);
      },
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
              colorScheme: const ColorScheme.light(primary: Color(0xff2f4253)),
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
    final hasValue = gateClosingTime != null;

    final display = hasValue
        ? gateClosingTime!.format(context) // e.g. 10:30 PM
        : "Select closing time";

    return GestureDetector(
      onTap: () async {
        final time = await showTimePicker(
          context: context,
          initialTime: gateClosingTime ?? TimeOfDay(hour: 22, minute: 0),
          builder: (context, child) => Theme(
            data: Theme.of(context).copyWith(
              colorScheme: const ColorScheme.light(
                primary: Color(0xff2f4253), // your app color
              ),
            ),
            child: child!,
          ),
        );

        if (time != null) {
          setState(() => gateClosingTime = time);
        }
      },

      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),

        decoration: BoxDecoration(
          color: const Color(0xffF9FAFB), // same as dropdown
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: hasValue
                ? const Color(0xff2f4253) // highlight when selected
                : const Color(0xffE5E7EB),
          ),
        ),

        child: Row(
          children: [
            const Icon(
              Icons.access_time_rounded,
              size: 20,
              color: Color(0xff6B7280),
            ),
            const SizedBox(width: 10),

            Expanded(
              child: Text(
                display,
                style: TextStyle(
                  fontSize: 14,
                  color: hasValue
                      ? const Color(0xff111827)
                      : const Color(0xff9CA3AF),
                  fontWeight: hasValue ? FontWeight.w500 : FontWeight.normal,
                ),
              ),
            ),

            const Icon(Icons.expand_more_rounded, color: Color(0xff6B7280)),
          ],
        ),
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    loadExistingData();
  }

  Future<void> loadExistingData() async {
    final prefs = await SharedPreferences.getInstance();
    final propertyId = prefs.getInt("propertyId");
    final token = prefs.getString("token");

    if (propertyId == null || token == null) return;

    try {
      final res = await http.get(
        Uri.parse("$API_BASE/property/$propertyId"),
        headers: {"Authorization": "Bearer $token"},
      );

      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);

        setState(() {
          // ✅ TEXT FIELDS
          nameController.text = data["propertyName"] ?? "";
          landmarkController.text = data["landmark"] ?? "";
          noticeController.text = data["noticePeriod"]?.toString() ?? "";

          // ✅ DROPDOWNS
          if (data["preferredTenant"] != null &&
              data["preferredTenant"].isNotEmpty) {
            preferredTenant = data["preferredTenant"][0];
          }

          if (data["preferredGuests"] != null &&
              data["preferredGuests"].isNotEmpty) {
            preferredGuest = data["preferredGuests"][0];
          }

          // ✅ DATE
          if (data["availableFrom"] != null) {
            availableFrom = DateTime.parse(data["availableFrom"]);
          }

          // ✅ TIME
          if (data["gateClosingTime"] != null) {
            try {
              final raw = data["gateClosingTime"];

              if (raw.contains("T")) {
                // ✅ ISO format (2024-...T22:30:00)
                final dt = DateTime.parse(raw);
                gateClosingTime = TimeOfDay(hour: dt.hour, minute: dt.minute);
              } else {
                // ✅ Normal format (22:30)
                final parts = raw.split(":");
                gateClosingTime = TimeOfDay(
                  hour: int.parse(parts[0]),
                  minute: int.parse(parts[1]),
                );
              }
            } catch (e) {
              debugPrint("❌ gate time parse error: $e");
            }
          }
        });
      }
    } catch (e) {
      debugPrint("❌ property load error: $e");
    }
  }

  // ── API Call ──────────────────────────────────────────────────────────────
Future<void> handleNext() async {
  final prefs = await SharedPreferences.getInstance();
  final propertyId = prefs.getInt("propertyId");
  final token = prefs.getString("token");

  // ✅ Validate before setting loading
  if (propertyId == null) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text("Property ID missing")),
    );
    return;
  }

  if (token == null || token.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text("Token missing")),
    );
    return;
  }

  try {
    setState(() => loading = true);

    final payload = {
      "propertyName": nameController.text.trim().isNotEmpty
          ? nameController.text.trim()
          : null,

      "preferredTenant": preferredTenant != null
          ? [preferredTenant]
          : null,

      "preferredGuests": preferredGuest != null
          ? [preferredGuest]
          : null,

      "landmark": landmarkController.text.trim().isNotEmpty
          ? landmarkController.text.trim()
          : null,

      "availableFrom": availableFrom?.toIso8601String(),

      "noticePeriod": int.tryParse(
        noticeController.text.trim(),
      ),

      "gateClosingTime": gateClosingTime != null
          ? "${gateClosingTime!.hour.toString().padLeft(2, '0')}:"
            "${gateClosingTime!.minute.toString().padLeft(2, '0')}"
          : null,
    };

    debugPrint("📤 PUT /property/$propertyId/details");
    debugPrint("📤 Payload: ${jsonEncode(payload)}");

    final res = await http.put(
      Uri.parse("$API_BASE/property/$propertyId/details"),
      headers: {
        "Authorization": "Bearer $token",
        "Content-Type": "application/json",
      },
      body: jsonEncode(payload),
    );

    debugPrint("✅ Status: ${res.statusCode}");
    debugPrint("✅ Body: ${res.body}");

    if (!mounted) return;

    if (res.statusCode == 200) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => PGLocationDetailsScreen(
            selectedCity: widget.selectedCity,
          ),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Save failed: ${res.statusCode}")),
      );
    }
  } catch (e) {
    debugPrint("❌ handleNext error: $e");

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Error: $e")),
      );
    }
  } finally {
    if (mounted) {
      setState(() => loading = false);
    }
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
          SliverToBoxAdapter(child: _progressBar()),

          // Step pills
          // SliverToBoxAdapter(child: _stepPills()),
          // SliverToBoxAdapter(child: const SizedBox(height: 20)),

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
                  backgroundColor: const Color(0xff2f4253),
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
