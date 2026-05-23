import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:rentit/screen/nav/pg_owner_navigation_screen.dart';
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

  final String baseUrl = "http://10.128.3.103:5000";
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
        return const Color(0xff0A9B82);
    }
  }

  void _handleBack() {
    if (!mounted) return;
    if (Navigator.canPop(context)) {
      Navigator.pop(context);
    } else {
      // No previous route — replace so the stack stays clean
      Navigator.pushReplacement(
        context,
        PageRouteBuilder(
          pageBuilder: (_, __, ___) =>
              const PgOwnerNavigationScreen(initialIndex: 1),
          // Zero-duration avoids flash / black frame
          transitionDuration: Duration.zero,
          reverseTransitionDuration: Duration.zero,
        ),
      );
    }
  }

  Widget _buildTab(String title, int count) {
    return Tab(
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
          ),

          const SizedBox(width: 6),

          // 🔵 COUNT BADGE
          if (count > 0)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: const Color(0xFF2F4253),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                "$count",
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
        ],
      ),
    );
  }

  // ── Build ────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final visitState = ref.watch(visitProvider);

    return Scaffold(
      backgroundColor: const Color(0xffF5F6FA),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        automaticallyImplyLeading: false,
        toolbarHeight: 64,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                IconButton(
                  icon: const Icon(
                    Icons.arrow_back,
                    size: 24,
                    color: Color(0xFF2F4253),
                  ),
                  onPressed: _handleBack,
                ),
                const Text(
                  "Enquiries",
                  style: TextStyle(
                    color: Colors.black,
                    fontWeight: FontWeight.bold,
                    fontSize: 22,
                  ),
                ),
                // const SizedBox(height: 2),
                // const Text(
                //   "Manage your leads and visits",
                //   style: TextStyle(color: Colors.grey, fontSize: 13),
                // ),
              ],
            ),
          ],
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(56),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Container(
              height: 44,
              decoration: BoxDecoration(
                color: const Color(0xffF0F1F5),
                borderRadius: BorderRadius.circular(10),
              ),
              child: TabBar(
                controller: _tabController,
                indicator: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.10),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                indicatorSize: TabBarIndicatorSize.tab,
                labelColor: Colors.black,
                unselectedLabelColor: Colors.grey,
                dividerColor: Colors.transparent,
                tabs: [
                  _buildTab("Contacted", chats.length),
                  _buildTab(
                    "Scheduled",
                    visitState.maybeWhen(
                      data: (v) => v.length,
                      orElse: () => 0,
                    ),
                  ),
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

  // ──────────────────────────── Contacted Tab ────────────────────────────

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

    // Count active conversations
    final activeCount = chats.where((c) => (c["unreadCount"] ?? 0) > 0).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (activeCount > 0)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 2),
            child: Text(
              "$activeCount active conversation${activeCount > 1 ? 's' : ''}",
              style: const TextStyle(color: Colors.grey, fontSize: 13),
            ),
          ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: _fetchChatList,
            color: const Color(0xff2F4253),
            child: ListView.separated(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 16),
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

                // Build initials (up to 2 chars)
                final parts = name.trim().split(" ");
                final initials = parts.length >= 2
                    ? "${parts[0][0]}${parts[1][0]}".toUpperCase()
                    : name.isNotEmpty
                    ? name[0].toUpperCase()
                    : "?";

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
                    margin: const EdgeInsets.symmetric(vertical: 5),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 14,
                    ),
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
                        // Avatar with initials
                        Container(
                          width: 48,
                          height: 48,
                          decoration: const BoxDecoration(
                            color: Color.fromARGB(255, 206, 228, 247),
                            shape: BoxShape.circle,
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            initials,
                            style: const TextStyle(
                              color: Color(0xff2F4253),
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                            ),
                          ),
                        ),

                        const SizedBox(width: 12),

                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Name + time row
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    name,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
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

                              const SizedBox(height: 3),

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
                                        color: Colors.grey.shade600,
                                      ),
                                    ),
                                  ),
                                  if (unread > 0) ...[
                                    const SizedBox(width: 8),
                                    Container(
                                      width: 22,
                                      height: 22,
                                      decoration: const BoxDecoration(
                                        color: Color(0xff1A1A2E),
                                        shape: BoxShape.circle,
                                      ),
                                      alignment: Alignment.center,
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

                              const SizedBox(height: 4),

                              // Property • Area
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
          ),
        ),
      ],
    );
  }

  // ── Scheduled Tab ────────────────────────────────────────────────────────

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

            // Initials
            final parts = userName.trim().split(" ");
            final initials = parts.length >= 2
                ? "${parts[0][0]}${parts[1][0]}".toUpperCase()
                : userName.isNotEmpty
                ? userName[0].toUpperCase()
                : "U";

            return Container(
              margin: const EdgeInsets.only(bottom: 14),
              padding: const EdgeInsets.all(16),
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
                  // Header row
                  Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: const BoxDecoration(
                          color: Color.fromARGB(255, 206, 228, 247),
                          shape: BoxShape.circle,
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          initials,
                          style: const TextStyle(
                            color: Color(0xff2F4253),
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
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
                                fontSize: 16,
                                color: Colors.black,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              propertyName,
                              style: TextStyle(
                                color: Colors.grey.shade600,
                                fontSize: 14,
                              ),
                            ),
                          ],
                        ),
                      ),
                      // Status badge
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: isScheduled
                              ? const Color.fromARGB(255, 206, 228, 247)
                              : _statusColor(status).withOpacity(0.12),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          isScheduled ? "Scheduled" : status,
                          style: TextStyle(
                            color: isScheduled
                                ? const Color(0xff2F4253)
                                : _statusColor(status),
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 14),

                  SizedBox(
                    width: double.infinity,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF3F4F6),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: const Color(0xFFE5E7EB)),
                      ),
                      child: Row(
                        children: [
                          // 📅 LEFT SIDE (Date)
                          Row(
                            children: [
                              Icon(
                                Icons.calendar_today_outlined,
                                size: 16,
                                color: Colors.grey.shade700,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                date,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.grey.shade800,
                                ),
                              ),
                            ],
                          ),

                          const Spacer(), // ✅ pushes divider to center
                          // 🔸 PERFECT CENTER DIVIDER
                          Container(
                            height: 20,
                            width: 1,
                            color: Colors.grey.shade400,
                          ),

                          const Spacer(), // ✅ pushes time to right
                          // ⏰ RIGHT SIDE (Time)
                          Row(
                            children: [
                              Icon(
                                Icons.access_time,
                                size: 16,
                                color: Colors.grey.shade700,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                time,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.grey.shade800,
                                ),
                              ),
                            ],
                          ),
                          const Spacer(), // ✅ pushes time to right
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 12),

                  // Call + Chat buttons
                  Row(
                    children: [
                      // Call button
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: mobile != null
                              ? () => _call(mobile)
                              : null,
                          icon: const Icon(
                            Icons.phone_outlined,
                            size: 17,
                            color: Colors.black87,
                          ),
                          label: const Text(
                            "Call",
                            style: TextStyle(
                              color: Colors.black87,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          style: OutlinedButton.styleFrom(
                            side: const BorderSide(color: Color(0xffE0E0E0)),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 13),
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
                            Icons.chat_bubble_outline,
                            size: 17,
                            color: Colors.white,
                          ),
                          label: const Text(
                            "Chat",
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xff1A1A2E),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 13),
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
