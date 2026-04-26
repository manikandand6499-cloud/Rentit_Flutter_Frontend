import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:http/http.dart' as http;

class CommercialProvideRentalDetails extends StatefulWidget {
  const CommercialProvideRentalDetails({super.key});

  @override
  State<CommercialProvideRentalDetails> createState() =>
      _CommercialProvideRentalDetailsState();
}

class _CommercialProvideRentalDetailsState
    extends State<CommercialProvideRentalDetails> {
  final String API_BASE = "https://rentit-vp5s.onrender.com";

  Map<String, dynamic> form = {
    "expectedRent": "",
    "deposit": "",
    "rentNegotiable": false,
    "depositNegotiable": false,
    "maintenanceExtra": false,
    "maintenanceAmount": "",
    "leaseDuration": "",
    "lockinPeriod": "",
    "availableFrom": "",
    "idealFor": [],
    "addOthertags": "",
  };

  void update(String key, dynamic value) {
    setState(() => form[key] = value);
  }

  void toggleIdeal(String value) {
    setState(() {
      if (form["idealFor"].contains(value)) {
        form["idealFor"].remove(value);
      } else {
        form["idealFor"].add(value);
      }
    });
  }

  Future<void> handleSubmit() async {
    final prefs = await SharedPreferences.getInstance();
    final propertyId = prefs.getInt("propertyId");
    final token = prefs.getString("token");

    final payload = {
      "expectedRent": int.tryParse(form["expectedRent"] ?? "") ?? 0,
      "deposit": int.tryParse(form["deposit"] ?? "") ?? 0,
      "maintenanceAmount": form["maintenanceAmount"]?.toString(),
      "rentNegotiable": form["rentNegotiable"],
      "depositNegotiable": form["depositNegotiable"],
      "maintenanceExtra": form["maintenanceExtra"],
      "leaseDuration": form["leaseDuration"],
      "lockinPeriod": form["lockinPeriod"],
      "availableFrom": form["availableFrom"],
      "idealFor": form["idealFor"],
      "addOthertags": form["addOthertags"],
    };

    final res = await http.put(
      Uri.parse("$API_BASE/property/$propertyId/price"),
      headers: {
        "Content-Type": "application/json",
        "Authorization": "Bearer $token",
      },
      body: jsonEncode(payload),
    );

    if (res.statusCode == 200) {
      Navigator.pushNamed(context, "/commercialAmenities");
    } else {
      debugPrint("ERROR: ${res.body}");
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text("Provide Rental Details")),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            numberField("Expected Rent (₹)", "expectedRent"),
            numberField("Deposit (₹)", "deposit"),

            Row(children: [checkbox("Rent Negotiable", "rentNegotiable")]),

            Row(
              children: [checkbox("Deposit Negotiable", "depositNegotiable")],
            ),

            Row(children: [checkbox("Maintenance Extra", "maintenanceExtra")]),

            dropdown("Lease Duration", "leaseDuration", [
              "1 year",
              "2 years",
              "3 years",
            ]),

            dropdown("Lock-in Period", "lockinPeriod", ["6 months", "1 year"]),

            datePicker("Available From", "availableFrom"),

            numberField("Monthly Maintenance (₹)", "maintenanceAmount"),

            const SizedBox(height: 15),
            const Text(
              "Ideal For",
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),

            Wrap(
              spacing: 10,
              children: ["Bank", "Service Center", "Show Room", "ATM", "Retail"]
                  .map(
                    (item) => ChoiceChip(
                      label: Text(item),
                      selected: form["idealFor"].contains(item),
                      onSelected: (_) => toggleIdeal(item),
                    ),
                  )
                  .toList(),
            ),

            const SizedBox(height: 20),
            TextField(
              decoration: const InputDecoration(
                labelText: "Add Other Tags",
                border: OutlineInputBorder(),
              ),
              onChanged: (v) => update("addOthertags", v),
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

  Widget numberField(String label, String key) {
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

  Widget checkbox(String label, String key) {
    return Expanded(
      child: CheckboxListTile(
        value: form[key],
        title: Text(label),
        onChanged: (v) => update(key, v),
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
          onChanged: (v) => update(key, v),
        ),
        const SizedBox(height: 15),
      ],
    );
  }

  Widget datePicker(String label, String key) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label),
        TextField(
          readOnly: true,
          controller: TextEditingController(text: form[key]),
          onTap: () async {
            final picked = await showDatePicker(
              context: context,
              firstDate: DateTime(2020),
              lastDate: DateTime(2035),
            );
            if (picked != null) {
              update(key, "${picked.year}-${picked.month}-${picked.day}");
            }
          },
          decoration: const InputDecoration(border: OutlineInputBorder()),
        ),
        const SizedBox(height: 15),
      ],
    );
  }
}
