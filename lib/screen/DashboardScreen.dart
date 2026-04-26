import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:rentit/pg_page/pg_post/PostpertyNavscreen.dart';
import 'package:shared_preferences/shared_preferences.dart';

const String API_BASE = "https://rentit-vp5s.onrender.com";

const Color _kGreen = Color(0xFF0A7C66);
const Color _kGreenLight = Color(0xFFF0FAF4);
const Color _kBg = Color(0xFFF5F6F8);
const Color _kBorder = Color(0xFFE5E7EB);
const Color _kText = Color(0xFF1A1A2E);
const Color _kText2 = Color(0xFF4B5563);
const Color _kText3 = Color(0xFF9CA3AF);

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  List<Map<String, dynamic>> properties = [];
  bool loading = true;
  String? error;
  String activeTab = "all";

  // ✅ FIX: dynamic name from SharedPreferences
  String userName = "";

  final List<Map<String, dynamic>> enquiries = [
    {
      "name": "Priya Sharma",
      "property": "Sea View Stays PG",
      "time": "2 hours ago",
      "initials": "PS",
      "color": Color(0xFF8B5CF6),
    },
    {
      "name": "Rahul Kumar",
      "property": "Sun View PG",
      "time": "5 hours ago",
      "initials": "RK",
      "color": Color(0xFF0A7C66),
    },
    {
      "name": "Anita Desai",
      "property": "Royal Womens PG",
      "time": "1 day ago",
      "initials": "AD",
      "color": Color(0xFFEF4444),
    },
  ];

  @override
  void initState() {
    super.initState();
    _loadUserName();
    loadProperties();
  }

  // ✅ FIX: load real name from SharedPreferences
  Future<void> _loadUserName() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      userName = prefs.getString("userName") ?? "there";
    });
  }

  Future<void> loadProperties() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString("token");
      final res = await http.get(
        Uri.parse("$API_BASE/property/my"),
        headers: {
          "Authorization": "Bearer $token",
          "Content-Type": "application/json",
        },
      );
      if (!mounted) return;
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        setState(() {
          properties = List<Map<String, dynamic>>.from(data);
          loading = false;
        });
      } else {
        setState(() {
          error = "Server error ${res.statusCode}";
          loading = false;
        });
      }
    } catch (e) {
      setState(() {
        error = e.toString();
        loading = false;
      });
    }
  }

  List get active => properties
      .where((p) => p["isDraft"] == false && p["currentStep"] == 7)
      .toList();

  List get underReview => properties
      .where((p) => p["isDraft"] == true && p["currentStep"] >= 3)
      .toList();

  List get visible {
    switch (activeTab) {
      case "active":
        return active;
      case "underReview":
        return underReview;
      default:
        return properties;
    }
  }

  String getTitle(p) =>
      p["propertyName"] ??
      p["propertyType2"] ??
      p["propertyType"] ??
      "Property";

  String getAddress(p) {
    if (p["locality"] != null) return "${p["locality"]}, ${p["city"]}";
    return p["city"] ?? "";
  }

  Widget _statCard({
    required IconData icon,
    required Color iconColor,
    required Color iconBg,
    required String value,
    required String label,
    required String sub,
    required Color subColor,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _kBorder),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.spaceBetween, // ✅ FIX
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          /// TOP ROW (ICON)
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, color: iconColor, size: 18),
          ),

          /// MIDDLE (VALUE)
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 18, // ✅ reduced slightly
              fontWeight: FontWeight.bold,
              color: _kText,
            ),
          ),

          /// BOTTOM (LABEL + SUB)
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 11, color: _kText3),
              ),
              const SizedBox(height: 2),
              Text(
                sub,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11,
                  color: subColor,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _kBg,

      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        centerTitle: false,
        automaticallyImplyLeading: false,
        title: const Text(
          "Dashboard",
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            color: _kText,
          ),
        ),
        actions: [
          IconButton(
            onPressed: () {},
            icon: Stack(
              children: [
                const Icon(
                  Icons.notifications_outlined,
                  color: _kText2,
                  size: 24,
                ),
                Positioned(
                  right: 0,
                  top: 0,
                  child: Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(
                      color: Colors.red,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: CircleAvatar(
              radius: 16,
              backgroundColor: _kGreenLight,
              child: const Icon(Icons.person_outline, size: 18, color: _kGreen),
            ),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: _kBorder),
        ),
      ),

      // ✅ FIX 1: heroTag added — prevents crash when multiple FABs exist
      // in the same navigator subtree (e.g. bottom nav tabs)
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ── Welcome ──────────────────────────────────────────
                  // ✅ FIX: uses real userName from SharedPreferences
                  Text(
                    "Welcome back, $userName!",
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: _kText,
                    ),
                  ),
                  const SizedBox(height: 2),
                  const Text(
                    "Here's what's happening with your properties today",
                    style: TextStyle(fontSize: 12, color: _kText3),
                  ),
                  const SizedBox(height: 20),

                  // ── 4 Stat Cards Grid ─────────────────────────────────
                  GridView.count(
                    crossAxisCount: 2,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    childAspectRatio: 1.4,
                    children: [
                      _statCard(
                        icon: Icons.home_outlined,
                        iconColor: _kGreen,
                        iconBg: _kGreenLight,
                        value: loading ? "—" : active.length.toString(),
                        label: "Active Listings",
                        sub: "+2 this week",
                        subColor: _kGreen,
                      ),
                      _statCard(
                        icon: Icons.chat_bubble_outline,
                        iconColor: const Color(0xFF8B5CF6),
                        iconBg: const Color(0xFFF5F3FF),
                        value: "24",
                        label: "New Enquiries",
                        sub: "+12 today",
                        subColor: const Color(0xFF8B5CF6),
                      ),
                      _statCard(
                        icon: Icons.remove_red_eye_outlined,
                        iconColor: const Color(0xFF0EA5E9),
                        iconBg: const Color(0xFFE0F2FE),
                        value: "156",
                        label: "Total Views",
                        sub: "+27%",
                        subColor: const Color(0xFF0EA5E9),
                      ),
                      _statCard(
                        icon: Icons.people_outline,
                        iconColor: const Color(0xFFF59E0B),
                        iconBg: const Color(0xFFFFFBEB),
                        value: "45",
                        label: "Active Chats",
                        sub: "3 unread",
                        subColor: const Color(0xFFF59E0B),
                      ),
                    ],
                  ),

                  const SizedBox(height: 24),

                  // ── Recent Enquiries ──────────────────────────────────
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
                        onTap: () {},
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

                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: _kBorder),
                    ),
                    child: Column(
                      children: enquiries.asMap().entries.map((entry) {
                        final i = entry.key;
                        final e = entry.value;
                        return Column(
                          children: [
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 12,
                              ),
                              child: Row(
                                children: [
                                  CircleAvatar(
                                    radius: 20,
                                    backgroundColor: e["color"],
                                    child: Text(
                                      e["initials"],
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 12,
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
                                          e["name"],
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w600,
                                            fontSize: 13,
                                            color: _kText,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          e["property"],
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: _kText3,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Text(
                                    e["time"],
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: _kText3,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (i < enquiries.length - 1)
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

                  const SizedBox(height: 24),

                  // ── Quick Actions ─────────────────────────────────────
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
                        _quickActionTile(
                          icon: Icons.add_home_outlined,
                          iconBg: _kGreen,
                          title: "Add New PG",
                          subtitle: "List a new property",
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const PostPropertyScreen(),
                            ),
                          ),
                          showDivider: true,
                        ),
                        _quickActionTile(
                          icon: Icons.rocket_launch_outlined,
                          iconBg: const Color(0xFFF59E0B),
                          title: "Boost Listing",
                          subtitle: "Get more visibility",
                          onTap: () {},
                          showDivider: true,
                        ),
                        _quickActionTile(
                          icon: Icons.message_outlined,
                          iconBg: const Color(0xFFEF4444),
                          title: "View Messages",
                          subtitle: "5 unread chats",
                          onTap: () {},
                          showDivider: false,
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 32),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Quick Action Tile ─────────────────────────────────────────────────────
  Widget _quickActionTile({
    required IconData icon,
    required Color iconBg,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    required bool showDivider,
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
          trailing: const Icon(Icons.chevron_right, color: _kText3, size: 20),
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
