// ApartmentSchedule.dart

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:rentit/main/DashboardScreen.dart';

class ApartmentScheduleForm extends StatefulWidget {
  const ApartmentScheduleForm({super.key});

  @override
  State<ApartmentScheduleForm> createState() =>
      _ApartmentScheduleFormState();
}

class _ApartmentScheduleFormState
    extends State<ApartmentScheduleForm> {
  // =====================================================
  // STATE
  // =====================================================

  String selectedAvailability = '';

  String startTime = '';

  String endTime = '';

  bool availableAllDay = false;

  // =====================================================
  // CONFIG
  // =====================================================

  final Color primaryColor =
      const Color(0xFF00897B);

  final String apiBase =
      'http://10.128.3.103:5000';

  late final List<String> timeOptions;

  // =====================================================
  // INIT
  // =====================================================

@override
void initState() {
  super.initState();
  timeOptions = generateTimeOptions();
  loadExistingData();
}
  // =====================================================
  // TIME GENERATOR
  // =====================================================

  List<String> generateTimeOptions() {
    List<String> options = [];

    for (int i = 0; i < 48; i++) {
      int hour = i ~/ 2;

      String minute =
          i % 2 == 0 ? '00' : '30';

      String suffix =
          hour >= 12 ? 'PM' : 'AM';

      int displayHour =
          hour % 12 == 0 ? 12 : hour % 12;

      options.add(
        '${displayHour.toString().padLeft(2, '0')}:$minute $suffix',
      );
    }

    return options;
  }

  // =====================================================
  // 12H → 24H
  // =====================================================

  String convertTo24Hour(String time) {
    if (time.isEmpty) return '';

    final parts = time.split(' ');

    final hourMinute =
        parts[0].split(':');

    int hour = int.parse(hourMinute[0]);

    final minute = hourMinute[1];

    final suffix = parts[1];

    if (suffix == 'PM' && hour != 12) {
      hour += 12;
    }

    if (suffix == 'AM' && hour == 12) {
      hour = 0;
    }

    return '${hour.toString().padLeft(2, '0')}:$minute';
  }

  // =====================================================
  // VALIDATION
  // =====================================================

  bool isEndTimeValid() {
    return convertTo24Hour(endTime)
            .compareTo(
          convertTo24Hour(startTime),
        ) >
        0;
  }

  List<String> filteredEndTimes() {
    if (startTime.isEmpty) {
      return timeOptions;
    }

    return timeOptions.where((time) {
      return convertTo24Hour(time)
              .compareTo(
            convertTo24Hour(startTime),
          ) >
          0;
    }).toList();
  }

  // =====================================================
  // SAVE API
  // =====================================================

  Future<void> saveAvailability() async {
    try {
      // VALIDATION

      if (selectedAvailability.isEmpty) {
        showSnack(
          'Please select availability',
        );

        return;
      }

      if (!availableAllDay) {
        if (startTime.isEmpty ||
            endTime.isEmpty) {
          showSnack(
            'Please select start and end time',
          );

          return;
        }

        if (!isEndTimeValid()) {
          showSnack(
            'End time must be greater than start time',
          );

          return;
        }
      }

      // LOCAL STORAGE

      final prefs =
          await SharedPreferences.getInstance();

      final propertyId =
          prefs.getInt('propertyId');

      final token =
          prefs.getString('token');

      if (propertyId == null) {
        showSnack('Property ID missing');

        return;
      }

      if (token == null) {
        showSnack('Token missing');

        return;
      }

      // PAYLOAD

      final payload = {
        'availabilityDay': [
          selectedAvailability,
        ],

        'startTime': availableAllDay
            ? null
            : convertTo24Hour(startTime),

        'endTime': availableAllDay
            ? null
            : convertTo24Hour(endTime),

        'availableAllDay':
            availableAllDay,
      };

      // API CALL

      final response = await http.put(
        Uri.parse(
          '$apiBase/apartment/$propertyId/availability',
        ),

        headers: {
          'Content-Type':
              'application/json',

          'Authorization':
              'Bearer $token',
        },

        body: jsonEncode(payload),
      );

      // SUCCESS

if (response.statusCode == 200) {
  if (!mounted) return;

  showSnack('Availability Saved');

  Navigator.pushReplacement(
    context,
    MaterialPageRoute(
      builder: (_) => const DashboardPage(),
    ),
  );
  return;
}

      // ERROR

      final data =
          jsonDecode(response.body);

      showSnack(
        data['message'] ??
            'Something went wrong',
      );
    } catch (e) {
      showSnack(e.toString());
    }
  }

// ✅ Add this method inside _ApartmentScheduleFormState

Future<void> loadExistingData() async {
  try {
    final prefs = await SharedPreferences.getInstance();

    // ✅ Apartment ID
    final int? apartmentId = prefs.getInt("apartmentId");

    // ✅ Token
    final String? token =
        prefs.getString("accessToken") ??
        prefs.getString("access_token") ??
        prefs.getString("token");

    if (apartmentId == null) {
      debugPrint("❌ apartmentId not found");
      return;
    }

    if (token == null || token.isEmpty) {
      debugPrint("❌ token not found");
      return;
    }

    final response = await http.get(
      Uri.parse("$apiBase/apartment/$apartmentId"),
      headers: {
        "Authorization": "Bearer $token",
        "Content-Type": "application/json",
      },
    );

    print("📦 SCHEDULE STATUS: ${response.statusCode}");
    print("📦 SCHEDULE BODY: ${response.body}");

    if (response.statusCode == 200) {
      final Map<String, dynamic> data =
          jsonDecode(response.body);

      if (!mounted) return;

      // ✅ Availability Day
      String availability = "";
      if (data["availabilityDay"] is List &&
          (data["availabilityDay"] as List).isNotEmpty) {
        availability =
            data["availabilityDay"][0].toString();
      }

      // Convert API values to UI labels
      switch (availability.toLowerCase()) {
        case "everyday":
          availability = "Everyday";
          break;
        case "weekday":
          availability = "Weekday";
          break;
        case "weekend":
          availability = "Weekend";
          break;
      }

      // ✅ Convert 24-hour time to 12-hour time
      String convertTo12Hour(String? time) {
        if (time == null || time.isEmpty) return "";

        // Handle HH:mm:ss or HH:mm
        final parts = time.split(":");
        int hour = int.parse(parts[0]);
        String minute = parts[1];

        final suffix = hour >= 12 ? "PM" : "AM";
        int displayHour =
            hour % 12 == 0 ? 12 : hour % 12;

        return "${displayHour.toString().padLeft(2, '0')}:$minute $suffix";
      }

      setState(() {
        selectedAvailability = availability;

        availableAllDay =
            data["availableAllDay"] == true;

        startTime = availableAllDay
            ? ""
            : convertTo12Hour(
                data["startTime"]?.toString(),
              );

        endTime = availableAllDay
            ? ""
            : convertTo12Hour(
                data["endTime"]?.toString(),
              );
      });

      print("✅ Schedule data loaded successfully");
    } else {
      debugPrint(
        "❌ Failed to load schedule: ${response.statusCode}",
      );
      debugPrint(response.body);
    }
  } catch (e) {
    debugPrint("❌ loadExistingData() error: $e");
  }
}
  // =====================================================
  // SNACKBAR
  // =====================================================

void showSnack(String message) {
  if (!mounted) return;

  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(message),
    ),
  );
}

  // =====================================================
  // UI
  // =====================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,

      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.white,

        centerTitle: true,

        title: const Text(
          'Availability Schedule',
          style: TextStyle(
            color: Colors.black,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),

      body: SafeArea(
        child: Padding(
          padding:
              const EdgeInsets.all(16),

          child: Column(
            crossAxisAlignment:
                CrossAxisAlignment.start,

            children: [
              // TITLE

              const Text(
                'Select Availability',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight:
                      FontWeight.bold,
                ),
              ),

              const SizedBox(height: 15),

              // OPTIONS

              Row(
                mainAxisAlignment:
                    MainAxisAlignment
                        .spaceBetween,

                children: [
                  availabilityCard(
                    title: 'Everyday',
                    subtitle: 'Mon - Sun',
                  ),

                  availabilityCard(
                    title: 'Weekday',
                    subtitle: 'Mon - Fri',
                  ),

                  availabilityCard(
                    title: 'Weekend',
                    subtitle: 'Sat - Sun',
                  ),
                ],
              ),

              const SizedBox(height: 30),

              // TIME

              const Text(
                'Select Time',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight:
                      FontWeight.bold,
                ),
              ),

              const SizedBox(height: 15),

              Row(
                children: [
                  Expanded(
                    child:
                        DropdownButtonFormField<
                            String>(
                      value: startTime
                              .isEmpty
                          ? null
                          : startTime,

                      decoration:
                          inputDecoration(
                        'Start Time',
                      ),

                      items: timeOptions
                          .map(
                            (time) =>
                                DropdownMenuItem(
                              value: time,
                              child:
                                  Text(time),
                            ),
                          )
                          .toList(),

                      onChanged:
                          availableAllDay
                              ? null
                              : (value) {
                                  setState(
                                    () {
                                      startTime =
                                          value!;

                                      endTime =
                                          '';
                                    },
                                  );
                                },
                    ),
                  ),

                  const SizedBox(width: 15),

                  Expanded(
                    child:
                        DropdownButtonFormField<
                            String>(
                      value:
                          endTime.isEmpty
                              ? null
                              : endTime,

                      decoration:
                          inputDecoration(
                        'End Time',
                      ),

                      items:
                          filteredEndTimes()
                              .map(
                                (
                                  time,
                                ) =>
                                    DropdownMenuItem(
                                  value:
                                      time,
                                  child:
                                      Text(
                                    time,
                                  ),
                                ),
                              )
                              .toList(),

                      onChanged:
                          availableAllDay
                              ? null
                              : (value) {
                                  setState(
                                    () {
                                      endTime =
                                          value!;
                                    },
                                  );
                                },
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 10),

              // ALL DAY

              Row(
                children: [
                  Checkbox(
                    value:
                        availableAllDay,

                    activeColor:
                        primaryColor,

                    onChanged: (
                      value,
                    ) {
                      setState(() {
                        availableAllDay =
                            value!;

                        startTime = '';

                        endTime = '';
                      });
                    },
                  ),

                  const Text(
                    'Available All Day',
                  ),
                ],
              ),

              const Spacer(),

              // BUTTON

              SizedBox(
                width: double.infinity,

                height: 55,

                child: ElevatedButton(
                  onPressed:
                      saveAvailability,

                  style:
                      ElevatedButton.styleFrom(
                    backgroundColor:
                        primaryColor,

                    shape:
                        RoundedRectangleBorder(
                      borderRadius:
                          BorderRadius.circular(
                        12,
                      ),
                    ),
                  ),

                  child: const Text(
                    'Save And Continue',

                    style: TextStyle(
                      fontSize: 17,
                      fontWeight:
                          FontWeight.bold,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // =====================================================
  // OPTION CARD
  // =====================================================

  Widget availabilityCard({
    required String title,
    required String subtitle,
  }) {
    final bool isSelected =
        selectedAvailability == title;

    return GestureDetector(
      onTap: () {
        setState(() {
          selectedAvailability =
              title;
        });
      },

      child: Container(
        width: 100,

        padding:
            const EdgeInsets.symmetric(
          vertical: 14,
        ),

        decoration: BoxDecoration(
          color: isSelected
              ? primaryColor
              : Colors.white,

          borderRadius:
              BorderRadius.circular(12),

          border: Border.all(
            color: primaryColor,
          ),
        ),

        child: Column(
          children: [
            Text(
              title,

              style: TextStyle(
                color: isSelected
                    ? Colors.white
                    : primaryColor,

                fontWeight:
                    FontWeight.bold,
              ),
            ),

            const SizedBox(height: 4),

            Text(
              subtitle,

              style: TextStyle(
                fontSize: 12,

                color: isSelected
                    ? Colors.white70
                    : primaryColor,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // =====================================================
  // INPUT
  // =====================================================

  InputDecoration inputDecoration(
    String label,
  ) {
    return InputDecoration(
      labelText: label,

      border: OutlineInputBorder(
        borderRadius:
            BorderRadius.circular(12),
      ),

      focusedBorder:
          OutlineInputBorder(
        borderRadius:
            BorderRadius.circular(12),

        borderSide: BorderSide(
          color: primaryColor,
        ),
      ),
    );
  }
}