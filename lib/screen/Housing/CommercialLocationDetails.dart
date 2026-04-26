import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:rentit/screen/Apartment/ApartmentPropertydetails.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:geolocator/geolocator.dart';

class CommercialLocationDetailsScreen extends StatefulWidget {
  const CommercialLocationDetailsScreen({super.key});

  @override
  State<CommercialLocationDetailsScreen> createState() =>
      _CommercialLocationDetailsScreenState();
}

class _CommercialLocationDetailsScreenState
    extends State<CommercialLocationDetailsScreen> {
  final String API_BASE = "https://rentit-vp5s.onrender.com";

  // ── State ──────────────────────────────────────────────────────────────────
  String city = "";
  final List<String> cities = ["Chennai", "Hyderabad", "Bengaluru"];

  final TextEditingController localityCtrl = TextEditingController();
  final TextEditingController streetCtrl = TextEditingController();
  final TextEditingController landmarkCtrl = TextEditingController();

  double? latitude;
  double? longitude;
  bool locationLoading = false;
  bool saving = false;

  // ── Init ───────────────────────────────────────────────────────────────────
  @override
  void initState() {
    super.initState();
    _loadSavedCity();
  }

  Future<void> _loadSavedCity() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString("selectedCity") ?? "";
    if (saved.isNotEmpty) setState(() => city = saved);
  }

  @override
  void dispose() {
    localityCtrl.dispose();
    streetCtrl.dispose();
    landmarkCtrl.dispose();
    super.dispose();
  }

  // ── GPS ────────────────────────────────────────────────────────────────────
  Future<void> handleCurrentLocation() async {
    setState(() => locationLoading = true);
    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        // Opens the device location settings screen
        await Geolocator.openLocationSettings();
        showSnack("Please enable location and try again");
        return;
      }

      LocationPermission perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
        if (perm == LocationPermission.denied) {
          showSnack("Permission denied");
          return;
        }
      }
      if (perm == LocationPermission.deniedForever) {
        await Geolocator.openAppSettings();
        showSnack("Please enable location in app settings");
        return;
      }

      final pos = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );
      setState(() {
        latitude = pos.latitude;
        longitude = pos.longitude;
      });
      showSnack("Location captured ✅");
    } catch (e) {
      showSnack("Unable to fetch location: $e");
    } finally {
      setState(() => locationLoading = false);
    }
  }

  // ── Save ───────────────────────────────────────────────────────────────────
  Future<void> handleNext() async {
    if (city.trim().isEmpty) {
      showSnack("City is required");
      return;
    }
    if (localityCtrl.text.trim().isEmpty) {
      showSnack("Please enter locality within $city");
      return;
    }
    if (latitude == null || longitude == null) {
      showSnack("Please select location on map");
      return;
    }

    try {
      setState(() => saving = true);

      final prefs = await SharedPreferences.getInstance();
      final propertyId = prefs.getInt("propertyId");
      final token = prefs.getString("token");

      if (propertyId == null) {
        showSnack("Property ID missing");
        return;
      }

      final payload = <String, dynamic>{
        "city": city.trim(),
        "locality": localityCtrl.text.trim(),
        if (streetCtrl.text.trim().isNotEmpty) "street": streetCtrl.text.trim(),
        if (landmarkCtrl.text.trim().isNotEmpty)
          "landmark": landmarkCtrl.text.trim(),
        "latitude": latitude,
        "longitude": longitude,
      };

      final res = await http.put(
        Uri.parse("$API_BASE/property/$propertyId/amenities"),
        headers: {
          "Authorization": "Bearer $token",
          "Content-Type": "application/json",
        },
        body: jsonEncode(payload),
      );

      if (res.statusCode == 200) {
        if (mounted)
          Navigator.pushNamed(context, "/commercialProvideRentalDetails");
      } else {
        final data = jsonDecode(res.body);
        throw Exception(data["message"] ?? "Failed to save");
      }
    } catch (e) {
      showSnack("Error: $e");
    } finally {
      setState(() => saving = false);
    }
  }

  void showSnack(String msg) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));

  // ── Reusable widgets ───────────────────────────────────────────────────────
  Widget _label(String text) => Padding(
    padding: const EdgeInsets.only(top: 20, bottom: 8),
    child: Text(
      text,
      style: const TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: Colors.black87,
      ),
    ),
  );

  Widget _inputBox(TextEditingController ctrl, String placeholder) => TextField(
    controller: ctrl,
    style: const TextStyle(fontSize: 14),
    decoration: InputDecoration(
      hintText: placeholder,
      hintStyle: const TextStyle(color: Color(0xffaaaaaa), fontSize: 14),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: Color(0xffcccccc)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: Color(0xffcccccc)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(8),
        borderSide: const BorderSide(color: Color(0xff0f766e), width: 1.5),
      ),
    ),
  );

  // ── Build ──────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xfff0f2f5),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 28, 24, 40),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ── Header ─────────────────────────────────────────────────────
              Row(
                children: [
                  GestureDetector(
                    onTap: () => Navigator.pop(context),
                    child: const Icon(
                      Icons.arrow_back,
                      size: 22,
                      color: Colors.black87,
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Text(
                    "Locality Details",
                    style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                  ),
                ],
              ),

              // ── City ───────────────────────────────────────────────────────
              _label("City *"),
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  border: Border.all(color: const Color(0xffcccccc)),
                  borderRadius: BorderRadius.circular(8),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<String>(
                    value: city.isEmpty ? null : city,
                    isExpanded: true,
                    hint: const Text(
                      "Select City",
                      style: TextStyle(color: Color(0xffaaaaaa), fontSize: 14),
                    ),
                    style: const TextStyle(fontSize: 14, color: Colors.black87),
                    items: cities
                        .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                        .toList(),
                    onChanged: (val) => setState(() => city = val ?? city),
                  ),
                ),
              ),

              // ── Locality ───────────────────────────────────────────────────
              _label("Locality *"),
              _inputBox(localityCtrl, "Enter location / society name"),

              // 📍 teal text link (below locality input)
              const SizedBox(height: 8),
              GestureDetector(
                onTap: handleCurrentLocation,
                child: const Text(
                  "📍 Use Current Location",
                  style: TextStyle(
                    color: Color(0xff0f766e),
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),

              // ── Street / Area ──────────────────────────────────────────────
              _label("Street / Area *"),
              _inputBox(streetCtrl, "e.g. Evergreen street"),

              // ── Landmark ───────────────────────────────────────────────────
              _label("Landmark"),
              _inputBox(landmarkCtrl, "Popular Landmark Nearby"),

              // ── Use Current Location teal button ───────────────────────────
              const SizedBox(height: 24),
              SizedBox(
                width: 220,
                child: ElevatedButton.icon(
                  onPressed: locationLoading ? null : handleCurrentLocation,
                  icon: locationLoading
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2,
                          ),
                        )
                      : const Text("📍", style: TextStyle(fontSize: 16)),
                  label: Text(
                    locationLoading ? "Locating..." : "Use Current Location",
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xff0f766e),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 13,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(6),
                    ),
                    elevation: 0,
                  ),
                ),
              ),

              // ── Debug coords line ──────────────────────────────────────────
              const SizedBox(height: 10),
              Text(
                locationLoading
                    ? "Loading..."
                    : (latitude != null && longitude != null)
                    ? "Lat: ${latitude!.toStringAsFixed(5)} | Lng: ${longitude!.toStringAsFixed(5)}"
                    : "No location selected",
                style: const TextStyle(fontSize: 12, color: Color(0xff666666)),
              ),

              // ── Back + Save buttons ────────────────────────────────────────
              const SizedBox(height: 36),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // Back — grey background matching React #ddd
                  SizedBox(
                    width: 100,
                    child: TextButton(
                      onPressed: () => Navigator.pop(context),
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        backgroundColor: const Color(0xffdddddd),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(6),
                        ),
                        foregroundColor: Colors.black87,
                      ),
                      child: const Text("Back", style: TextStyle(fontSize: 14)),
                    ),
                  ),

                  // Save & Continue — red matching React #ef4444
                  SizedBox(
                    width: 180,
                    child: ElevatedButton(
                      onPressed: saving ? null : handleNext,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xffef4444),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(6),
                        ),
                        elevation: 0,
                      ),
                      child: saving
                          ? const SizedBox(
                              height: 18,
                              width: 18,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2,
                              ),
                            )
                          : const Text(
                              "Save & Continue",
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
