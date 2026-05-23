// DashboardScreen.dart
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:rentit/pg_page/pg_post/PostpertyNavscreen.dart';
import 'package:rentit/screen/nav/pg_owner_navigation_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String _kApiBase = "http://10.128.3.103:5000";

// ── Palette ───────────────────────────────────────────────────────────────────
const Color _kGreen      = Color(0xFF2F4253);
const Color _kGreenLight = Color(0xFFF0FAF4);
const Color _kBg         = Color(0xFFF5F6F8);
const Color _kBorder     = Color(0xFFE5E7EB);
const Color _kText       = Color(0xFF1A1A2E);
const Color _kText2      = Color(0xFF4B5563);
const Color _kText3      = Color(0xFF9CA3AF);

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  bool _loading = true;
  String _userName = "";
  int _totalViews = 0;
  int _newEnquiries = 0;
  int _activeChats = 0;
  int _unreadTotal = 0;
  int _activeListings = 0;
  List<Map<String, dynamic>> _recentEnquiries = [];

  String _listingsDelta = "";
  String _enquiriesDelta = "";
  String _viewsDelta = "";
  String _chatsDelta = "";

  @override
  void initState() {
    super.initState();
    _loadAll();
  }

  Future<void> _loadAll() async {
    setState(() => _loading = true);
    try {
      await Future.wait([
        _loadUserName(),
        _loadProperties(),
        _loadViews(),
        _loadChats(),
      ]);
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _loadUserName() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() => _userName = prefs.getString("userName") ?? "there");
  }

  // ── Load all listing types and compute active count ────────────────────────
  Future<void> _loadProperties() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString("token");
      final userId = prefs.getInt("userId");

      final headers = {
        "Authorization": "Bearer $token",
        "Content-Type": "application/json",
      };

      List<Map<String, dynamic>> allListings = [];

      // ── PG ──────────────────────────────────────────────────────────────
      try {
        final res = await http.get(
          Uri.parse("$_kApiBase/property/my"),
          headers: headers,
        );
        if (res.statusCode == 200) {
          final List data = jsonDecode(res.body);
          final items = List<Map<String, dynamic>>.from(data);
          for (final item in items) {
            item['_listingType'] = 'pg';
          }
          allListings.addAll(items);
        }
      } catch (e) {
        debugPrint("PG fetch error: $e");
      }

      // ── Commercial ──────────────────────────────────────────────────────
      try {
        final res = await http.get(
          Uri.parse("$_kApiBase/commercial"),
          headers: headers,
        );
        if (res.statusCode == 200) {
          final List data = jsonDecode(res.body);
          final items = List<Map<String, dynamic>>.from(data);
          for (final item in items) {
            item['_listingType'] = 'commercial';
          }
          allListings.addAll(items);
        }
      } catch (e) {
        debugPrint("Commercial fetch error: $e");
      }

      // ── Apartment ───────────────────────────────────────────────────────
      try {
        final res = await http.get(
          Uri.parse("$_kApiBase/apartment/my"),
          headers: headers,
        );
        if (res.statusCode == 200) {
          final List data = jsonDecode(res.body);
          final items = List<Map<String, dynamic>>.from(data);
          for (final item in items) {
            item['_listingType'] = 'apartment';
          }
          allListings.addAll(items);
        }
      } catch (e) {
        debugPrint("Apartment fetch error: $e");
      }

      // ── Flatmate ────────────────────────────────────────────────────────
      try {
        final res = await http.get(
          Uri.parse("$_kApiBase/flatmate/all"),
          headers: headers,
        );
        if (res.statusCode == 200) {
          final List data = jsonDecode(res.body);
          final myFlatmates = List<Map<String, dynamic>>.from(data)
              .where((item) => item["userId"] == userId)
              .toList();
          for (final item in myFlatmates) {
            item['_listingType'] = 'flatmate';
          }
          allListings.addAll(myFlatmates);
        }
      } catch (e) {
        debugPrint("Flatmate fetch error: $e");
      }

      if (!mounted) return;

      // ── Active count: mirrors ListingScreen.activeProperties exactly ────
      final active = allListings.where((p) {
        final listingType = (p['_listingType'] ?? '').toString();
        if (listingType == 'flatmate') return true;
        return p["isDraft"] == false && (p["currentStep"] ?? 0) == 7;
      }).length;

      // ── This-week delta ─────────────────────────────────────────────────
      final now = DateTime.now();
      final thisWeek = allListings.where((p) {
        final t = DateTime.tryParse(p["createdAt"] ?? "");
        return t != null && now.difference(t).inDays <= 7;
      }).length;

      setState(() {
        _activeListings = active;
        _listingsDelta = thisWeek > 0 ? "+$thisWeek this week" : "No change";
      });
    } catch (e) {
      debugPrint("Properties error: $e");
    }
  }

  Future<void> _loadViews() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString("token");
      final res = await http.get(
        Uri.parse("$_kApiBase/views/count"),
        headers: {"Authorization": "Bearer $token"},
      );
      if (!mounted) return;
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        final count = data["count"] ?? 0;
        final pct = data["changePercent"];
        setState(() {
          _totalViews = count;
          _viewsDelta = pct != null ? "+$pct%" : "+0%";
        });
      }
    } catch (e) {
      debugPrint("Views error: $e");
    }
  }

  Future<void> _loadChats() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final userId =
          prefs.getInt("userId") ??
          int.tryParse(prefs.getString("userId") ?? "") ??
          0;
      final res = await http.get(
        Uri.parse("$_kApiBase/chat/list?userId=$userId"),
        headers: {"Content-Type": "application/json"},
      );
      if (!mounted) return;
      if (res.statusCode == 200) {
        final List data = jsonDecode(res.body);
        final chats = List<Map<String, dynamic>>.from(data);
        chats.sort((a, b) {
          final at =
              DateTime.tryParse(a["createdAt"] ?? "") ?? DateTime(2000);
          final bt =
              DateTime.tryParse(b["createdAt"] ?? "") ?? DateTime(2000);
          return bt.compareTo(at);
        });
        final now = DateTime.now();
        final last30 = chats.where((c) {
          final t = DateTime.tryParse(c["createdAt"] ?? "");
          return t != null && now.difference(t).inDays <= 30;
        }).length;
        final last7 = chats.where((c) {
          final t = DateTime.tryParse(c["createdAt"] ?? "");
          return t != null && now.difference(t).inDays <= 7;
        }).length;
        final totalUnread = chats.fold<int>(
          0,
          (s, c) => s + ((c["unreadCount"] as int?) ?? 0),
        );
        final today = chats.where((c) {
          final t = DateTime.tryParse(c["createdAt"] ?? "");
          return t != null && now.difference(t).inDays == 0;
        }).length;
        setState(() {
          _newEnquiries = last30;
          _activeChats = last7;
          _unreadTotal = totalUnread;
          _recentEnquiries = chats.take(3).toList();
          _enquiriesDelta = today > 0 ? "+$today today" : "No new today";
          _chatsDelta = totalUnread > 0 ? "$totalUnread unread" : "All read";
        });
      }
    } catch (e) {
      debugPrint("Chats error: $e");
    }
  }

  // ── Helpers ───────────────────────────────────────────────────────────────
  String _formatTime(String? iso) {
    if (iso == null) return "";
    try {
      final dt = DateTime.parse(iso).toLocal();
      final diff = DateTime.now().difference(dt);
      if (diff.inMinutes < 1) return "Just now";
      if (diff.inMinutes < 60) return "${diff.inMinutes} min ago";
      if (diff.inHours < 24) {
        return "${diff.inHours} hr${diff.inHours > 1 ? 's' : ''} ago";
      }
      if (diff.inDays == 1) return "Yesterday";
      return "${diff.inDays} days ago";
    } catch (_) {
      return "";
    }
  }

  String _initials(String name) {
    final parts = name.trim().split(" ");
    if (parts.length >= 2) {
      return "${parts[0][0]}${parts[1][0]}".toUpperCase();
    }
    return name.isNotEmpty ? name[0].toUpperCase() : "?";
  }

  void _handleBack() {
    if (!mounted) return;
    if (Navigator.canPop(context)) {
      Navigator.pop(context);
    } else {
      Navigator.pushReplacement(
        context,
        PageRouteBuilder(
          pageBuilder: (_, __, ___) => const PgOwnerNavigationScreen(),
          transitionDuration: Duration.zero,
          reverseTransitionDuration: Duration.zero,
        ),
      );
    }
  }

  // ── Build ─────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _kBg,
      appBar: _buildAppBar(),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: _kGreen))
          : RefreshIndicator(
              onRefresh: _loadAll,
              color: _kGreen,
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 20, 16, 32),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildWelcome(),
                          const SizedBox(height: 20),
                          _buildStatsGrid(),
                          const SizedBox(height: 24),
                          _buildRecentEnquiries(),
                          const SizedBox(height: 24),
                          _buildQuickActions(),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  // ── AppBar ────────────────────────────────────────────────────────────────
  PreferredSizeWidget _buildAppBar() {
    return AppBar(
      backgroundColor: Colors.white,
      elevation: 0,
      centerTitle: false,
      automaticallyImplyLeading: false,
      leading: IconButton(
        icon: const Icon(
          Icons.arrow_back,
          size: 24,
          color: Color(0xFF2F4253),
        ),
        onPressed: _handleBack,
      ),
      title: const Text(
        "Dashboard",
        style: TextStyle(
          fontSize: 22,
          fontWeight: FontWeight.w600,
          color: _kText,
        ),
      ),
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(1),
        child: Container(height: 1, color: _kBorder),
      ),
    );
  }

  // ── Welcome ───────────────────────────────────────────────────────────────
  Widget _buildWelcome() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          "Welcome back, $_userName!",
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: _kText,
          ),
        ),
        const SizedBox(height: 3),
        const Text(
          "Here's what's happening with your properties today",
          style: TextStyle(fontSize: 12, color: _kText3),
        ),
      ],
    );
  }

  // ── Stats Grid ────────────────────────────────────────────────────────────
  Widget _buildStatsGrid() {
    return Column(
      children: [
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _statCard(
                  icon: Icons.home_outlined,
                  iconColor: _kGreen,
                  iconBg: _kGreenLight,
                  value: _activeListings.toString(),
                  label: "Active Listings",
                  delta: _listingsDelta.isNotEmpty
                      ? _listingsDelta
                      : "+0 this week",
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _statCard(
                  icon: Icons.chat_bubble_outline,
                  iconColor: const Color(0xFF2F4253),
                  iconBg: const Color(0xFFF5F3FF),
                  value: _newEnquiries.toString(),
                  label: "New Enquiries",
                  delta: _enquiriesDelta.isNotEmpty
                      ? _enquiriesDelta
                      : "+0 today",
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: _statCard(
                  icon: Icons.remove_red_eye_outlined,
                  iconColor: const Color(0xFF2F4253),
                  iconBg: const Color(0xFFE0F2FE),
                  value: _totalViews.toString(),
                  label: "Total Views",
                  delta: _viewsDelta.isNotEmpty ? _viewsDelta : "+0%",
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _statCard(
                  icon: Icons.people_outline,
                  iconColor: const Color(0xFF2F4253),
                  iconBg: const Color(0xFFFFFBEB),
                  value: _activeChats.toString(),
                  label: "Active Chats",
                  delta: _chatsDelta.isNotEmpty ? _chatsDelta : "0 unread",
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _statCard({
    required IconData icon,
    required Color iconColor,
    required Color iconBg,
    required String value,
    required String label,
    required String delta,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _kBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(30),
            ),
            child: Icon(icon, color: iconColor, size: 18),
          ),
          const SizedBox(height: 10),
          Text(
            value,
            style: const TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: Color(0xFF1C1C1C),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 11,
              color: Color(0xFF6B7280),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            delta,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: Color(0xFF2F4253),
            ),
          ),
        ],
      ),
    );
  }

  // ── Recent Enquiries ──────────────────────────────────────────────────────
  Widget _buildRecentEnquiries() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Text(
              "Recent Enquiries",
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 15,
                color: _kText,
              ),
            ),
            GestureDetector(
              onTap: () => Navigator.pushReplacement(
                context,
                PageRouteBuilder(
                  pageBuilder: (_, __, ___) =>
                      const PgOwnerNavigationScreen(initialIndex: 3),
                  transitionDuration: Duration.zero,
                  reverseTransitionDuration: Duration.zero,
                ),
              ),
              child: const Text(
                "View all",
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: _kGreen,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _recentEnquiries.isEmpty
            ? Container(
                padding: const EdgeInsets.symmetric(vertical: 28),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: _kBorder),
                ),
                child: const Text(
                  "No enquiries yet",
                  style: TextStyle(color: _kText3, fontSize: 13),
                ),
              )
            : Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: _kBorder),
                ),
                child: Column(
                  children: _recentEnquiries.asMap().entries.map((entry) {
                    final i = entry.key;
                    final chat = entry.value;
                    final name =
                        (chat["otherUserName"] ?? "User") as String;
                    final property =
                        (chat["propertyName"] ?? "") as String;
                    final area = (chat["area"] ?? "") as String;
                    final time =
                        _formatTime(chat["createdAt"] as String?);
                    final initials = _initials(name);
                    final isLast = i == _recentEnquiries.length - 1;

                    return Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 13,
                          ),
                          child: Row(
                            children: [
                              CircleAvatar(
                                radius: 21,
                                backgroundColor: const Color(0xFFE7F6F4),
                                child: Text(
                                  initials,
                                  style: const TextStyle(
                                    color: Color(0xFF2F4253),
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      name,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                        fontSize: 13.5,
                                        color: _kText,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      area.isNotEmpty
                                          ? "$property • $area"
                                          : property,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: _kText3,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                time,
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: _kText3,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (!isLast)
                          Divider(
                            height: 1,
                            color: Colors.grey.shade100,
                            indent: 14,
                            endIndent: 14,
                          ),
                      ],
                    );
                  }).toList(),
                ),
              ),
      ],
    );
  }

  // ── Quick Actions ─────────────────────────────────────────────────────────
  Widget _buildQuickActions() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          "Quick Actions",
          style: TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 15,
            color: _kText,
          ),
        ),
        const SizedBox(height: 12),
        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: _kBorder),
          ),
          child: Column(
            children: [
              _quickTile(
                iconBg: _kGreen,
                icon: Icons.add,
                title: "Add New PG",
                subtitle: "List a new property",
                showDivider: true,
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const PostPropertyScreen(),
                  ),
                ),
              ),
              _quickTile(
                iconBg: const Color(0xFFF59E0B),
                icon: Icons.rocket_launch_outlined,
                title: "Boost Listing",
                subtitle: "Get more visibility",
                showDivider: true,
                onTap: () {},
              ),
              _quickTile(
                iconBg: const Color(0xFFEF4444),
                icon: Icons.message_outlined,
                title: "View Messages",
                subtitle: _unreadTotal > 0
                    ? "$_unreadTotal unread chat${_unreadTotal != 1 ? 's' : ''}"
                    : "All caught up",
                showDivider: false,
                onTap: () => Navigator.pushReplacement(
                  context,
                  PageRouteBuilder(
                    pageBuilder: (_, __, ___) =>
                        const PgOwnerNavigationScreen(initialIndex: 3),
                    transitionDuration: Duration.zero,
                    reverseTransitionDuration: Duration.zero,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _quickTile({
    required Color iconBg,
    required IconData icon,
    required String title,
    required String subtitle,
    required bool showDivider,
    required VoidCallback onTap,
  }) {
    return Column(
      children: [
        ListTile(
          onTap: onTap,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 4,
          ),
          leading: Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: Colors.white, size: 20),
          ),
          title: Text(
            title,
            style: const TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 14,
              color: _kText,
            ),
          ),
          subtitle: Text(
            subtitle,
            style: const TextStyle(fontSize: 12, color: _kText3),
          ),
          trailing:
              const Icon(Icons.chevron_right, color: _kText3, size: 22),
        ),
        if (showDivider)
          Divider(
            height: 1,
            color: Colors.grey.shade100,
            indent: 14,
            endIndent: 14,
          ),
      ],
    );
 
  }
}