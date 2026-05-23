import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:rentit/main/DashboardScreen.dart';

class PGScheduleForm extends StatefulWidget {
  const PGScheduleForm({super.key});

  @override
  State<PGScheduleForm> createState() => _PGScheduleFormState();
}

class _PGScheduleFormState extends State<PGScheduleForm> {
  String availability = "";
  String startTime = "";
  String endTime = "";
  bool allDay = false;

  final Color primary = const Color(0xFF00897B);

  String apiBase = "http://10.128.3.103:5000";

  List<String> timeOptions = [];

  @override
  void initState() {
    super.initState();
    timeOptions = generateTimeOptions();
    loadExistingData();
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

String convertTo12(String time24) {
  if (time24.isEmpty) return "";

  try {
    final parts = time24.split(":");
    int hour = int.parse(parts[0]);
    final minute = parts[1].substring(0, 2);

    final suffix = hour >= 12 ? "PM" : "AM";
    final formattedHour = hour % 12 == 0 ? 12 : hour % 12;

    return "${formattedHour.toString().padLeft(2, '0')}:$minute $suffix";
  } catch (e) {
    return "";
  }
}


Future<void> loadExistingData() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    final propertyId = prefs.getInt("propertyId");
    final token = prefs.getString("token");

    print("📌 PROPERTY ID: $propertyId");

    if (propertyId == null || token == null || token.isEmpty) return;

    final res = await http.get(
      Uri.parse("$apiBase/property/$propertyId"),
      headers: {
        "Authorization": "Bearer $token",
        "Content-Type": "application/json",
      },
    );

    print("📌 STATUS CODE: ${res.statusCode}");
    print("📌 RESPONSE BODY: ${res.body}");

    if (res.statusCode == 200) {
      final data = jsonDecode(res.body);

      if (!mounted) return;

      setState(() {
        // ✅ Availability
        final availabilityData = data["availabilityDay"];

        if (availabilityData is List && availabilityData.isNotEmpty) {
          availability = availabilityData.first.toString();
        } else if (availabilityData is String &&
            availabilityData.isNotEmpty) {
          availability = availabilityData;
        } else {
          availability = "";
        }

        // ✅ All Day
        allDay = data["availableAllDay"] ?? false;

        // ✅ Start Time
        if (data["startTime"] != null &&
            data["startTime"].toString().isNotEmpty) {
          startTime = convertTo12(data["startTime"].toString());
        } else {
          startTime = "";
        }

        // ✅ End Time
        if (data["endTime"] != null &&
            data["endTime"].toString().isNotEmpty) {
          endTime = convertTo12(data["endTime"].toString());
        } else {
          endTime = "";
        }

        // ✅ If all day checked, clear times
        if (allDay) {
          startTime = "";
          endTime = "";  
        }
      });

      print("✅ Availability Loaded: $availability");
      print("✅ All Day Loaded: $allDay");
      print("✅ Start Time Loaded: $startTime");
      print("✅ End Time Loaded: $endTime");
    }
  } catch (e) {
    print("❌ LOAD EXISTING DATA ERROR: $e");
  }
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
