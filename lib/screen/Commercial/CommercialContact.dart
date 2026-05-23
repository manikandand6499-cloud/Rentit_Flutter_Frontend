// CommercialContact.dart

import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:rentit/screen/Commercial/CommercialSchedule.dart';

class CommercialContactDetailsScreen extends StatefulWidget {
  const CommercialContactDetailsScreen({super.key});

  @override
  State<CommercialContactDetailsScreen> createState() => _CommercialContactDetailsScreenState();
}

class _CommercialContactDetailsScreenState extends State<CommercialContactDetailsScreen> {
  final String baseUrl = "http://10.128.3.103:5000";

  final nameController = TextEditingController();
  final mobileController = TextEditingController();

  bool whatsappUpdates = true;
  bool isLoading = false;
  String? whoShowsProperty;
  @override
  void initState() {
    super.initState();
    loadExistingData();
  }

  // ── Steps ─────────────────────────────────────────────────────────────────
  final int currentStep = 6; // Contact = step 6
  final List<String> visibleSteps = [
    "Amenities",
    "Photos",
    "Contact",
    "Verify",
  ];
Future<void> loadExistingData() async {
  final prefs = await SharedPreferences.getInstance();

  // ✅ Commercial ID
  final propertyId =
      prefs.getInt("commercialId");

  final token = prefs.getString("token");

  if (propertyId == null || token == null) {
    return;
  }

  try {
    final res = await http.get(
      Uri.parse(
        "$baseUrl/commercial/$propertyId",
      ),

      headers: {
        "Authorization":
            "Bearer $token",
      },
    );

    print(
      "📦 CONTACT RESPONSE: ${res.body}",
    );

    if (res.statusCode == 200) {
      final data = jsonDecode(res.body);

      if (!mounted) return;

      setState(() {
        // ✅ NAME
        nameController.text =
            data["contactName"] ?? "";

        // ✅ MOBILE
        mobileController.text =
            data["mobileNo"] ?? "";

        // ✅ WHATSAPP
        whatsappUpdates =
            data["whatsapp"] ?? true;
      });
    }
  } catch (e) {
    debugPrint(
      "❌ contact load error: $e",
    );
  }
}
  final List<Map<String, dynamic>> steps1 = [
    {"label": "Basic", "index": 0},
    {"label": "Property details", "index": 1},
    {"label": "Amenities", "index": 2},
    {"label": "Price details", "index": 3},
    {"label": "Photos", "index": 4},
    {"label": "Contact", "index": 5},
    {"label": "Verify", "index": 6},
  ];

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

  // ── Step Pills ────────────────────────────────────────────────────────────
  Widget _stepPills() {
    // 0=Amenities(done), 1=Photos(done), 2=Contact(active), 3=Verify(upcoming)
    const activeIndex = 2;

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
      child: Row(
        children: visibleSteps.asMap().entries.map((entry) {
          final i = entry.key;
          final label = entry.value;
          final isCurrent = i == activeIndex;
          final isCompleted = i < activeIndex;

          Color bg;
          Color fg;
          BorderSide border;

          if (isCurrent) {
            bg = const Color(0xff2f4253);
            fg = Colors.white;
            border = BorderSide.none;
          } else if (isCompleted) {
            bg = const Color(0xffe6f4f1);
            fg = const Color(0xff2f4253);
            border = const BorderSide(color: Color(0xff2f4253), width: 1);
          } else {
            bg = Colors.grey.shade100;
            fg = Colors.grey.shade500;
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
                  const Icon(
                    Icons.check_circle,
                    size: 13,
                    color: Color(0xff2f4253),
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
  Widget _sectionLabel(String text) => Padding(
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

  // ── Styled Input ──────────────────────────────────────────────────────────
  InputDecoration _inputDec(String hint) => InputDecoration(
    hintText: hint,
    hintStyle: TextStyle(color: Colors.grey.shade400, fontSize: 14),
    filled: true,
    fillColor: Colors.white,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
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
  );

  // ── Who shows property dropdown ───────────────────────────────────────────
  Widget _whoShowsDropdown() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: DropdownButtonFormField<String>(
        value: whoShowsProperty,
        decoration: const InputDecoration(
          contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
        ),
        hint: Text(
          "Select",
          style: TextStyle(color: Colors.grey.shade400, fontSize: 14),
        ),
        icon: const Icon(
          Icons.keyboard_arrow_down_rounded,
          color: Colors.black54,
        ),
        isExpanded: true,
        items: ["Owner", "Agent", "Manager"]
            .map(
              (e) => DropdownMenuItem(
                value: e,
                child: Text(e, style: const TextStyle(fontSize: 14)),
              ),
            )
            .toList(),
        onChanged: (v) => setState(() => whoShowsProperty = v),
      ),
    );
  }

  // ── Save ──────────────────────────────────────────────────────────────────
  Future<void> saveContact() async {
    if (nameController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Please enter contact name")),
      );
      return;
    }
    if (mobileController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Please enter mobile number")),
      );
      return;
    }

    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString("token");
    final propertyId =
    prefs.getInt("commercialId");

    if (propertyId == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text("Property ID missing")));
      return;
    }

    try {
      setState(() => isLoading = true);

final payload = {
  "contactName":
      nameController.text.trim(),

  "mobileNo":
      mobileController.text.trim(),

  "whatsapp": whatsappUpdates,
};

      final res = await http.put(
        Uri.parse(
  "$baseUrl/commercial/$propertyId/contact",
),
        headers: {
          "Authorization": "Bearer $token",
          "Content-Type": "application/json",
        },
        body: jsonEncode(payload),
      );

      if (res.statusCode == 200) {
        Navigator.push(
  context,
  MaterialPageRoute(
    builder: (_) => const CommercialSchedule(),
  ),
);
      } else {
        throw Exception("Save failed");
      }
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text("Error: $e")));
    } finally {
      setState(() => isLoading = false);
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
          // Progress
          SliverToBoxAdapter(child: _progressBar()),

          // Step pills
          // SliverToBoxAdapter(child: _stepPills()),
          // SliverToBoxAdapter(child: const SizedBox(height: 20)),

          // ── Form ────────────────────────────────────────────────────
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: SliverList(
              delegate: SliverChildListDelegate([
                // Contact Name
                _sectionLabel("Contact Name"),
                TextField(
                  controller: nameController,
                  style: const TextStyle(fontSize: 14),
                  decoration: _inputDec("Enter Name"),
                ),

                const SizedBox(height: 24),

                // Mobile No
                _sectionLabel("Mobile No"),
                TextField(
                  controller: mobileController,
                  keyboardType: TextInputType.phone,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(10),
                  ],
                  style: const TextStyle(fontSize: 14),
                  decoration: _inputDec("Enter Mobile number"),
                ),

                const SizedBox(height: 20),

                // WhatsApp toggle row
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: Colors.grey.shade200),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      // WhatsApp icon
                      Image.network(
                        "https://upload.wikimedia.org/wikipedia/commons/thumb/6/6b/WhatsApp.svg/120px-WhatsApp.svg.png",
                        width: 20,
                        height: 20,
                        errorBuilder: (_, __, ___) => const Icon(
                          Icons.chat,
                          color: Color(0xff25D366),
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 8),
                      const Text(
                        "Get Updates on WhatsApp",
                        style: TextStyle(
                          fontSize: 13,
                          color: Colors.black87,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const Spacer(),
                      Transform.scale(
                        scale: 0.85,
                        child: Switch(
                          value: whatsappUpdates,
                          onChanged: (val) =>
                              setState(() => whatsappUpdates = val),
                          activeColor: const Color(0xff2f4253),
                          activeTrackColor: const Color(
                            0xff2f4253,
                          ).withOpacity(0.3),
                          inactiveThumbColor: Colors.grey.shade400,
                          inactiveTrackColor: Colors.grey.shade300,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 28),
              ]),
            ),
          ),

          // ── Save And Continue Button ─────────────────────────────────
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
            sliver: SliverToBoxAdapter(
              child: ElevatedButton(
                onPressed: isLoading ? null : saveContact,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xff2f4253),
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                  elevation: 0,
                ),
                child: isLoading
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2,
                        ),
                      )
                    : const Text(
                        "Save And Continue",
                        style: TextStyle(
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
