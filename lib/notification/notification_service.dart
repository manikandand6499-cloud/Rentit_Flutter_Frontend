// lib/feature/notification/notification_service.dart
//
// Self-contained notification service built on SharedPreferences.
// No backend changes required.  All screens import this one file.
//
// Usage
// ──────────────────────────────────────────────────────────────
//  Create :  await NotificationService.addVisitBookedNotification(...)
//  Fetch  :  final list = await NotificationService.getAll();
//  Unread :  final n    = await NotificationService.unreadCount();
//  Read   :  await NotificationService.markAsRead(id);
//  All    :  await NotificationService.markAllAsRead();
//  Delete :  await NotificationService.delete(id);
//  Clear  :  await NotificationService.clearAll();

import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

// ─────────────────────────────────────────────────────────────────────────────
//  MODEL
// ─────────────────────────────────────────────────────────────────────────────

enum NotificationCategory { booking, message, offer, system }

class AppNotification {
  final String                id;
  final String                title;
  final String                body;
  final DateTime              createdAt;
  final bool                  isRead;
  final NotificationCategory  category;

  // Extra metadata (optional, used for deep-linking)
  final int?    visitId;
  final int?    propertyId;
  final String? propertyType;

  const AppNotification({
    required this.id,
    required this.title,
    required this.body,
    required this.createdAt,
    required this.isRead,
    required this.category,
    this.visitId,
    this.propertyId,
    this.propertyType,
  });

  // ── Serialisation ──────────────────────────────────────────────────────────

  Map<String, dynamic> toJson() => {
        'id':           id,
        'title':        title,
        'body':         body,
        'createdAt':    createdAt.toIso8601String(),
        'isRead':       isRead,
        'category':     category.name,
        'visitId':      visitId,
        'propertyId':   propertyId,
        'propertyType': propertyType,
      };

  factory AppNotification.fromJson(Map<String, dynamic> j) => AppNotification(
        id:           j['id'] as String,
        title:        j['title'] as String,
        body:         j['body'] as String,
        createdAt:    DateTime.parse(j['createdAt'] as String),
        isRead:       j['isRead'] as bool? ?? false,
        category:     NotificationCategory.values.firstWhere(
          (c) => c.name == j['category'],
          orElse: () => NotificationCategory.system,
        ),
        visitId:      j['visitId'] as int?,
        propertyId:   j['propertyId'] as int?,
        propertyType: j['propertyType'] as String?,
      );

  AppNotification copyWith({bool? isRead}) => AppNotification(
        id:           id,
        title:        title,
        body:         body,
        createdAt:    createdAt,
        isRead:       isRead ?? this.isRead,
        category:     category,
        visitId:      visitId,
        propertyId:   propertyId,
        propertyType: propertyType,
      );
}

// ─────────────────────────────────────────────────────────────────────────────
//  SERVICE
// ─────────────────────────────────────────────────────────────────────────────

class NotificationService {
  NotificationService._();

  static const String _kKey = 'app_notifications_v1';

  // ── Internal helpers ───────────────────────────────────────────────────────

  static Future<List<AppNotification>> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final raw   = prefs.getString(_kKey);
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .map((e) => AppNotification.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  static Future<void> _save(List<AppNotification> items) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kKey, jsonEncode(items.map((e) => e.toJson()).toList()));
  }

  static String _newId() =>
      DateTime.now().millisecondsSinceEpoch.toString();

  // ── Public read API ────────────────────────────────────────────────────────

  /// Returns all notifications sorted newest-first.
  static Future<List<AppNotification>> getAll() async {
    final list = await _load();
    list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return list;
  }

  /// Total unread count.
  static Future<int> unreadCount() async {
    final list = await _load();
    return list.where((n) => !n.isRead).length;
  }

  // ── Public write API ───────────────────────────────────────────────────────

  /// Mark one notification as read.
  static Future<void> markAsRead(String id) async {
    final list    = await _load();
    final updated = list.map((n) => n.id == id ? n.copyWith(isRead: true) : n).toList();
    await _save(updated);
  }

  /// Mark every notification as read.
  static Future<void> markAllAsRead() async {
    final list    = await _load();
    final updated = list.map((n) => n.copyWith(isRead: true)).toList();
    await _save(updated);
  }

  /// Delete a single notification.
  static Future<void> delete(String id) async {
    final list    = await _load();
    final updated = list.where((n) => n.id != id).toList();
    await _save(updated);
  }

  /// Wipe all notifications (useful for debug / logout).
  static Future<void> clearAll() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_kKey);
  }

  // ── Convenience creators ───────────────────────────────────────────────────

  /// Called by VisitSchedulerScreen after a successful POST /visit.
  static Future<AppNotification> addVisitBookedNotification({
    required String propertyName,
    required String propertyType,
    required String date,   // "Mon, 02 Jun 2025"
    required String time,   // "4:00 PM"
    required int    propertyId,
    int?            visitId,
  }) async {
    final n = AppNotification(
      id:           _newId(),
      title:        '🎉 Visit Booked!',
      body:         'Your visit to $propertyName ($propertyType) is scheduled '
                    'for $date at $time.',
      createdAt:    DateTime.now(),
      isRead:       false,
      category:     NotificationCategory.booking,
      visitId:      visitId,
      propertyId:   propertyId,
      propertyType: propertyType,
    );
    final list = await _load();
    list.insert(0, n);
    await _save(list);
    return n;
  }

  /// Called by VisitSchedulerScreen after a successful PATCH /visit/:id/reschedule.
  static Future<AppNotification> addVisitRescheduledNotification({
    required String propertyName,
    required String propertyType,
    required String date,
    required String time,
    required int    propertyId,
    int?            visitId,
  }) async {
    final n = AppNotification(
      id:           _newId(),
      title:        '📅 Visit Rescheduled',
      body:         'Your visit to $propertyName ($propertyType) has been '
                    'rescheduled to $date at $time.',
      createdAt:    DateTime.now(),
      isRead:       false,
      category:     NotificationCategory.booking,
      visitId:      visitId,
      propertyId:   propertyId,
      propertyType: propertyType,
    );
    final list = await _load();
    list.insert(0, n);
    await _save(list);
    return n;
  }

  /// Generic helper — add any custom notification.
  static Future<AppNotification> add({
    required String                title,
    required String                body,
    NotificationCategory           category = NotificationCategory.system,
    int?                           visitId,
    int?                           propertyId,
    String?                        propertyType,
  }) async {
    final n = AppNotification(
      id:           _newId(),
      title:        title,
      body:         body,
      createdAt:    DateTime.now(),
      isRead:       false,
      category:     category,
      visitId:      visitId,
      propertyId:   propertyId,
      propertyType: propertyType,
    );
    final list = await _load();
    list.insert(0, n);
    await _save(list);
    return n;
  }
}