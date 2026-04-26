import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import 'package:rentit/feature/visit/VisitProvider.dart';
import 'package:rentit/main/chatscreen.dart';

class EnquiriesScreen extends ConsumerStatefulWidget {
  const EnquiriesScreen({super.key});

  @override
  ConsumerState<EnquiriesScreen> createState() => _EnquiriesScreenState();
}

class _EnquiriesScreenState extends ConsumerState<EnquiriesScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  // ── Chat list state ──────────────────────────────────────────────────────
  List<Map<String, dynamic>> chats = [];
  bool chatLoading = true;
  int? userId;

  final String baseUrl = "https://rentit-vp5s.onrender.com";
  final Map<String, String> headers = {"Content-Type": "application/json"};

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _initChats();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }


  // ── Chat helpers ─────────────────────────────────────────────────────────
  Future<void> _initChats() async {
    final id = await _getUserId();
    if (id == null) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text("Please login first")));
      return;
    }
    userId = id;
    await _fetchChatList();
  }

  Future<int?> _getUserId() async {
    final prefs = await SharedPreferences.getInstance();
    final intId = prefs.getInt("userId");
    if (intId != null) return intId;
    final strId = prefs.getString("userId");
    if (strId != null) return int.tryParse(strId);
    return null;
  }


  Future<void> _fetchChatList() async {
    try {
      setState(() => chatLoading = true);
      final res = await http.get(
        Uri.parse("$baseUrl/chat/list?userId=$userId"),
        headers: headers,
        );
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        if (!mounted) return;
        setState(() {
          chats = List<Map<String, dynamic>>.from(data);
          chatLoading = false;
        });
      } else {
        throw Exception("Server error");
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => chatLoading = false);
      debugPrint("❌ Chat fetch error: $e");
    }
  }

  String _formatChatTime(String? time) {
    if (time == null) return "";
    try {
      final dt = DateTime.parse(time).toLocal();
      final now = DateTime.now();
      final diff = now.difference(dt);
      if (diff.inMinutes < 60) return "${diff.inMinutes} min ago";
      if (diff.inHours < 24)
        return "${diff.inHours} hour${diff.inHours > 1 ? 's' : ''} ago";
      return "Yesterday";
    } catch (_) {
      return "";
    }
  }

  int _getOtherUserId(Map chat) =>
      chat["senderId"] == userId ? chat["receiverId"] : chat["senderId"];

  // ── Visit helpers ────────────────────────────────────────────────────────

  Future<void> _call(String number) async {
    final Uri uri = Uri.parse("tel:$number");
    if (await canLaunchUrl(uri)) await launchUrl(uri);
  }

  Color _statusColor(String status) {
    switch (status) {
      case "confirmed":
        return Colors.green;
      case "cancelled":
        return Colors.red;
      case "completed":
        return Colors.grey;
      default:
        return const Color(0xff0A9B82); // teal for scheduled/pending
    }
  }

  // ── Build ────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final visitState = ref.watch(visitProvider);

    return Scaffold(
      backgroundColor: const Color(0xffF4F6F9),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: const [
            Text(
              "Enquiries",
              style: TextStyle(
                color: Colors.black,
                fontWeight: FontWeight.bold,
                fontSize: 20,
              ),
            ),
            Text(
              "Manage your leads and visits",
              style: TextStyle(color: Colors.grey, fontSize: 12),
            ),
          ],
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(52),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: Container(
              height: 42,
              decoration: BoxDecoration(
                color: const Color(0xffF0F0F0),
                borderRadius: BorderRadius.circular(30),
              ),
              child: TabBar(
                controller: _tabController,
                indicator: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(30),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.08),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                indicatorSize: TabBarIndicatorSize.tab,
                labelColor: Colors.black,
                unselectedLabelColor: Colors.grey,
                labelStyle: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
                unselectedLabelStyle: const TextStyle(
                  fontWeight: FontWeight.w400,
                  fontSize: 13,
                ),
                dividerColor: Colors.transparent,
                tabs: const [
                  Tab(text: "Chat"),
                  Tab(text: "Scheduled"),
                ],
              ),
            ),
          ),
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [_buildContactedTab(), _buildScheduledTab(visitState)],
      ),
    );
  }

  // ──────────────────────────── Contacted Tab (Chat List) ──────────────────────────── 

  Widget _buildContactedTab() {
    if (chatLoading) {
      return const Center(
        child: CircularProgressIndicator(color: Color(0xff0A9B82)),
      );
    }

    if (chats.isEmpty) {
      return const Center(
        child: Text("No chats yet", style: TextStyle(color: Colors.grey)),
      );
    }

    return RefreshIndicator(
      onRefresh: _fetchChatList,
      color: const Color(0xff0A9B82),
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(vertical: 8),
        itemCount: chats.length,
        separatorBuilder: (_, __) => const SizedBox(height: 0),
        itemBuilder: (_, i) {
          final chat = chats[i];
          final otherUserId = _getOtherUserId(chat);
          final message = chat["message"] ?? "";
          final timeStr = _formatChatTime(chat["createdAt"]);
          final name = chat["otherUserName"] ?? "User";
          final propertyName = chat["propertyName"] ?? "";
          final area = chat["area"] ?? "";
          final unread = chat["unreadCount"] ?? 0;

          return GestureDetector(
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => ChatScreen(
                    propertyId: chat["propertyId"],
                    ownerId: otherUserId,
                    ownerName: name,
                  ),
                ),
              );
            },
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.04),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Row(
                children: [
                  // Avatar
                  CircleAvatar(
                    radius: 26,
                    backgroundColor: const Color(0xffDFF5F2),
                    child: Text(
                      name.isNotEmpty ? name[0].toUpperCase() : "?",
                      style: const TextStyle(
                        color: Color(0xff0A7C66),
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                  ),

                  const SizedBox(width: 12),

                  // Text content
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Name + time
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              name,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 15,
                                color: Colors.black,
                              ),
                            ),
                            Text(
                              timeStr,
                              style: const TextStyle(
                                fontSize: 12,
                                color: Colors.grey,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        // Message + unread badge
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                message,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13,
                                  color: Colors.grey.shade700,
                                ),
                              ),
                            ),
                            if (unread > 0) ...[
                              const SizedBox(width: 8),
                              Container(
                                padding: const EdgeInsets.all(5),
                                decoration: const BoxDecoration(
                                  color: Color(0xff0A9B82),
                                  shape: BoxShape.circle,
                                ),
                                child: Text(
                                  "$unread",
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                        const SizedBox(height: 3),
                        // Property + area
                        if (propertyName.isNotEmpty)
                          Text(
                            area.isNotEmpty
                                ? "$propertyName • $area"
                                : propertyName,
                            style: const TextStyle(
                              fontSize: 12,
                              color: Colors.grey,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  // ── Scheduled Tab (Visit Cards) ──────────────────────────────────────────

  Widget _buildScheduledTab(AsyncValue visitState) {
    return visitState.when(
      loading: () => const Center(
        child: CircularProgressIndicator(color: Color(0xff0A9B82)),
      ),
      error: (e, _) => Center(
        child: Text("Error: $e", style: const TextStyle(color: Colors.red)),
      ),
      data: (visits) {
        if (visits.isEmpty) {
          return const Center(child: Text("No scheduled visits"));
        }

        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: visits.length,
          itemBuilder: (_, i) {
            final visit = visits[i];
            final property = visit["property"] ?? {};
            final user = visit["user"] ?? {};

            final propertyName = property["propertyName"] ?? "Property";
            final mobile = property["mobileNo"];
            final userName = user["name"] ?? "User";
            final ownerId = property["userId"] ?? 0;

            DateTime? dt;

            final rawDate = visit["visitDateTime"];

            if (rawDate != null) {
              try {
                dt = DateTime.tryParse(rawDate.toString())?.toLocal();
              } catch (_) {}
            }

            // 🔥 FALLBACK (VERY IMPORTANT)
            if (dt == null && visit["date"] != null && visit["time"] != null) {
              try {
                dt = DateTime.parse("${visit["date"]} ${visit["time"]}");
              } catch (_) {}
            }

            final date = dt != null
                ? DateFormat("EEE, dd MMM").format(dt)
                : "-";

            final time = dt != null ? DateFormat("h:mm a").format(dt) : "-";

            final status = visit["status"] ?? "pending";
            final isScheduled = status == "pending" || status == "confirmed";

            return Container(
              margin: const EdgeInsets.only(bottom: 14),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.05),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Header row: avatar + name/property + status badge
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 22,
                        backgroundColor: const Color(0xffDFF5F2),
                        child: Text(
                          userName.isNotEmpty ? userName[0].toUpperCase() : "U",
                          style: const TextStyle(
                            color: Color(0xff0A7C66),
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),

                      const SizedBox(width: 12),

                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              userName,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 15,
                              ),
                            ),
                            Text(
                              propertyName,
                              style: TextStyle(
                                color: Colors.grey.shade600,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),

                      // Status badge
                      if (isScheduled)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xff0A9B82).withOpacity(0.12),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: const Text(
                            "Scheduled",
                            style: TextStyle(
                              color: Color(0xff0A9B82),
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        )
                      else
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: _statusColor(status).withOpacity(0.15),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            status,
                            style: TextStyle(
                              color: _statusColor(status),
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                    ],
                  ),

                  const SizedBox(height: 12),

                  // Date + Time row
                  Row(
                    children: [
                      const Icon(
                        Icons.calendar_today,
                        size: 15,
                        color: Colors.grey,
                      ),
                      const SizedBox(width: 6),
                      Text(date, style: const TextStyle(fontSize: 13)),
                      const SizedBox(width: 20),
                      const Icon(
                        Icons.access_time,
                        size: 15,
                        color: Color(0xff0A9B82),
                      ),
                      const SizedBox(width: 6),
                      Text(time, style: const TextStyle(fontSize: 13)),
                    ],
                  ),

                  const SizedBox(height: 14),

                  // Buttons
                  Row(
                    children: [
                      // Call button
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: mobile != null
                              ? () => _call(mobile)
                              : null,
                          icon: const Icon(
                            Icons.phone,
                            size: 17,
                            color: Colors.black87,
                          ),
                          label: const Text(
                            "Call",
                            style: TextStyle(color: Colors.black87),
                          ),
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(color: Color(0xffDDDDDD)),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                          ),
                        ),
                      ),

                      const SizedBox(width: 10),

                      // Chat button
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => ChatScreen(
                                  propertyId: property["id"],
                                  ownerId: ownerId,
                                  ownerName: userName,
                                ),
                              ),
                            );
                          },
                          icon: const Icon(
                            Icons.chat,
                            size: 17,
                            color: Colors.white,
                          ),
                          label: const Text(
                            "Chat",
                            style: TextStyle(color: Colors.white),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xff0A9B82),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            elevation: 0,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}
