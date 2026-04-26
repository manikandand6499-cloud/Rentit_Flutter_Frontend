import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';

class CommercialPropertyDetailsScreen extends StatefulWidget {
  const CommercialPropertyDetailsScreen({super.key});

  @override
  State<CommercialPropertyDetailsScreen> createState() =>
      _CommercialPropertyDetailsScreenState();
}

class _CommercialPropertyDetailsScreenState
    extends State<CommercialPropertyDetailsScreen> {
  final String API_BASE = "https://rentit-vp5s.onrender.com";

  final form = {
    "propertyType2": "",
    "buildingType": "",
    "propertyAge": "",
    "floor": "",
    "totalFloor": "",
    "builtUpArea": "",
    "furnishing": "",
  };

  List<String> features = [];

  void toggleFeature(String f) {
    setState(() {
      features.contains(f) ? features.remove(f) : features.add(f);
    });
  }

  Future<void> handleSubmit() async {
    final prefs = await SharedPreferences.getInstance();
    final propertyId = prefs.getInt("propertyId");
    final token = prefs.getString("token");

    if (propertyId == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text("Property ID Missing")));
      return;
    }

    final payload = {
      "propertyType2": form["propertyType2"],
      "buildingType": form["buildingType"],
      "propertyAge": form["propertyAge"],
      "floor": int.tryParse(form["floor"] ?? ""),
      "totalFloor": int.tryParse(form["totalFloor"] ?? ""),
      "builtUpArea": int.tryParse(form["builtUpArea"] ?? ""),
      "furnishing": form["furnishing"] != ""
          ? {"type": form["furnishing"]}
          : null,
      "otherFeatures": {"features": features},
    };

    final response = await http.put(
      Uri.parse("$API_BASE/property/$propertyId/amenities"),
      headers: {
        "Authorization": "Bearer $token",
        "Content-Type": "application/json",
      },
      body: jsonEncode(payload),
    );

    if (response.statusCode == 200) {
      Navigator.pushNamed(context, "/commercialLocationDetails");
    } else {
      print(response.body);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Commercial Property Details")),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            dropdown("Property Type*", "propertyType2", [
              "Office Space",
              "Co-Working",
              "Shop",
              "Showroom",
              "Godown/Warehouse",
              "Industrial Shed",
              "Industrial Building",
              "Other business",
            ]),
            dropdown("Building Type*", "buildingType", [
              "Independent House",
              "Business Park",
              "Mall",
              "Standalone Building",
              "Independent Shop",
            ]),
            dropdown("Property Age*", "propertyAge", [
              "Less than a year",
              "1 to 3 years",
              "3 to 5 years",
              "5 to 10 years",
              "More than 10 years",
            ]),
            textField("Floor", "floor"),
            textField("Total Floor", "totalFloor"),
            textField("Super Built-up Area (sq.ft)", "builtUpArea"),
            dropdown("Furnishing*", "furnishing", [
              "Fully Furnished",
              "Semi Furnished",
              "Unfurnished",
            ]),

            const SizedBox(height: 15),
            const Text(
              "Other Features",
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            Wrap(
              spacing: 10,
              children: ["On Main Road", "Corner Property"].map((f) {
                return ChoiceChip(
                  label: Text(f),
                  selected: features.contains(f),
                  onSelected: (_) => toggleFeature(f),
                );
              }).toList(),
            ),

            const SizedBox(height: 30),
            ElevatedButton(
              onPressed: handleSubmit,
              child: const Text("Save & Continue"),
            ),
          ],
        ),
      ),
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
          onChanged: (v) => setState(() => form[key] = v.toString()),
        ),
        const SizedBox(height: 12),
      ],
    );
  }

  Widget textField(String label, String key) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label),
        TextField(
          keyboardType: TextInputType.number,
          onChanged: (v) => form[key] = v,
          decoration: const InputDecoration(border: OutlineInputBorder()),
        ),
        const SizedBox(height: 12),
      ],
    );
  }
}
