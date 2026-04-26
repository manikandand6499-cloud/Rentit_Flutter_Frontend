import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class ApartmentAmenitiesScreen extends StatefulWidget {
  const ApartmentAmenitiesScreen({super.key});

  @override
  State<ApartmentAmenitiesScreen> createState() =>
      _ApartmentAmenitiesScreenState();
}

class _ApartmentAmenitiesScreenState extends State<ApartmentAmenitiesScreen> {
  final String API_BASE = "https://rentit-vp5s.onrender.com";

  int bathroom = 0;
  int balcony = 0;
  String waterSupply = "";
  bool petAllowed = false;
  bool gymAllowed = false;
  bool nonVegAllowed = false;
  bool gateSecurity = false;
  String shownBy = "";
  String propertyCondition = "";
  String secondaryNumber = "";
  bool similar = false;
  String directions = "";
  List<String> amenities = [];

  bool loading = false;

  void toggleAmenity(String item) {
    setState(() {
      if (amenities.contains(item)) {
        amenities.remove(item);
      } else {
        amenities.add(item);
      }
    });
  }

  Future<void> handleSubmit() async {
    try {
      setState(() => loading = true);

      final prefs = await SharedPreferences.getInstance();
      final propertyId = prefs.getInt("propertyId");
      final token = prefs.getString("token");

      if (propertyId == null) {
        showSnack("Property ID missing");
        return;
      }

      final payload = {
        "bathroom": bathroom.toString(),
        "noOfBalcony": balcony.toString(),
        if (waterSupply.isNotEmpty) "waterSupply": {"type": waterSupply},
        "petAllowed": petAllowed,
        "GymAllowed": gymAllowed,
        "nonVegAllowed": nonVegAllowed,
        "gateSecurity": gateSecurity,
        if (shownBy.isNotEmpty) "shownBy": shownBy,
        if (propertyCondition.isNotEmpty)
          "propertyCondition": {"type": propertyCondition},
        if (secondaryNumber.isNotEmpty) "secondaryNumber": secondaryNumber,
        "unitsPropertiesavailaible": similar,
        if (directions.isNotEmpty) "directions": directions,
        if (amenities.isNotEmpty) "amenities": amenities,
      };

      final res = await http.put(
        Uri.parse(
          "$API_BASE/property/$propertyId/additional-residential-details",
        ),
        headers: {
          "Authorization": "Bearer $token",
          "Content-Type": "application/json",
        },
        body: jsonEncode(payload),
      );

      if (res.statusCode == 200) {
        showSnack("Saved 🚀");
        if (mounted) Navigator.pushNamed(context, "/apartmentphotos");
      } else {
        final data = jsonDecode(res.body);
        throw Exception(data["message"] ?? "Failed");
      }
    } catch (e) {
      showSnack("Error: $e");
    } finally {
      setState(() => loading = false);
    }
  }

  void showSnack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Widget _label(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 6, top: 4),
    child: Text(text, style: const TextStyle(fontWeight: FontWeight.w600)),
  );

  Widget _sectionTitle(String t) => Padding(
    padding: const EdgeInsets.only(bottom: 12, top: 4),
    child: Text(
      t,
      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
    ),
  );

  // COUNTER WIDGET
  Widget _counter(
    String label,
    int value,
    VoidCallback onDec,
    VoidCallback onInc,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _label(label),
        Row(
          children: [
            _counterBtn("-", onDec),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Text(
                "$value",
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            _counterBtn("+", onInc),
          ],
        ),
      ],
    );
  }

  Widget _counterBtn(String label, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          border: Border.all(color: const Color(0xffcccccc)),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Center(
          child: Text(
            label,
            style: const TextStyle(fontSize: 18, color: Colors.black87),
          ),
        ),
      ),
    );
  }

  // YES/NO TOGGLE WIDGET
  Widget _toggle(String label, bool value, void Function(bool) onChange) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(fontSize: 14)),
        Row(
          children: [
            _toggleBtn("No", !value, () => onChange(false)),
            const SizedBox(width: 6),
            _toggleBtn("Yes", value, () => onChange(true)),
          ],
        ),
      ],
    );
  }

  Widget _toggleBtn(String label, bool isActive, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: isActive ? const Color(0xff0f766e) : Colors.white,
          border: Border.all(
            color: isActive ? const Color(0xff0f766e) : const Color(0xffcccccc),
          ),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isActive ? Colors.white : Colors.black87,
            fontSize: 13,
          ),
        ),
      ),
    );
  }

  Widget _dropdown(
    String label,
    String value,
    List<String> items,
    void Function(String) onChanged,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _label(label),
        DropdownButtonFormField<String>(
          value: value.isEmpty ? null : value,
          decoration: InputDecoration(
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 12,
              vertical: 12,
            ),
          ),
          hint: const Text("Select"),
          items: items
              .map((e) => DropdownMenuItem(value: e, child: Text(e)))
              .toList(),
          onChanged: (val) => onChanged(val ?? ""),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final amenityList = [
      "Lift",
      "Internet Services",
      "Air Conditioner",
      "Club House",
      "Intercom",
      "Swimming Pool",
      "Children Play Area",
      "Fire Safety",
      "Servant Room",
      "Shopping Center",
      "Gas Pipeline",
      "Park",
      "Rain Water Harvesting",
      "Sewage Treatment Plant",
      "House Keeping",
      "Power Backup",
      "Visitor Parking",
    ];

    return Scaffold(
      backgroundColor: const Color(0xfff3f4f6),
      appBar: AppBar(
        title: const Text("Additional Property Details"),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 1,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Card(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // COUNTERS
                Wrap(
                  spacing: 30,
                  runSpacing: 16,
                  children: [
                    _counter(
                      "Bathroom(s)",
                      bathroom,
                      () => setState(
                        () => bathroom = (bathroom - 1).clamp(0, 99),
                      ),
                      () => setState(() => bathroom++),
                    ),
                    _counter(
                      "Balcony",
                      balcony,
                      () =>
                          setState(() => balcony = (balcony - 1).clamp(0, 99)),
                      () => setState(() => balcony++),
                    ),
                  ],
                ),

                const SizedBox(height: 20),

                _dropdown("Water Supply", waterSupply, [
                  "Corporation",
                  "Borewell",
                  "Both",
                ], (v) => setState(() => waterSupply = v)),

                const Divider(height: 32),

                _sectionTitle("Preferences"),
                Column(
                  children: [
                    _toggle(
                      "Pet Allowed",
                      petAllowed,
                      (v) => setState(() => petAllowed = v),
                    ),
                    const SizedBox(height: 12),
                    _toggle(
                      "Gym",
                      gymAllowed,
                      (v) => setState(() => gymAllowed = v),
                    ),
                    const SizedBox(height: 12),
                    _toggle(
                      "Non-Veg Allowed",
                      nonVegAllowed,
                      (v) => setState(() => nonVegAllowed = v),
                    ),
                    const SizedBox(height: 12),
                    _toggle(
                      "Gated Security",
                      gateSecurity,
                      (v) => setState(() => gateSecurity = v),
                    ),
                  ],
                ),

                const Divider(height: 32),

                Wrap(
                  spacing: 16,
                  runSpacing: 16,
                  children: [
                    SizedBox(
                      width: 280,
                      child: _dropdown("Who will show?", shownBy, [
                        "Need help",
                        "i will show",
                        "neighbours",
                        "Friends/Relatives",
                        "Owner",
                        "Tenants",
                        "Security",
                        "Others",
                      ], (v) => setState(() => shownBy = v)),
                    ),
                    SizedBox(
                      width: 280,
                      child: _dropdown(
                        "Property Condition",
                        propertyCondition,
                        [
                          "Vacant",
                          "Tenant on Notice Period",
                          "New Property",
                          "Need Help to Manage",
                        ],
                        (v) => setState(() => propertyCondition = v),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 16),

                TextField(
                  keyboardType: TextInputType.phone,
                  decoration: InputDecoration(
                    hintText: "Secondary Phone Number",
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 12,
                    ),
                  ),
                  onChanged: (v) => setState(() => secondaryNumber = v),
                ),

                const SizedBox(height: 16),

                // SIMILAR UNITS
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text("Similar units available?"),
                    Row(
                      children: [
                        _toggleBtn(
                          "No",
                          !similar,
                          () => setState(() => similar = false),
                        ),
                        const SizedBox(width: 6),
                        _toggleBtn(
                          "Yes",
                          similar,
                          () => setState(() => similar = true),
                        ),
                      ],
                    ),
                  ],
                ),

                const SizedBox(height: 16),

                _label("Directions"),
                TextField(
                  maxLines: 3,
                  decoration: InputDecoration(
                    hintText: "Enter nearby landmarks or directions...",
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    contentPadding: const EdgeInsets.all(12),
                  ),
                  onChanged: (v) => setState(() => directions = v),
                ),

                const Divider(height: 32),

                _sectionTitle("Amenities"),

                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: amenityList.map((item) {
                    final selected = amenities.contains(item);
                    return GestureDetector(
                      onTap: () => toggleAmenity(item),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: selected
                              ? const Color(0xff0f766e)
                              : Colors.white,
                          border: Border.all(
                            color: selected
                                ? const Color(0xff0f766e)
                                : const Color(0xffcccccc),
                          ),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (selected)
                              const Padding(
                                padding: EdgeInsets.only(right: 6),
                                child: Icon(
                                  Icons.check,
                                  size: 14,
                                  color: Colors.white,
                                ),
                              ),
                            Text(
                              item,
                              style: TextStyle(
                                color: selected ? Colors.white : Colors.black87,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),

                const SizedBox(height: 24),

                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: loading ? null : handleSubmit,
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 15),
                      backgroundColor: const Color(0xff0f766e),
                    ),
                    child: Text(
                      loading ? "Saving..." : "Save & Continue",
                      style: const TextStyle(color: Colors.white),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
