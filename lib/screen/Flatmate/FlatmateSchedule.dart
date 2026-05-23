// lib/screen/Flatmate/FlatmateSchedule.dart

import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:rentit/main/rental_home.dart';
import 'package:shared_preferences/shared_preferences.dart';

// ─────────────────────────────────────────────
// API Config
// ─────────────────────────────────────────────
class _ApiConfig {
  static const String baseUrl = 'http://10.128.3.103:5000';
  static const String flatmate = '$baseUrl/flatmate';
}

// ─────────────────────────────────────────────
// Screen
// ─────────────────────────────────────────────
class FlatmateScheduleForm extends StatefulWidget {
  const FlatmateScheduleForm({super.key});

  @override
  State<FlatmateScheduleForm> createState() => _FlatmateScheduleFormState();
}

class _FlatmateScheduleFormState extends State<FlatmateScheduleForm> {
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
  Future<void> _loadExistingData() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final int? flatmateId = prefs.getInt('flatmateId');
      final String? token = prefs.getString('token');

      debugPrint('SCHEDULE LOAD ID 👉 $flatmateId');

      if (flatmateId == null) return;
      if (token == null || token.isEmpty) return;

      final response = await http.get(
        Uri.parse('${_ApiConfig.flatmate}/$flatmateId'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      );

      debugPrint('SCHEDULE STATUS 👉 ${response.statusCode}');
      debugPrint('SCHEDULE BODY 👉 ${response.body}');

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);

        if (!mounted) return;

        setState(() {
          // Availability
          final days = data['availabilityDay'];
          if (days is List && days.isNotEmpty) {
            availability = days.first.toString();
          }

          // All day
          allDay = data['availableAllDay'] ?? false;

          // Start time
          if (data['startTime'] != null &&
              data['startTime'].toString().isNotEmpty) {
            startTime = _convertTo12(data['startTime'].toString());
          }

          // End time
          if (data['endTime'] != null &&
              data['endTime'].toString().isNotEmpty) {
            endTime = _convertTo12(data['endTime'].toString());
          }
        });
      }
    } catch (e) {
      debugPrint('_loadExistingData error 👉 $e');
    }
  }

  // ─────────────────────────────────────────────
  // Save Schedule
  // ─────────────────────────────────────────────
  Future<void> _saveSchedule() async {
    // ── Validation ──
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
      final int? flatmateId = prefs.getInt('flatmateId');
      final String? token = prefs.getString('token');

      if (flatmateId == null) {
        setState(() => isLoading = false);
        _showSnackBar('Flatmate ID missing');
        return;
      }

      final Map<String, dynamic> payload = {
        'availabilityDay': availability.isEmpty ? [] : [availability],
        'startTime': allDay ? null : _convertTo24(startTime),
        'endTime': allDay ? null : _convertTo24(endTime),
        'availableAllDay': allDay,
      };

      debugPrint('SCHEDULE PAYLOAD 👉 $payload');

      final response = await http.patch(
        Uri.parse('${_ApiConfig.flatmate}/$flatmateId'),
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
        _showSnackBar('Saved Successfully', success: true);

        await Future.delayed(const Duration(milliseconds: 600));

        if (!mounted) return;
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const RentHomeScreen()),
        );
      } else {
        _showSnackBar('Error ${response.statusCode}');
        debugPrint('API ERROR 👉 ${response.body}');
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => isLoading = false);
      debugPrint('_saveSchedule error 👉 $e');
      _showSnackBar(e.toString());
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
                      labelText: 'Start Time',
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