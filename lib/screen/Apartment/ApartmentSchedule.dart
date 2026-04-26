import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:rentit/screen/DashboardScreen.dart';

class ApartmentScheduleForm extends StatefulWidget {
  const ApartmentScheduleForm({super.key});

  @override
  State<ApartmentScheduleForm> createState() => _ApartmentScheduleFormState();
}

class _ApartmentScheduleFormState extends State<ApartmentScheduleForm> {
  String availability = "";
  String startTime = "";
  String endTime = "";
  bool allDay = false;

  final Color primary = const Color(0xFF00897B);

  String apiBase = "https://rentit-vp5s.onrender.com";

  List<String> timeOptions = [];

  @override
  void initState() {
    super.initState();
    timeOptions = generateTimeOptions();
  }

  // Generate Time Slots
  List<String> generateTimeOptions() {
    List<String> options = [];
    for (int i = 0; i < 48; i++) {
      int hour = i ~/ 2;
      String minutes = i % 2 == 0 ? "00" : "30";
      String suffix = hour >= 12 ? "PM" : "AM";
      int formattedHour = hour % 12 == 0 ? 12 : hour % 12;
      options.add(
        "${formattedHour.toString().padLeft(2, '0')}:$minutes $suffix",
      );
    }
    return options;
  }

  // Convert to 24h format
  String convertTo24(String time) {
    if (time.isEmpty) return "";
    List parts = time.split(" ");
    List hm = parts[0].split(":");

    int h = int.parse(hm[0]);
    String m = hm[1];
    String suffix = parts[1];

    if (suffix == "PM" && h != 12) h += 12;
    if (suffix == "AM" && h == 12) h = 0;

    return "${h.toString().padLeft(2, '0')}:$m";
  }

  bool isEndGreater(String start, String end) {
    return convertTo24(end).compareTo(convertTo24(start)) > 0;
  }

  List<String> getFilteredEndTimes() {
    if (startTime.isEmpty) return timeOptions;
    return timeOptions
        .where((t) => convertTo24(t).compareTo(convertTo24(startTime)) > 0)
        .toList();
  }

  // Save API
  Future<void> saveSchedule() async {
    if (!allDay) {
      if (startTime.isEmpty || endTime.isEmpty) {
        showSnack("⚠️ Please select start & end time");
        return;
      }

      if (!isEndGreater(startTime, endTime)) {
        showSnack("❌ End time must be greater than start time");
        return;
      }
    }

    final prefs = await SharedPreferences.getInstance();
    final propertyId = prefs.getInt("propertyId");
    final token = prefs.getString("token");

    if (propertyId == null) {
      showSnack("❌ Property ID missing");
      return;
    }
    if (token == null) {
      showSnack("❌ Token missing");
      return;
    }

    Map<String, dynamic> payload = {
      "availabilityDay": availability.isEmpty ? [] : [availability],
      "startTime": allDay ? null : convertTo24(startTime),
      "endTime": allDay ? null : convertTo24(endTime),
      "availableAllDay": allDay,
    };

    try {
      final res = await http.put(
        Uri.parse("$apiBase/property/$propertyId/availability"),
        headers: {
          "Content-Type": "application/json",
          "Authorization": "Bearer $token",
        },
        body: jsonEncode(payload),
      );

      if (res.statusCode == 200) {
        showSnack("✅ Saved Successfully");

        if (!mounted) return;

        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const DashboardPage()),
        );
      } else {
        final body = jsonDecode(res.body);
        showSnack("❌ Error: ${body["message"]}");
      }
    } catch (e) {
      showSnack("❌ Error: $e");
    }
  }

  void showSnack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Availability"),
        backgroundColor: primary,
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              "Availability",
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),

            const SizedBox(height: 10),

            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                buildOption("Everyday", "Mon-Sun"),
                buildOption("Weekday", "Mon-Fri"),
                buildOption("Weekend", "Sat,Sun"),
              ],
            ),

            const SizedBox(height: 25),
            const Text(
              "Select Time Schedule",
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),

            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField(
                    value: startTime.isEmpty ? null : startTime,
                    decoration: const InputDecoration(labelText: "Start Time"),
                    items: timeOptions
                        .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                        .toList(),
                    onChanged: allDay
                        ? null
                        : (v) {
                            setState(() {
                              startTime = v.toString();
                              endTime = "";
                            });
                          },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: DropdownButtonFormField(
                    value: endTime.isEmpty ? null : endTime,
                    decoration: const InputDecoration(labelText: "End Time"),
                    items: getFilteredEndTimes()
                        .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                        .toList(),
                    onChanged: allDay
                        ? null
                        : (v) => setState(() => endTime = v.toString()),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 10),

            Row(
              children: [
                Checkbox(
                  value: allDay,
                  onChanged: (v) {
                    setState(() {
                      allDay = v!;
                      startTime = "";
                      endTime = "";
                    });
                  },
                ),
                const Text("Available All Day"),
              ],
            ),

            const Spacer(),

            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: saveSchedule,
                style: ElevatedButton.styleFrom(
                  backgroundColor: primary,
                  padding: const EdgeInsets.all(14),
                ),
                child: const Text(
                  "Save And Continue",
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget buildOption(String label, String sub) {
    final bool active = availability == label;
    return GestureDetector(
      onTap: () => setState(() => availability = label),
      child: Container(
        padding: const EdgeInsets.all(12),
        width: 100,
        decoration: BoxDecoration(
          color: active ? primary : Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: primary),
        ),
        child: Column(
          children: [
            Text(
              label,
              style: TextStyle(
                color: active ? Colors.white : primary,
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              sub,
              style: TextStyle(
                color: active ? Colors.white70 : primary,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
