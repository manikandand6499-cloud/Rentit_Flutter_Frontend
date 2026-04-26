import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:rentit/main/MyActivityScreen.dart';
import 'package:shared_preferences/shared_preferences.dart';

class VisitSchedulerScreen extends ConsumerStatefulWidget {
  final int propertyId;
  final int? visitId;
  final String? initialTime;
  final String? initialDate;

  const VisitSchedulerScreen({
    super.key,
    required this.propertyId,
    this.visitId,
    this.initialTime,
    this.initialDate,
  });

  @override
  ConsumerState<VisitSchedulerScreen> createState() =>
      _VisitSchedulerScreenState();
}

class _VisitSchedulerScreenState extends ConsumerState<VisitSchedulerScreen> {
  static const String API_BASE = "https://rentit-vp5s.onrender.com";

  int activeIndex = 0;
  String? selectedTime;
  bool loading = false;

  DateTime? availableFrom;

  @override
  void initState() {
    super.initState();
    fetchAvailability();
    if (widget.initialTime != null) {
      selectedTime = widget.initialTime;
    }
  }

  /* ───────── FETCH ───────── */
  Future<void> fetchAvailability() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString("token");

      final res = await http.get(
        Uri.parse("$API_BASE/property/${widget.propertyId}"),
        headers: {"Authorization": "Bearer $token"},
      );

      if (res.statusCode == 200) {
        final p = jsonDecode(res.body);

        setState(() {
          availableFrom = DateTime.parse(p["availableFrom"]);
        });
      }
    } catch (e) {
      debugPrint(e.toString());
    }
  }

  /* ───────── DATES ───────── */
  List<DateTime> getDates() {
    final today = DateTime.now();

    final start = today.isAfter(availableFrom!) ? today : availableFrom!;

    return List.generate(15, (i) => start.add(Duration(days: i)));
  }

  /* ───────── TIME SLOTS (7AM–10PM) ───────── */
  List<String> generateTimeSlots() {
    List<String> slots = [];

    for (int h = 7; h <= 22; h++) {
      for (int m = 0; m < 60; m += 30) {
        final time = TimeOfDay(hour: h, minute: m);
        slots.add(time.format(context));
      }
    }

    return slots;
  }

  // List<String> timeSlots = [
  //   "07:00 AM",
  //   "07:30 AM",
  //   "08:00 AM",
  //   "08:30 AM",
  //   "09:00 AM",
  //   "09:30 AM",
  //   "10:00 AM",
  //   "10:30 AM",
  //   "11:00 AM",
  //   "11:30 AM",
  //   "12:00 PM",
  //   "12:30 PM",
  //   "01:00 PM",
  //   "01:30 PM",
  //   "02:00 PM",
  //   "02:30 PM",
  //   "03:00 PM",
  //   "03:30 PM",
  //   "04:13 PM",
  //   "04:30 PM",
  //   "05:00 PM",
  //   "05:30 PM",
  //   "06:00 PM",
  //   "06:30 PM",
  //   "07:00 PM",
  //   "07:54 PM",
  //   "08:05 PM",
  //   "08:54 PM",
  //   "09:29 PM",
  //   "09:52 PM",
  //   "09:53 PM",
  // ];

  String convertTo24(String time) {
    final parts = time.split(" ");
    final hm = parts[0].split(":");
    int hour = int.parse(hm[0]);
    final minute = hm[1];

    if (parts[1] == "PM" && hour != 12) hour += 12;
    if (parts[1] == "AM" && hour == 12) hour = 0;

    return "${hour.toString().padLeft(2, '0')}:$minute";
  }

  bool isPastTime(String time, DateTime selectedDate) {
    final now = DateTime.now();
    final t24 = convertTo24(time);

    final dt = DateTime.parse("${selectedDate.toString().split(" ")[0]}T$t24");

    return dt.isBefore(now);
  }

  Future<void> handleConfirm(List<DateTime> dates) async {
    if (selectedTime == null) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text("Select time ⚠️")));
      return;
    }

    try {
      setState(() => loading = true);

      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString("token");

      if (token == null) throw Exception("User not logged in");

      final date = dates[activeIndex].toString().split(" ")[0];
      final time24 = convertTo24(selectedTime!);

      http.Response res;

      // 🔥 🔁 RESCHEDULE MODE
      if (widget.visitId != null) {
        res = await http.patch(
          Uri.parse("$API_BASE/visit/${widget.visitId}/reschedule"),
          headers: {
            "Content-Type": "application/json",
            "Authorization": "Bearer $token",
          },
          body: jsonEncode({"date": date, "time": time24}),
        );
      }
      // 🆕 NEW BOOKING
      else {
        res = await http.post(
          Uri.parse("$API_BASE/visit"),
          headers: {
            "Content-Type": "application/json",
            "Authorization": "Bearer $token",
          },
          body: jsonEncode({
            "propertyId": widget.propertyId,
            "date": date,
            "time": time24,
          }),
        );
      }

      // ✅ SUCCESS
      if (res.statusCode == 200 || res.statusCode == 201) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              widget.visitId != null
                  ? "Visit rescheduled 🔁"
                  : "Visit booked 🔥",
            ),
          ),
        );

        ref.invalidate(visitProvider); // 🔥 refresh MyActivity

        Navigator.pop(context);
      } else {
        final error = jsonDecode(res.body);
        throw error["message"] ?? "Something went wrong";
      }
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      setState(() => loading = false);
    }
  }

  /* ───────── UI ───────── */
  @override
  Widget build(BuildContext context) {
    if (availableFrom == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final dates = getDates();
    final slots = generateTimeSlots();
    // final slots = timeSlots;

    return Scaffold(
      appBar: AppBar(title: const Text("Schedule Visit")),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            const Text(
              "Schedule your FREE visit",
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),

            const SizedBox(height: 16),

            // 📅 DATE
            SizedBox(
              height: 80,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                itemCount: dates.length,
                itemBuilder: (_, i) {
                  final d = dates[i];

                  return GestureDetector(
                    onTap: () {
                      setState(() {
                        activeIndex = i;
                        selectedTime = null;
                      });
                    },
                    child: Container(
                      width: 70,
                      margin: const EdgeInsets.only(right: 10),
                      decoration: BoxDecoration(
                        color: activeIndex == i
                            ? Colors.teal
                            : Colors.grey.shade200,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            "${d.day}",
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            [
                              "Sun",
                              "Mon",
                              "Tue",
                              "Wed",
                              "Thu",
                              "Fri",
                              "Sat",
                            ][d.weekday % 7],
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),

            const SizedBox(height: 20),

            // 🕒 TIME GRID
            Expanded(
              child: GridView.builder(
                itemCount: slots.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  childAspectRatio: 2.5,
                ),
                itemBuilder: (_, i) {
                  final time = slots[i];
                  final isPast = isPastTime(time, dates[activeIndex]);

                  final disabled = isPast;

                  return GestureDetector(
                    onTap: disabled
                        ? null
                        : () => setState(() {
                            selectedTime = time;
                          }),
                    child: Container(
                      margin: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: selectedTime == time
                            ? Colors.orange.shade100
                            : disabled
                            ? Colors.grey.shade300
                            : Colors.grey.shade200,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: selectedTime == time
                              ? Colors.orange
                              : Colors.transparent,
                          width: 2,
                        ),
                      ),
                      child: Center(
                        child: Text(
                          time,
                          style: TextStyle(
                            color: disabled
                                ? Colors.grey
                                : selectedTime == time
                                ? Colors.orange.shade800
                                : Colors.black,
                            fontWeight: selectedTime == time
                                ? FontWeight.bold
                                : FontWeight.normal,
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),

            // ✅ BUTTON
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: loading ? null : () => handleConfirm(dates),
                child: Text(loading ? "Booking..." : "Confirm Booking"),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
