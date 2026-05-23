import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:rentit/screen/Flatmate/FlatmateAmenities.dart';
import 'package:shared_preferences/shared_preferences.dart';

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

class FlatmateRentScreen extends StatefulWidget {
  const FlatmateRentScreen({super.key});

  @override
  State<FlatmateRentScreen> createState() => _FlatmateRentScreenState();
}

class _FlatmateRentScreenState extends State<FlatmateRentScreen> {
  // ─── BASE URL ───────────────────────────────────────────────────────────────
  static const String baseUrl = "http://10.128.3.103:5000";

  // ─── CONTROLLERS ────────────────────────────────────────────────────────────
  final TextEditingController rentController = TextEditingController();
  final TextEditingController depositController = TextEditingController();
  final TextEditingController maintenanceAmountController = TextEditingController();
  final TextEditingController descriptionController = TextEditingController();

  // ─── VARIABLES ──────────────────────────────────────────────────────────────
  bool rentNegotiable = false;
  String maintenanceType = "Maintenance Extra";
  String furnishing = "Select";
  String parking = "Select";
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

Future<void> loadExistingData() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    final flatmateId = prefs.getInt("flatmateId");
    final token = prefs.getString("token");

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
            data["maintenanceType"]?.toString() ??
            "Maintenance Extra";

        furnishing =
            data["furnishing"]?.toString() ?? "Select";

        parking =
            data["parking"]?.toString() ?? "Select";

        if (data["availableFrom"] != null) {
          selectedDate = DateTime.tryParse(
            data["availableFrom"].toString(),
          );
        }
      });
    }
  } catch (e) {
    debugPrint("loadExistingData error 👉 $e");
  }
}

  // ─── SAVE API ───────────────────────────────────────────────────────────────
Future<void> saveData() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    final int flatmateId = prefs.getInt("flatmateId") ?? 0;
    final String? token = prefs.getString("token");

    // Validate flatmate ID
    if (flatmateId == 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Flatmate ID Missing")),
      );
      return;
    }

    // Validate token
    if (token == null || token.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Login token missing")),
      );
      return;
    }

    final response = await http.patch(
      Uri.parse("$baseUrl/flatmate/$flatmateId"),
      headers: {
        "Authorization": "Bearer $token",
        "Content-Type": "application/json",
      },
      body: jsonEncode({
        "expectedRent": int.tryParse(rentController.text) ?? 0,
        "expectedDeposit": int.tryParse(depositController.text) ?? 0,
        "maintenanceType": maintenanceType,
        "maintenanceAmount":
            int.tryParse(maintenanceAmountController.text) ?? 0,
        "availableFrom": selectedDate?.toIso8601String(),
        "furnishing": furnishing,
        "parking": parking,
        "description": descriptionController.text.trim(),
      }),
    );

    debugPrint("STATUS CODE 👉 ${response.statusCode}");
    debugPrint("RESPONSE BODY 👉 ${response.body}");

    if (response.statusCode == 200 || response.statusCode == 201) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Saved Successfully")),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(response.body)),
      );
    }
  } catch (e) {
    debugPrint("SAVE ERROR 👉 $e");
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(e.toString())),
    );
  }
}
  // ─── LABEL ──────────────────────────────────────────────────────────────────
  Widget buildLabel(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        text,
        style: const TextStyle(
          fontWeight: FontWeight.w600,
          fontSize: 15,
        ),
      ),
    );
  }

  // ─── INPUT FIELD ────────────────────────────────────────────────────────────
  Widget buildInputField({
    required TextEditingController controller,
    required String hint,
    bool money = false,
    bool suffixMonth = false,
  }) {
    return Container(
      height: 52,
      decoration: BoxDecoration(
        border: Border.all(color: Colors.grey.shade400),
        borderRadius: BorderRadius.circular(4),
        color: Colors.white,
      ),
      child: Row(
        children: [
          if (money)
            Container(
              width: 45,
              alignment: Alignment.center,
              child: const Text(
                "₹",
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w500),
              ),
            ),
          Expanded(
            child: TextField(
              controller: controller,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                hintText: hint,
                border: InputBorder.none,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 10),
              ),
            ),
          ),
          if (suffixMonth)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Text(
                "/ Month",
                style: TextStyle(
                  color: Colors.grey.shade700,
                  fontSize: 14,
                ),
              ),
            ),
        ],
      ),
    );
  }

  // ─── DROPDOWN ───────────────────────────────────────────────────────────────
  Widget buildDropdown({
    required String value,
    required List<String> items,
    required Function(String?) onChanged,
    IconData? icon,
  }) {
    return Container(
      height: 52,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        border: Border.all(color: Colors.grey.shade400),
        borderRadius: BorderRadius.circular(4),
        color: Colors.white,
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: value,
          icon: const Icon(Icons.keyboard_arrow_down),
          isExpanded: true,
          items: items.map((e) {
            return DropdownMenuItem(
              value: e,
              child: Row(
                children: [
                  if (icon != null)
                    Padding(
                      padding: const EdgeInsets.only(right: 10),
                      child: Icon(
                        icon,
                        size: 18,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  Text(e),
                ],
              ),
            );
          }).toList(),
          onChanged: onChanged,
        ),
      ),
    );
  }

  // ─── DATE FIELD ─────────────────────────────────────────────────────────────
  Widget buildDateField() {
    return InkWell(
      onTap: pickDate,
      child: Container(
        height: 52,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          border: Border.all(color: Colors.grey.shade400),
          borderRadius: BorderRadius.circular(4),
          color: Colors.white,
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                selectedDate == null
                    ? "dd/mm/yyyy"
                    : DateFormat('dd/MM/yyyy').format(selectedDate!),
                style: TextStyle(
                  color: selectedDate == null ? Colors.grey : Colors.black,
                  fontSize: 15,
                ),
              ),
            ),
            const Icon(Icons.calendar_month_outlined),
          ],
        ),
      ),
    );
  }

  // ─── DESCRIPTION BOX ────────────────────────────────────────────────────────
  Widget buildDescriptionBox() {
    return Container(
      height: 120,
      decoration: BoxDecoration(
        border: Border.all(color: Colors.grey.shade400),
        borderRadius: BorderRadius.circular(4),
        color: Colors.white,
      ),
      child: TextField(
        controller: descriptionController,
        maxLines: null,
        expands: true,
        decoration: const InputDecoration(
          border: InputBorder.none,
          contentPadding: EdgeInsets.all(12),
        ),
      ),
    );
  }

  // ─── BUTTON ─────────────────────────────────────────────────────────────────
  Widget buildButton({
    required String text,
    required Color color,
    required VoidCallback onTap,
  }) {
    return SizedBox(
      height: 45,
      width: 150,
      child: ElevatedButton(
        onPressed: onTap,
        style: ElevatedButton.styleFrom(
          backgroundColor: color,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(4),
          ),
        ),
        child: Text(
          text,
          style: const TextStyle(
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
      ),
    );
  }

  // ─── UI ─────────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xfff5f5f5),
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.red,
        title: const Text(
          "Property Details",
          style: TextStyle(color: Colors.white),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ── LEFT COLUMN ───────────────────────────────────────────────
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Expected Rent
                      buildLabel("Expected Rent *"),
                      buildInputField(
                        controller: rentController,
                        hint: "Enter Amount",
                        money: true,
                        suffixMonth: true,
                      ),

                      const SizedBox(height: 12),

                      // Rent Negotiable Checkbox
                      Row(
                        children: [
                          Checkbox(
                            value: rentNegotiable,
                            onChanged: (v) {
                              setState(() {
                                rentNegotiable = v!;
                              });
                            },
                          ),
                          const Text("Rent Negotiable"),
                        ],
                      ),

                      const SizedBox(height: 14),

                      // Monthly Maintenance Dropdown
                      buildLabel("Monthly Maintenance"),
                      buildDropdown(
                        value: maintenanceType,
                        items: maintenanceOptions,
                        onChanged: (v) {
                          setState(() {
                            maintenanceType = v!;
                            // When "Maintenance Included" is selected,
                            // clear the maintenance amount field
                            if (maintenanceType == "Maintenance Included") {
                              maintenanceAmountController.clear();
                            }
                          });
                        },
                      ),

                      const SizedBox(height: 24),

                      // Available From
                      buildLabel("Available From *"),
                      buildDateField(),

                      const SizedBox(height: 24),

                      // Furnishing
                      buildLabel("Furnishing *"),
                      buildDropdown(
                        value: furnishing,
                        items: ["Select", ...furnishingOptions],
                        onChanged: (v) {
                          setState(() {
                            furnishing = v!;
                          });
                        },
                        icon: Icons.chair_alt_outlined,
                      ),
                    ],
                  ),
                ),

                const SizedBox(width: 24),

                // ── RIGHT COLUMN ──────────────────────────────────────────────
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Expected Deposit
                      buildLabel("Expected Deposit *"),
                      buildInputField(
                        controller: depositController,
                        hint: "Enter Amount",
                        money: true,
                      ),

                      // Maintenance Amount — visible only when
                      // "Maintenance Extra" is selected
                      if (maintenanceType == "Maintenance Extra") ...[
                        const SizedBox(height: 24),
                        buildLabel("Maintenance Amount *"),
                        buildInputField(
                          controller: maintenanceAmountController,
                          hint: "Enter Amount",
                          money: true,
                          suffixMonth: true,
                        ),
                      ],

                      const SizedBox(height: 24),

                      // Parking
                      buildLabel("Parking *"),
                      buildDropdown(
                        value: parking,
                        items: ["Select", ...parkingOptions],
                        onChanged: (v) {
                          setState(() {
                            parking = v!;
                          });
                        },
                        icon: Icons.local_parking_outlined,
                      ),
                    ],
                  ),
                ),
              ],
            ),

            const SizedBox(height: 28),

            // Description
            Align(
              alignment: Alignment.centerLeft,
              child: buildLabel("Description"),
            ),
            buildDescriptionBox(),

            const SizedBox(height: 60),

            // Back & Save Buttons
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                buildButton(
                  text: "Back",
                  color: Colors.grey,
                  onTap: () {
                    Navigator.pop(context);
                  },
                ),
                const SizedBox(width: 16),
                buildButton(
                  text: "Save & Continue",
                  color: Colors.red,
                  onTap: () async {
                    await saveData();
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const FlatmateAmenitiesScreen(),
                      ),
                    );
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}