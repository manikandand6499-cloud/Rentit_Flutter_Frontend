import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class CommercialAmenities extends StatefulWidget {
  const CommercialAmenities({super.key});

  @override
  State<CommercialAmenities> createState() => _CommercialAmenitiesState();
}

class _CommercialAmenitiesState extends State<CommercialAmenities> {
  final String API_BASE = "https://rentit-vp5s.onrender.com";

  Map<String, dynamic> form = {
    "powerBackup": "",
    "lift": "",
    "parking": "",
    "washroom": "",
    "slots": "",
    "waterStorage": "",
    "security": "",
    "propertyCondition": "",
    "business": "",
    "similar": false,
    "directions": "",
  };

  void update(String key, dynamic value) {
    setState(() => form[key] = value);
  }

  Future<void> handleSubmit() async {
    final prefs = await SharedPreferences.getInstance();
    final propertyId = prefs.getInt("propertyId");
    final token = prefs.getString("token");

    final payload = {
      "parking": form["parking"] == "" ? null : {"type": form["parking"]},
      "restrictions": {
        "powerBackup": form["powerBackup"],
        "lift": form["lift"],
        "washroom": form["washroom"],
      },
      "societyAmenities": {
        "waterStorage": form["waterStorage"],
        "security": form["security"],
      },
      "roomAmenities": {
        "slots": form["slots"] == "" ? null : int.parse(form["slots"]),
      },
      "propertyCondition": form["propertyCondition"] == ""
          ? null
          : {"type": form["propertyCondition"]},
      "isBusinessRunning": form["business"] == ""
          ? null
          : {"type": form["business"]},
      "unitsPropertiesavailaible": form["similar"],
      "addOthertags": form["directions"],
      "furnishing": {},
      "foodType": {},
    };

    final res = await http.put(
      Uri.parse("$API_BASE/property/$propertyId/amenities"),
      headers: {
        "Content-Type": "application/json",
        "Authorization": "Bearer $token",
      },
      body: jsonEncode(payload),
    );

    if (res.statusCode == 200) {
      Navigator.pushNamed(context, "/commercialPhotos");
    } else {
      debugPrint("Error: ${res.body}");
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Commercial Amenities")),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            dropdown("Power Backup", "powerBackup", [
              "None",
              "Partial Backup",
              "Full Backup",
              "DG Backup",
            ]),

            dropdown("Lift", "lift", ["None", "Personal", "Common"]),

            dropdown("Parking", "parking", [
              "None",
              "Public",
              "Reserved",
              "Public And Reserved",
            ]),

            dropdown("Washroom", "washroom", ["None", "Shared", "Private"]),

            textField("No of Available Slots", "slots"),

            dropdown("Water Storage", "waterStorage", [
              "No Storage",
              "Overhead Tank",
              "Underground Tank",
              "24/7 Water Supply",
            ]),

            dropdown("Security", "security", [
              "No Security",
              "Security Guard",
              "CCTV",
              "Gated Security",
              "24/7 Security",
            ]),

            dropdown("Current Property Condition", "propertyCondition", [
              "Vacant",
              "Currently rented/leased",
              "Own Business",
              "New Property",
            ]),

            dropdown("Current Running Business", "business", [
              "None",
              "Office",
              "Restaurant/Cafe",
              "Store/Showroom",
              "Cloud Kitchen",
              "Clinic",
              "School/Institute",
              "Industrial Use",
              "Other Business",
            ]),

            const SizedBox(height: 20),
            Row(
              children: [
                const Text("Similar Units Available?"),
                const Spacer(),
                choice("No", false),
                const SizedBox(width: 10),
                choice("Yes", true),
              ],
            ),

            const SizedBox(height: 20),
            TextField(
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: "Directions",
                border: OutlineInputBorder(),
              ),
              onChanged: (v) => update("directions", v),
            ),

            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: handleSubmit,
              child: const Text("Save & Continue"),
            ),
          ],
        ),
      ),
    );
  }

  Widget textField(String label, String key) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label),
        TextField(
          keyboardType: TextInputType.number,
          onChanged: (v) => update(key, v),
          decoration: const InputDecoration(border: OutlineInputBorder()),
        ),
        const SizedBox(height: 15),
      ],
    );
  }

  Widget dropdown(String label, String key, List<String> items) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label),
        DropdownButtonFormField(
          value: form[key] == "" ? null : form[key],
          items: items
              .map((v) => DropdownMenuItem(value: v, child: Text(v)))
              .toList(),
          onChanged: (v) => update(key, v),
        ),
        const SizedBox(height: 15),
      ],
    );
  }

  Widget choice(String label, bool value) {
    return ChoiceChip(
      label: Text(label),
      selected: form["similar"] == value,
      onSelected: (_) => update("similar", value),
    );
  }
}
