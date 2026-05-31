// visit_scheduler_screen.dart
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:rentit/main/MyActivityScreen.dart';
import 'package:rentit/notification/notification_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class VisitSchedulerScreen extends ConsumerStatefulWidget {
  final int    propertyId;
  final String propertyType;
  final int?   visitId;      // non-null → reschedule mode (PATCH)
  final String? initialTime; // "HH:mm" 24-hour from API
  final String? initialDate; // "YYYY-MM-DD"

  const VisitSchedulerScreen({
    super.key,
    required this.propertyId,
    required this.propertyType,
    this.visitId,
    this.initialTime,
    this.initialDate,
  });

  @override
  ConsumerState<VisitSchedulerScreen> createState() =>
      _VisitSchedulerScreenState();
}

class _VisitSchedulerScreenState
    extends ConsumerState<VisitSchedulerScreen> {

  // ── Config ─────────────────────────────────────────────────────────────────
  static const String _kBase = "https://rentit-18-05.onrender.com";

  // ── UI State ───────────────────────────────────────────────────────────────
  int     activeIndex  = 0;
  String? selectedTime;
  bool    loading      = false;

  // ── Availability from API ──────────────────────────────────────────────────
  String?  fetchedStartTime;
  String?  fetchedEndTime;
  bool     fetchedAllDay = false;
  DateTime? availableFrom;

  // Guard: pre-select time only once
  bool _timePreselected = false;

  // ── Lifecycle ──────────────────────────────────────────────────────────────

  @override
  void initState() {
    super.initState();
    _fetchAvailability();
  }

  // ── API: Fetch property availability ──────────────────────────────────────

  Future<void> _fetchAvailability() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('token');
      final type  = widget.propertyType.toLowerCase().trim();

      final String endpoint;
      if (type.contains('flatmate')) {
        endpoint = '$_kBase/flatmate/${widget.propertyId}';
      } else if (type.contains('commercial')) {
        endpoint = '$_kBase/commercial/${widget.propertyId}';
      } else if (type.contains('apartment')) {
        endpoint = '$_kBase/apartment/${widget.propertyId}';
      } else {
        endpoint = '$_kBase/property/${widget.propertyId}';
      }

      debugPrint('📌 PROPERTY TYPE  : ${widget.propertyType}');
      debugPrint('📌 FETCH ENDPOINT : $endpoint');

      final res = await http.get(
        Uri.parse(endpoint),
        headers: {
          if (token != null) 'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      );

      debugPrint('📌 STATUS CODE    : ${res.statusCode}');

      DateTime fromDate  = DateTime.now();
      String?  startTime;
      String?  endTime;
      bool     allDay    = false;
      String?  propName;

      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;

        try {
          final raw = data['availableFrom'];
          if (raw != null && raw.toString().isNotEmpty) {
            fromDate = DateTime.parse(raw.toString());
          }
        } catch (_) {}

        startTime = data['startTime']?.toString();
        endTime   = data['endTime']?.toString();
        allDay    = data['availableAllDay'] == true;
        propName  = data['propertyName']?.toString();
      }

      if (!mounted) return;

      setState(() {
        availableFrom    = fromDate;
        fetchedStartTime = startTime;
        fetchedEndTime   = endTime;
        fetchedAllDay    = allDay;
        _cachedPropertyName = propName;
      });

      _preSelectInitialDate();
      _scheduleTimePreselection();
    } catch (e) {
      debugPrint('❌ _fetchAvailability error: $e');
      if (!mounted) return;
      setState(() {
        availableFrom    = DateTime.now();
        fetchedStartTime = null;
        fetchedEndTime   = null;
        fetchedAllDay    = false;
      });
      _preSelectInitialDate();
      _scheduleTimePreselection();
    }
  }

  // ── Property name cache (used for notification body) ──────────────────────
  String? _cachedPropertyName;

  String get _displayPropertyName =>
      _cachedPropertyName?.isNotEmpty == true
          ? _cachedPropertyName!
          : widget.propertyType;

  // ── Pre-select initial date chip ───────────────────────────────────────────

  void _preSelectInitialDate() {
    if (widget.initialDate == null || availableFrom == null || !mounted) return;

    try {
      final target = DateTime.parse(widget.initialDate!).toLocal();
      final dates  = _getDates();

      final idx = dates.indexWhere((d) =>
          d.year == target.year &&
          d.month == target.month &&
          d.day == target.day);

      if (idx >= 0) {
        setState(() => activeIndex = idx);
        debugPrint('✅ Pre-selected date index: $idx → ${dates[idx]}');
      } else {
        debugPrint('⚠️  Initial date not in range — defaulting to index 0');
      }
    } catch (e) {
      debugPrint('❌ _preSelectInitialDate error: $e');
    }
  }

  // ── Pre-select initial time slot ───────────────────────────────────────────

  void _scheduleTimePreselection() {
    if (widget.initialTime == null || _timePreselected) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _timePreselected) return;
      _timePreselected = true;

      try {
        final t24   = _convertTo24(widget.initialTime!);
        final parts = t24.split(':');
        if (parts.length != 2) return;

        final h = int.tryParse(parts[0]);
        final m = int.tryParse(parts[1]);
        if (h == null || m == null) return;

        final formatted = TimeOfDay(hour: h, minute: m).format(context);
        debugPrint('⏰ Looking for slot: "$formatted"');

        final slots = _generateTimeSlots();
        if (slots.contains(formatted)) {
          setState(() => selectedTime = formatted);
          debugPrint('✅ Pre-selected time: $formatted');
        } else {
          debugPrint('⚠️  Slot "$formatted" not found in list');
        }
      } catch (e) {
        debugPrint('❌ _scheduleTimePreselection error: $e');
      }
    });
  }

  // ── Date helpers ───────────────────────────────────────────────────────────

  List<DateTime> _getDates() {
    final today = DateTime.now();
    final from  = availableFrom ?? today;
    final start = today.isAfter(from) ? today : from;
    return List.generate(15, (i) => start.add(Duration(days: i)));
  }

  // ── Time-slot generation ───────────────────────────────────────────────────

  List<String> _generateTimeSlots() {
    if (fetchedAllDay) {
      return [
        for (int h = 0; h < 24; h++)
          for (int m = 0; m < 60; m += 30)
            TimeOfDay(hour: h, minute: m).format(context),
      ];
    }

    if (fetchedStartTime == null || fetchedEndTime == null) {
      return [
        for (int h = 7; h <= 22; h++)
          for (int m = 0; m < 60; m += 30)
            TimeOfDay(hour: h, minute: m).format(context),
      ];
    }

    final start24 = _convertTo24(fetchedStartTime!);
    final end24   = _convertTo24(fetchedEndTime!);

    int toMinutes(String t) {
      final p = t.split(':');
      return int.parse(p[0]) * 60 + int.parse(p[1]);
    }

    final startMin = toMinutes(start24);
    final endMin   = toMinutes(end24);
    final slots    = <String>[];

    for (int min = startMin; min < endMin; min += 30) {
      slots.add(TimeOfDay(hour: min ~/ 60, minute: min % 60).format(context));
    }

    debugPrint('✅ Generated ${slots.length} time slots');
    return slots;
  }

  // ── Conversion helpers ─────────────────────────────────────────────────────

  String _convertTo24(String time) {
    try {
      time = time.trim().replaceAll(RegExp(r'\s+'), ' ');

      if (!time.toUpperCase().contains('AM') &&
          !time.toUpperCase().contains('PM')) {
        final parts = time.split(':');
        if (parts.length >= 2) {
          final h = int.parse(parts[0]);
          final m = parts[1].padLeft(2, '0');
          return '${h.toString().padLeft(2, '0')}:$m';
        }
      }

      final parts = time.split(' ');
      if (parts.length != 2) throw FormatException('Bad format: $time');

      final hm     = parts[0].split(':');
      if (hm.length != 2) throw FormatException('Bad hm: $time');

      int    hour   = int.parse(hm[0]);
      final  minute = hm[1];
      final  period = parts[1].toUpperCase();

      if (period == 'PM' && hour != 12) hour += 12;
      if (period == 'AM' && hour == 12) hour  = 0;

      return '${hour.toString().padLeft(2, '0')}:$minute';
    } catch (e) {
      debugPrint('❌ _convertTo24("$time") error: $e');
      return '00:00';
    }
  }

  bool _isPastTime(String slotTime, DateTime selectedDate) {
    try {
      final t24  = _convertTo24(slotTime);
      final date = '${selectedDate.year}-'
          '${selectedDate.month.toString().padLeft(2, '0')}-'
          '${selectedDate.day.toString().padLeft(2, '0')}';
      final dt = DateTime.parse('${date}T$t24');
      return dt.isBefore(DateTime.now());
    } catch (_) {
      return false;
    }
  }

  // ── Human-readable date string for the notification body ──────────────────
  String _humanDate(DateTime d) {
    return '${_weekdayLabel(d.weekday)}, '
        '${d.day.toString().padLeft(2, '0')} '
        '${_monthLabel(d.month)} '
        '${d.year}';
  }

  // ── Confirm / Submit ───────────────────────────────────────────────────────

  Future<void> _handleConfirm(List<DateTime> dates) async {
    if (selectedTime == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a time slot ⚠️')),
      );
      return;
    }

    setState(() => loading = true);

    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('token');
      if (token == null) throw Exception('User not logged in');

      final date    = dates[activeIndex];
      final dateStr = '${date.year}-'
          '${date.month.toString().padLeft(2, '0')}-'
          '${date.day.toString().padLeft(2, '0')}';
      final time24  = _convertTo24(selectedTime!);

      debugPrint('📤 Date    : $dateStr');
      debugPrint('📤 Time    : $time24');
      debugPrint('📤 VisitId : ${widget.visitId}');

      late http.Response res;

      if (widget.visitId != null) {
        // ── RESCHEDULE: PATCH /visit/:id/reschedule ────────────────
        debugPrint('🔁 Sending PATCH /visit/${widget.visitId}/reschedule');

        res = await http.patch(
          Uri.parse('$_kBase/visit/${widget.visitId}/reschedule'),
          headers: {
            'Content-Type':  'application/json',
            'Authorization': 'Bearer $token',
          },
          body: jsonEncode({'date': dateStr, 'time': time24}),
        );
      } else {
        // ── NEW BOOKING: POST /visit ───────────────────────────────
        debugPrint('📅 Sending POST /visit');

        res = await http.post(
          Uri.parse('$_kBase/visit'),
          headers: {
            'Content-Type':  'application/json',
            'Authorization': 'Bearer $token',
          },
          body: jsonEncode({
            'propertyId':   widget.propertyId,
            'date':         dateStr,
            'time':         time24,
            'propertyType': widget.propertyType,
          }),
        );
      }

      debugPrint('📥 Status : ${res.statusCode}');
      debugPrint('📥 Body   : ${res.body}');

      if (res.statusCode == 200 || res.statusCode == 201) {
        if (!mounted) return;

        // ── Extract visitId from response if available ─────────────
        int? newVisitId = widget.visitId;
        try {
          final body = jsonDecode(res.body) as Map<String, dynamic>;
          newVisitId ??= body['id'] as int? ?? body['visitId'] as int?;
        } catch (_) {}

        // ── 🔔 CREATE NOTIFICATION ─────────────────────────────────
        final humanDate = _humanDate(date);

        if (widget.visitId != null) {
          await NotificationService.addVisitRescheduledNotification(
            propertyName: _displayPropertyName,
            propertyType: widget.propertyType,
            date:         humanDate,
            time:         selectedTime!,
            propertyId:   widget.propertyId,
            visitId:      newVisitId,
          );
        } else {
          await NotificationService.addVisitBookedNotification(
            propertyName: _displayPropertyName,
            propertyType: widget.propertyType,
            date:         humanDate,
            time:         selectedTime!,
            propertyId:   widget.propertyId,
            visitId:      newVisitId,
          );
        }

        debugPrint('🔔 Notification saved locally');

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              widget.visitId != null
                  ? '✅ Visit rescheduled successfully!'
                  : '✅ Visit booked successfully!',
            ),
            backgroundColor: Colors.green.shade600,
          ),
        );

        // Refresh the visits list in MyActivity
        ref.invalidate(visitProvider);

        Navigator.pop(context, true);
      } else {
        String errMsg = 'Something went wrong. Please try again.';
        try {
          final body = jsonDecode(res.body);
          errMsg = body['message']?.toString() ??
              body['error']?.toString() ??
              errMsg;
        } catch (_) {
          if (res.body.isNotEmpty) errMsg = res.body;
        }
        throw errMsg;
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString()),
          backgroundColor: Colors.red.shade600,
        ),
      );
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    if (availableFrom == null) {
      return Scaffold(
        appBar: AppBar(
          title: Text(
            widget.visitId != null ? 'Reschedule Visit' : 'Schedule Visit',
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          elevation:       0,
          backgroundColor: Colors.white,
          foregroundColor: Colors.black,
        ),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    final dates        = _getDates();
    final slots        = _generateTimeSlots();
    final isReschedule = widget.visitId != null;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: Text(
          isReschedule ? 'Reschedule Visit' : 'Schedule Visit',
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        elevation:       0,
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [

                  // ── Header banner ──────────────────────────────────────
                  Container(
                    width:   double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF1A2B40), Color(0xFF2F4253)],
                        begin:  Alignment.topLeft,
                        end:    Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          isReschedule
                              ? Icons.event_repeat_rounded
                              : Icons.calendar_month_rounded,
                          color: Colors.white70,
                          size:  28,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          isReschedule
                              ? 'Choose a new date & time'
                              : 'Schedule your FREE visit',
                          style: const TextStyle(
                            color:      Colors.white,
                            fontSize:   18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Property type: ${widget.propertyType}',
                          style: const TextStyle(
                              color: Colors.white60, fontSize: 12),
                        ),
                        if (isReschedule) ...[
                          const SizedBox(height: 4),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color:        Colors.orange.withOpacity(0.25),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Text(
                              '📅 Rescheduling existing visit',
                              style: TextStyle(
                                  color: Colors.orangeAccent, fontSize: 11),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),

                  const SizedBox(height: 20),

                  // ── Select Date ────────────────────────────────────────
                  const Text(
                    'Select Date',
                    style: TextStyle(
                      fontSize:   15,
                      fontWeight: FontWeight.w700,
                      color:      Color(0xFF111827),
                    ),
                  ),
                  const SizedBox(height: 10),

                  SizedBox(
                    height: 80,
                    child: ListView.builder(
                      scrollDirection: Axis.horizontal,
                      itemCount:       dates.length,
                      itemBuilder: (_, i) {
                        final d        = dates[i];
                        final isActive = activeIndex == i;

                        return GestureDetector(
                          onTap: () => setState(() {
                            activeIndex      = i;
                            selectedTime     = null;
                            _timePreselected = true;
                          }),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            width:  70,
                            margin: const EdgeInsets.only(right: 10),
                            decoration: BoxDecoration(
                              color: isActive
                                  ? const Color(0xFF1A2B40)
                                  : Colors.grey.shade100,
                              borderRadius: BorderRadius.circular(12),
                              border: isActive
                                  ? null
                                  : Border.all(color: Colors.grey.shade300),
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  '${d.day}',
                                  style: TextStyle(
                                    fontSize:   18,
                                    fontWeight: FontWeight.bold,
                                    color: isActive
                                        ? Colors.white
                                        : Colors.black87,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  _weekdayLabel(d.weekday),
                                  style: TextStyle(
                                    fontSize:   11,
                                    fontWeight: FontWeight.w500,
                                    color: isActive
                                        ? Colors.white70
                                        : Colors.grey.shade600,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  _monthLabel(d.month),
                                  style: TextStyle(
                                    fontSize: 10,
                                    color: isActive
                                        ? Colors.white54
                                        : Colors.grey.shade400,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),

                  const SizedBox(height: 20),

                  // ── Select Time ────────────────────────────────────────
                  Row(
                    children: [
                      const Text(
                        'Select Time',
                        style: TextStyle(
                          fontSize:   15,
                          fontWeight: FontWeight.w700,
                          color:      Color(0xFF111827),
                        ),
                      ),
                      const Spacer(),
                      if (selectedTime != null)
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color:        const Color(0xFFFFF3E0),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: Colors.orange.shade300),
                          ),
                          child: Text(
                            selectedTime!,
                            style: const TextStyle(
                              fontSize:   12,
                              fontWeight: FontWeight.w600,
                              color:      Color(0xFFE65100),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),

                  slots.isEmpty
                      ? Container(
                          width:   double.infinity,
                          padding: const EdgeInsets.all(20),
                          decoration: BoxDecoration(
                            color:        Colors.grey.shade100,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Center(
                            child: Text(
                              'No time slots available for this property.',
                              style: TextStyle(
                                  fontSize: 13, color: Colors.grey),
                            ),
                          ),
                        )
                      : GridView.builder(
                          shrinkWrap: true,
                          physics:    const NeverScrollableScrollPhysics(),
                          itemCount:  slots.length,
                          gridDelegate:
                              const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount:   3,
                            childAspectRatio: 2.5,
                            crossAxisSpacing: 8,
                            mainAxisSpacing:  8,
                          ),
                          itemBuilder: (_, i) {
                            final slotTime   = slots[i];
                            final isPast     = _isPastTime(
                                slotTime, dates[activeIndex]);
                            final isSelected = selectedTime == slotTime;

                            return GestureDetector(
                              onTap: isPast
                                  ? null
                                  : () => setState(
                                      () => selectedTime = slotTime),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 150),
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? Colors.orange.shade50
                                      : isPast
                                          ? Colors.grey.shade200
                                          : Colors.grey.shade100,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: isSelected
                                        ? Colors.orange
                                        : Colors.grey.shade300,
                                    width: isSelected ? 2 : 1,
                                  ),
                                ),
                                child: Center(
                                  child: Text(
                                    slotTime,
                                    style: TextStyle(
                                      fontSize:   12,
                                      fontWeight: isSelected
                                          ? FontWeight.bold
                                          : FontWeight.w500,
                                      color: isSelected
                                          ? Colors.orange.shade800
                                          : isPast
                                              ? Colors.grey.shade400
                                              : Colors.black87,
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),

                  const SizedBox(height: 20),

                  // ── Selected summary card ──────────────────────────────
                  if (selectedTime != null)
                    Container(
                      width:   double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color:        const Color(0xFFF0FAF4),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                            color: const Color(0xFF0A7C66).withOpacity(0.3)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.check_circle_rounded,
                              color: Color(0xFF0A7C66), size: 20),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  isReschedule
                                      ? 'Rescheduling to'
                                      : 'Visit scheduled for',
                                  style: const TextStyle(
                                      fontSize: 11, color: Colors.grey),
                                ),
                                Text(
                                  '${_weekdayLabel(dates[activeIndex].weekday)}, '
                                  '${dates[activeIndex].day} '
                                  '${_monthLabel(dates[activeIndex].month)} '
                                  '${dates[activeIndex].year} '
                                  'at $selectedTime',
                                  style: const TextStyle(
                                    fontSize:   13,
                                    fontWeight: FontWeight.w700,
                                    color:      Color(0xFF0A7C66),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),

                  const SizedBox(height: 100),
                ],
              ),
            ),
          ),

          // ── Confirm button ─────────────────────────────────────────────
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            decoration: BoxDecoration(
              color: Colors.white,
              boxShadow: [
                BoxShadow(
                  color:      Colors.black.withOpacity(0.08),
                  blurRadius: 12,
                  offset:     const Offset(0, -4),
                ),
              ],
            ),
            child: ElevatedButton(
              onPressed: loading ? null : () => _handleConfirm(dates),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF1A2B40),
                foregroundColor: Colors.white,
                padding:         const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
                elevation: 0,
              ),
              child: loading
                  ? const SizedBox(
                      height: 20,
                      width:  20,
                      child:  CircularProgressIndicator(
                          color: Colors.white, strokeWidth: 2),
                    )
                  : Text(
                      isReschedule
                          ? 'Confirm Reschedule'
                          : 'Confirm Booking',
                      style: const TextStyle(
                        fontSize:   15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Label helpers ──────────────────────────────────────────────────────────

  String _weekdayLabel(int weekday) {
    const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return days[(weekday - 1).clamp(0, 6)];
  }

  String _monthLabel(int month) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    return months[(month - 1).clamp(0, 11)];
  }
}