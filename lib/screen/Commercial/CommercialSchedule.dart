// CommercialSchedule.dart
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:rentit/main/DashboardScreen.dart';

// ── Palette (matches commercial flow) ────────────────────────────────────────
const Color kPrimary = Color(0xFF2F3E4D);
const Color kSurface = Color(0xFF3A4D5C);
const Color kText    = Colors.white;
const Color kSubText = Color(0xFFB0BEC5);
const Color kAccent  = Colors.lightBlueAccent;
// ─────────────────────────────────────────────────────────────────────────────

class CommercialSchedule extends StatefulWidget {
  const CommercialSchedule({super.key});

  @override
  State<CommercialSchedule> createState() => _CommercialScheduleState();
}

class _CommercialScheduleState extends State<CommercialSchedule> {
  static const String _apiBase = "http://10.128.3.103:5000";

  // ── State ──────────────────────────────────────────────────────────────────
  String  _availability = "";
  String  _startTime    = "";
  String  _endTime      = "";
  bool    _allDay       = false;
  bool    _isLoading    = false;
  bool    _dataLoading  = true;

  late final List<String> _timeOptions;

  // ── Lifecycle ──────────────────────────────────────────────────────────────
  @override
  void initState() {
    super.initState();
    _timeOptions = _generateTimeOptions();
    _loadExistingData();
  }

  // ── Time Helpers ───────────────────────────────────────────────────────────
  List<String> _generateTimeOptions() {
    final List<String> options = [];
    for (int i = 0; i < 48; i++) {
      final hour          = i ~/ 2;
      final minutes       = i % 2 == 0 ? "00" : "30";
      final suffix        = hour >= 12 ? "PM" : "AM";
      final formattedHour = hour % 12 == 0 ? 12 : hour % 12;
      options.add(
        "${formattedHour.toString().padLeft(2, '0')}:$minutes $suffix",
      );
    }
    return options;
  }

  /// "02:30 PM" → "14:30"
  String _convertTo24(String time) {
    if (time.isEmpty) return "";
    final parts  = time.split(" ");
    final hm     = parts[0].split(":");
    int    h     = int.parse(hm[0]);
    final  m     = hm[1];
    final  suffix = parts[1];
    if (suffix == "PM" && h != 12) h += 12;
    if (suffix == "AM" && h == 12) h = 0;
    return "${h.toString().padLeft(2, '0')}:$m";
  }

  /// "14:30" → "02:30 PM"
  String _convertTo12(String time24) {
    if (time24.isEmpty) return "";
    final parts  = time24.split(":");
    int    hour  = int.parse(parts[0]);
    final  minute = parts[1];
    final  suffix = hour >= 12 ? "PM" : "AM";
    hour = hour % 12;
    if (hour == 0) hour = 12;
    return "${hour.toString().padLeft(2, '0')}:$minute $suffix";
  }

  bool _isEndGreater(String start, String end) =>
      _convertTo24(end).compareTo(_convertTo24(start)) > 0;

  List<String> _getFilteredEndTimes() {
    if (_startTime.isEmpty) return _timeOptions;
    return _timeOptions
        .where((t) =>
            _convertTo24(t).compareTo(_convertTo24(_startTime)) > 0)
        .toList();
  }

  // ── Load Existing Data ─────────────────────────────────────────────────────
  Future<void> _loadExistingData() async {
    try {
      final prefs        = await SharedPreferences.getInstance();
      final commercialId = prefs.getInt("commercialId");
      final token        = prefs.getString("token");

      if (commercialId == null || token == null) {
        if (mounted) setState(() => _dataLoading = false);
        return;
      }

      final res = await http.get(
        Uri.parse("$_apiBase/commercial/$commercialId"),
        headers: {
          "Authorization": "Bearer $token",
          "Content-Type": "application/json",
        },
      );

      debugPrint("📦 SCHEDULE RESPONSE => ${res.body}");

      if (!mounted) return;
      if (res.statusCode != 200) {
        setState(() => _dataLoading = false);
        return;
      }

      final data = jsonDecode(res.body);

      setState(() {
        // ── Availability day
        final days = data["availabilityDay"];
        if (days is List && days.isNotEmpty) {
          _availability = days.first.toString();
        }

        // ── All day toggle
        _allDay = data["availableAllDay"] ?? false;

        // ── Times — stored as 24h in API, convert to 12h for UI
        final rawStart = data["startTime"]?.toString() ?? "";
        final rawEnd   = data["endTime"]?.toString()   ?? "";

        if (rawStart.isNotEmpty) {
          final converted = _convertTo12(rawStart);
          if (_timeOptions.contains(converted)) {
            _startTime = converted;
          }
        }

        if (rawEnd.isNotEmpty) {
          final converted = _convertTo12(rawEnd);
          if (_timeOptions.contains(converted)) {
            _endTime = converted;
          }
        }

        _dataLoading = false;
      });
    } catch (e) {
      debugPrint("❌ Schedule load error: $e");
      if (mounted) setState(() => _dataLoading = false);
    }
  }

  // ── Save ───────────────────────────────────────────────────────────────────
  Future<void> _saveSchedule() async {
    // Validation
    if (!_allDay) {
      if (_startTime.isEmpty || _endTime.isEmpty) {
        _showSnack("Please select start and end time.");
        return;
      }
      if (!_isEndGreater(_startTime, _endTime)) {
        _showSnack("End time must be greater than start time.");
        return;
      }
    }

    try {
      setState(() => _isLoading = true);

      final prefs        = await SharedPreferences.getInstance();
      final commercialId = prefs.getInt("commercialId");
      final token        = prefs.getString("token");

      if (commercialId == null) {
        _showSnack("Commercial ID missing.");
        return;
      }
      if (token == null) {
        _showSnack("Session expired. Please login again.");
        return;
      }

      final payload = {
        "availabilityDay": _availability.isEmpty ? [] : [_availability],
        "startTime":       _allDay ? null : _convertTo24(_startTime),
        "endTime":         _allDay ? null : _convertTo24(_endTime),
        "availableAllDay": _allDay,
      };

      debugPrint("📤 SCHEDULE PAYLOAD => ${jsonEncode(payload)}");

      final res = await http.put(
        Uri.parse("$_apiBase/commercial/$commercialId/availability"),
        headers: {
          "Authorization": "Bearer $token",
          "Content-Type": "application/json",
        },
        body: jsonEncode(payload),
      );

      debugPrint("STATUS => ${res.statusCode}");
      debugPrint("BODY   => ${res.body}");

      if (!mounted) return;

      if (res.statusCode == 200) {
        _showSnack("Saved successfully!");
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const DashboardPage()),
        );
      } else {
        final body = jsonDecode(res.body);
        _showSnack(
          body["message"]?.toString() ?? "Failed to save schedule.",
        );
      }
    } catch (e) {
      debugPrint("❌ Save schedule error: $e");
      if (mounted) _showSnack("Network error. Check your connection.");
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // ── Snackbar ───────────────────────────────────────────────────────────────
  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: kSurface),
    );
  }

  // ── Styled Widgets ─────────────────────────────────────────────────────────
  Widget _buildAvailabilityOption(String label, String subtitle) {
    final active = _availability == label;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _availability = label),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          margin: const EdgeInsets.symmetric(horizontal: 4),
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(
            color: active ? kAccent : kSurface,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: active ? kAccent : Colors.transparent,
            ),
          ),
          child: Column(
            children: [
              Text(
                label,
                style: TextStyle(
                  color: active ? kPrimary : kText,
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                style: TextStyle(
                  color: active ? kPrimary.withOpacity(0.7) : kSubText,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTimeDropdown({
    required String label,
    required String value,
    required List<String> items,
    required ValueChanged<String?>? onChanged,
  }) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: kSubText,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          DropdownButtonFormField<String>(
            value: items.contains(value) ? value : null,
            isExpanded: true,
            dropdownColor: kSurface,
            style: const TextStyle(color: kText),
            icon: const Icon(
              Icons.keyboard_arrow_down,
              color: kSubText,
            ),
            decoration: InputDecoration(
              filled: true,
              fillColor: kSurface,
              hintText: "Select",
              hintStyle: const TextStyle(color: kSubText),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide.none,
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: const BorderSide(color: kAccent),
              ),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 14,
              ),
            ),
            items: items
                .map((t) => DropdownMenuItem(
                      value: t,
                      child: Text(t, style: const TextStyle(color: kText)),
                    ))
                .toList(),
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }

  // ── Build ──────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kPrimary,
      appBar: AppBar(
        backgroundColor: kPrimary,
        elevation: 0,
        iconTheme: const IconThemeData(color: kText),
        title: const Text(
          "Availability Schedule",
          style: TextStyle(color: kText, fontWeight: FontWeight.bold),
        ),
      ),
      body: _dataLoading
          ? const Center(
              child: CircularProgressIndicator(color: kAccent),
            )
          : Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ── Availability Options ───────────────────────────────────
                  const Text(
                    "Availability",
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: kText,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      _buildAvailabilityOption("Everyday", "Mon–Sun"),
                      _buildAvailabilityOption("Weekday",  "Mon–Fri"),
                      _buildAvailabilityOption("Weekend",  "Sat–Sun"),
                    ],
                  ),

                  const SizedBox(height: 28),

                  // ── Time Schedule ─────────────────────────────────────────
                  const Text(
                    "Select Time Schedule",
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: kText,
                    ),
                  ),
                  const SizedBox(height: 12),

                  Row(
                    children: [
                      _buildTimeDropdown(
                        label: "Start Time",
                        value: _startTime,
                        items: _timeOptions,
                        onChanged: _allDay
                            ? null
                            : (v) => setState(() {
                                  _startTime = v ?? "";
                                  _endTime   = ""; // reset end when start changes
                                }),
                      ),
                      const SizedBox(width: 12),
                      _buildTimeDropdown(
                        label: "End Time",
                        value: _endTime,
                        items: _getFilteredEndTimes(),
                        onChanged: _allDay
                            ? null
                            : (v) => setState(() => _endTime = v ?? ""),
                      ),
                    ],
                  ),

                  const SizedBox(height: 16),

                  // ── All Day Toggle ────────────────────────────────────────
                  Container(
                    decoration: BoxDecoration(
                      color: kSurface,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: CheckboxListTile(
                      contentPadding:
                          const EdgeInsets.symmetric(horizontal: 12),
                      value: _allDay,
                      title: const Text(
                        "Available All Day",
                        style: TextStyle(color: kText, fontSize: 14),
                      ),
                      checkColor: kPrimary,
                      activeColor: kAccent,
                      side: const BorderSide(color: kSubText),
                      onChanged: (v) {
                        setState(() {
                          _allDay    = v ?? false;
                          _startTime = "";
                          _endTime   = "";
                        });
                      },
                    ),
                  ),

                  const Spacer(),

                  // ── Submit ────────────────────────────────────────────────
                  SizedBox(
                    width: double.infinity,
                    height: 55,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: kAccent,
                        foregroundColor: kPrimary,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      onPressed: _isLoading ? null : _saveSchedule,
                      child: _isLoading
                          ? const SizedBox(
                              height: 22,
                              width: 22,
                              child: CircularProgressIndicator(
                                color: kPrimary,
                                strokeWidth: 2.5,
                              ),
                            )
                          : const Text(
                              "Save & Continue",
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                    ),
                  ),

                  const SizedBox(height: 16),
                ],
              ),
            ),
    );
  }
}