// PGSchedule.dart

import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:rentit/feature/like/repo/like_repo.dart';
import 'package:rentit/main/rental_home.dart';
import 'package:shared_preferences/shared_preferences.dart';

// ─────────────────────────────────────────────
// API Config
// ─────────────────────────────────────────────
class _ApiConfig {
  static const String baseUrl = "https://rentit-18-05.onrender.com";
  static const String property = '$baseUrl/property';
}

// ─────────────────────────────────────────────
// Screen
// ─────────────────────────────────────────────
class PGScheduleForm extends StatefulWidget {
  const PGScheduleForm({super.key});

  @override
  State<PGScheduleForm> createState() => _PGScheduleFormState();
}

class _PGScheduleFormState extends State<PGScheduleForm> {
  // ── State ──
  String availability = '';
  String startTime = '';
  String endTime = '';
  bool allDay = false;
  bool isLoading = false;

  // ── Colors ──
  static const Color _primary = Color(0xFF00897B);
  static const Color _red = Color(0xFFE53935);

  // ── Time Options ──
  late final List<String> timeOptions;

  // ─────────────────────────────────────────────
  // Lifecycle
  // ─────────────────────────────────────────────
  @override
  void initState() {
    super.initState();
    timeOptions = _generateTimeOptions();
    _loadExistingData();
  }

  // ─────────────────────────────────────────────
  // Time Helpers
  // ─────────────────────────────────────────────

  /// Generates 30-minute interval time slots: 12:00 AM → 11:30 PM
  List<String> _generateTimeOptions() {
    final List<String> options = [];
    for (int i = 0; i < 48; i++) {
      final int hour = i ~/ 2;
      final String minutes = i % 2 == 0 ? '00' : '30';
      final String suffix = hour >= 12 ? 'PM' : 'AM';
      final int formattedHour = hour % 12 == 0 ? 12 : hour % 12;
      options.add(
        '${formattedHour.toString().padLeft(2, '0')}:$minutes $suffix',
      );
    }
    return options;
  }

  /// Converts "02:30 PM" → "14:30"
  String _convertTo24(String time) {
    if (time.isEmpty) return '';
    final parts = time.split(' ');
    final hm = parts[0].split(':');
    int h = int.parse(hm[0]);
    final String m = hm[1];
    final String suffix = parts[1];
    if (suffix == 'PM' && h != 12) h += 12;
    if (suffix == 'AM' && h == 12) h = 0;
    return '${h.toString().padLeft(2, '0')}:$m';
  }

  /// Converts "14:30" → "02:30 PM"
  String _convertTo12(String time24) {
    if (time24.isEmpty) return '';
    try {
      final parts = time24.split(':');
      int h = int.parse(parts[0]);
      final String m = parts[1].length >= 2 ? parts[1].substring(0, 2) : parts[1];
      final String suffix = h >= 12 ? 'PM' : 'AM';
      final int formattedHour = h % 12 == 0 ? 12 : h % 12;
      return '${formattedHour.toString().padLeft(2, '0')}:$m $suffix';
    } catch (_) {
      return '';
    }
  }

  /// Returns only end-time options that are after the selected start time
  List<String> _getFilteredEndTimes() {
    if (startTime.isEmpty) return timeOptions;
    return timeOptions
        .where((t) => _convertTo24(t).compareTo(_convertTo24(startTime)) > 0)
        .toList();
  }

  bool _isEndGreaterThanStart() {
    if (startTime.isEmpty || endTime.isEmpty) return false;
    return _convertTo24(endTime).compareTo(_convertTo24(startTime)) > 0;
  }
// ─────────────────────────────────────────────
// Load Existing Data
// ─────────────────────────────────────────────
// ─────────────────────────────────────────────
// Load Existing Data (Edit Mode)
// ─────────────────────────────────────────────
Future<void> _loadExistingData() async {
  try {
    final prefs = await SharedPreferences.getInstance();
    final int? propertyId = prefs.getInt('propertyId');
    final String? token = prefs.getString('token');

    debugPrint('SCHEDULE LOAD PROPERTY ID 👉 $propertyId');

    if (propertyId == null) return;
    if (token == null || token.isEmpty) return;

    final response = await http.get(
      Uri.parse('${_ApiConfig.property}/$propertyId'),
      headers: {
        'Authorization': 'Bearer $token',
        'Content-Type': 'application/json',
      },
    );

    debugPrint('SCHEDULE GET STATUS 👉 ${response.statusCode}');
    debugPrint('SCHEDULE GET BODY 👉 ${response.body}');

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);

      if (!mounted) return;

      setState(() {
        // ✅ Availability Day
        final availabilityDay = data['availabilityDay'];
        if (availabilityDay is List && availabilityDay.isNotEmpty) {
          availability = availabilityDay.first.toString();
        } else if (availabilityDay is String &&
            availabilityDay.isNotEmpty) {
          availability = availabilityDay;
        }

        // ✅ Available All Day
        allDay = data['availableAllDay'] ?? false;

        // ✅ Start Time
        final rawStart = data['startTime'];
        if (rawStart != null &&
            rawStart.toString().trim().isNotEmpty) {
          startTime = _convertTo12(rawStart.toString());
        } else {
          startTime = '';
        }

        // ✅ End Time
        final rawEnd = data['endTime'];
        if (rawEnd != null &&
            rawEnd.toString().trim().isNotEmpty) {
          endTime = _convertTo12(rawEnd.toString());
        } else {
          endTime = '';
        }

        // ✅ If All Day → Clear time dropdowns
        if (allDay) {
          startTime = '';
          endTime = '';
        }
      });

      debugPrint('✅ Loaded Availability: $availability');
      debugPrint('✅ Loaded All Day: $allDay');
      debugPrint('✅ Loaded Start Time: $startTime');
      debugPrint('✅ Loaded End Time: $endTime');
    }
  } catch (e) {
    debugPrint('❌ LOAD SCHEDULE ERROR 👉 $e');
  }
}
// ─────────────────────────────────────────────
// Save Schedule
// ─────────────────────────────────────────────
Future<void> _saveSchedule() async {
  // Validation
  if (availability.isEmpty) {
    _showSnackBar('Select availability');
    return;
  }

  if (!allDay) {
    if (startTime.isEmpty || endTime.isEmpty) {
      _showSnackBar('Select start and end time');
      return;
    }

    if (!_isEndGreaterThanStart()) {
      _showSnackBar('End time must be greater than start time');
      return;
    }
  }

  if (!mounted) return;
  setState(() => isLoading = true);

  try {
    final prefs = await SharedPreferences.getInstance();
    final int? propertyId = prefs.getInt('propertyId');
    final String? token = prefs.getString('token');

    if (propertyId == null) {
      setState(() => isLoading = false);
      _showSnackBar('Property ID missing');
      return;
    }

    if (token == null || token.isEmpty) {
      setState(() => isLoading = false);
      _showSnackBar('Token missing');
      return;
    }

    final Map<String, dynamic> payload = {
      'availabilityDay': availability.isEmpty ? [] : [availability],
      'startTime': allDay ? null : _convertTo24(startTime),
      'endTime': allDay ? null : _convertTo24(endTime),
      'availableAllDay': allDay,
    };

    debugPrint('SCHEDULE PAYLOAD 👉 ${jsonEncode(payload)}');

    // ✅ PATCH schedule endpoint
    final response = await http.patch(
  Uri.parse('$baseUrl/property/$propertyId/schedule'),
      headers: {
        'Authorization': 'Bearer $token',
        'Content-Type': 'application/json',
      },
      body: jsonEncode(payload),
    );

    debugPrint('SAVE STATUS 👉 ${response.statusCode}');
    debugPrint('SAVE BODY 👉 ${response.body}');

    if (!mounted) return;
    setState(() => isLoading = false);

    if (response.statusCode == 200) {
      _showSnackBar('Schedule saved successfully', success: true);

      await Future.delayed(const Duration(milliseconds: 600));

      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => const RentHomeScreen(),
        ),
      );
    } else {
      String message = 'Error ${response.statusCode}';

      try {
        final error = jsonDecode(response.body);
        if (error['message'] != null) {
          if (error['message'] is List) {
            message = (error['message'] as List).join(', ');
          } else {
            message = error['message'].toString();
          }
        }
      } catch (_) {}

      _showSnackBar(message);
    }
  } catch (e) {
    if (!mounted) return;
    setState(() => isLoading = false);
    debugPrint('SAVE SCHEDULE ERROR 👉 $e');
    _showSnackBar('Something went wrong');
  }
}
  // ─────────────────────────────────────────────
  // Snack Bar
  // ─────────────────────────────────────────────
  void _showSnackBar(String message, {bool success = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: success ? _primary : _red,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  // ─────────────────────────────────────────────
  // Widget Helpers
  // ─────────────────────────────────────────────
  Widget _buildAvailabilityOption(String label, String sub) {
    final bool active = availability == label;
    return GestureDetector(
      onTap: () => setState(() => availability = label),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.all(12),
        width: 100,
        decoration: BoxDecoration(
          color: active ? _primary : Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: _primary),
        ),
        child: Column(
          children: [
            Text(
              label,
              style: TextStyle(
                color: active ? Colors.white : _primary,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              sub,
              style: TextStyle(
                color: active ? Colors.white70 : _primary,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ─────────────────────────────────────────────
  // Build
  // ─────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Availability'),
        backgroundColor: _primary,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      backgroundColor: const Color(0xFFF5F7F9),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Availability ──
            const Text(
              'Availability',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                _buildAvailabilityOption('Everyday', 'Mon-Sun'),
                _buildAvailabilityOption('Weekday', 'Mon-Fri'),
                _buildAvailabilityOption('Weekend', 'Sat, Sun'),
              ],
            ),

            const SizedBox(height: 25),

            // ── Time Schedule ──
            const Text(
              'Select Time Schedule',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),

            Row(
              children: [
                // Start Time
                Expanded(
                  child: DropdownButtonFormField<String>(
                    value: startTime.isEmpty ? null : startTime,
                    decoration: const InputDecoration(
                      labelText: 'Start Time..',
                      border: OutlineInputBorder(),
                      contentPadding:
                          EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    ),
                    items: timeOptions
                        .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                        .toList(),
                    onChanged: allDay
                        ? null
                        : (v) {
                            setState(() {
                              startTime = v ?? '';
                              endTime = ''; // reset end time on start change
                            });
                          },
                  ),
                ),
                const SizedBox(width: 10),
                // End Time
                Expanded(
                  child: DropdownButtonFormField<String>(
                    value: endTime.isEmpty ? null : endTime,
                    decoration: const InputDecoration(
                      labelText: 'End Time',
                      border: OutlineInputBorder(),
                      contentPadding:
                          EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    ),
                    items: _getFilteredEndTimes()
                        .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                        .toList(),
                    onChanged: allDay
                        ? null
                        : (v) => setState(() => endTime = v ?? ''),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 10),

            // ── All Day Checkbox ──
            Row(
              children: [
                Checkbox(
                  value: allDay,
                  activeColor: _primary,
                  onChanged: (v) {
                    setState(() {
                      allDay = v ?? false;
                      startTime = '';
                      endTime = '';
                    });
                  },
                ),
                const Text(
                  'Available All Day',
                  style: TextStyle(fontSize: 15),
                ),
              ],
            ),

            const Spacer(),

            // ── Save Button ──
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: isLoading ? null : _saveSchedule,
                style: ElevatedButton.styleFrom(
                  backgroundColor: _primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  elevation: 2,
                ),
                child: isLoading
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text(
                        'Save And Continue',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.5,
                        ),
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}