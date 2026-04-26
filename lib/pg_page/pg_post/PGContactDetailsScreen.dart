import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class PGContactDetailsScreen extends StatefulWidget {
  const PGContactDetailsScreen({super.key});

  @override
  State<PGContactDetailsScreen> createState() => _PGContactDetailsScreenState();
}

class _PGContactDetailsScreenState extends State<PGContactDetailsScreen> {
  final String baseUrl = "https://rentit-vp5s.onrender.com";

  final nameController = TextEditingController();
  final mobileController = TextEditingController();

  bool whatsappUpdates = false;
  bool isLoading = false;
  String? whoShowsProperty;

  // ── Steps ─────────────────────────────────────────────────────────────────
  final int currentStep = 5; // Contact = step 6
  final List<String> visibleSteps = [
    "Amenities",
    "Photos",
    "Contact",
    "Verify",
  ];

  // ── Progress Card ─────────────────────────────────────────────────────────
  Widget _progressCard() {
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
            children: const [
              Text(
                "PROGRESS",
                style: TextStyle(
                  fontSize: 10,
                  color: Color(0xff3D4947),
                  letterSpacing: 1,
                  fontWeight: FontWeight.w600,
                ),
              ),
              SizedBox(height: 4),
              Row(
                children: [
                  Text(
                    "84%",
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
                  value: 0.84,
                  strokeWidth: 4.5,
                  backgroundColor: const Color(0xffe5e7eb),
                  color: const Color(0xff0f766e),
                ),
                const Text(
                  "6/7",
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
            bg = const Color(0xff0f766e);
            fg = Colors.white;
            border = BorderSide.none;
          } else if (isCompleted) {
            bg = const Color(0xffe6f4f1);
            fg = const Color(0xff0f766e);
            border = const BorderSide(color: Color(0xff0f766e), width: 1);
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
                    color: Color(0xff0f766e),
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
        color: Color(0xff0f766e),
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
      borderSide: const BorderSide(color: Color(0xff0f766e), width: 1.5),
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
    final propertyId = prefs.getInt("propertyId");

    if (propertyId == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text("Property ID missing")));
      return;
    }

    try {
      setState(() => isLoading = true);

      final payload = {
        "contactName": nameController.text.trim(),
        "mobileNo": mobileController.text.trim(),
        "whatsapp": mobileController.text.isNotEmpty,
        "whatsappupdates": whatsappUpdates,

        // "currentStep": 7,
        // "isDraft": false,
      };

      final res = await http.put(
        Uri.parse("$baseUrl/property/$propertyId/contact"),
        headers: {
          "Authorization": "Bearer $token",
          "Content-Type": "application/json",
        },
        body: jsonEncode(payload),
      );

      if (res.statusCode == 200) {
        Navigator.pushNamedAndRemoveUntil(
          context,
          "/PgOwnerNavigationScreen",
          (route) => false,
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
          SliverToBoxAdapter(child: _progressCard()),

          // Step pills
          SliverToBoxAdapter(child: _stepPills()),

          SliverToBoxAdapter(child: const SizedBox(height: 20)),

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
                          activeColor: const Color(0xff0f766e),
                          activeTrackColor: const Color(
                            0xff0f766e,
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
                  backgroundColor: const Color(0xff0f766e),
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
