import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

const String API_BASE = "https://rentit-vp5s.onrender.com";

// ── Palette ──────────────────────────────────
const Color _kGreen = Color(0xFF0A7C66);
const Color _kGreenDark = Color(0xFF085F4E);
const Color _kGreenLight = Color(0xFFE8F5F0);
const Color _kOrange = Color(0xFFFF6B35);
const Color _kYellow = Color(0xFFFFB800);
const Color _kBg = Color(0xFFF5F6F8);
const Color _kBorder = Color(0xFFE5E7EB);
const Color _kText = Color(0xFF1A1A2E);
const Color _kText2 = Color(0xFF4B5563);
const Color _kText3 = Color(0xFF9CA3AF);
const Color _kRed = Color(0xFFEF4444);

class MyListingsScreen extends StatefulWidget {
  const MyListingsScreen({super.key});

  @override
  State<MyListingsScreen> createState() => _MyListingsScreenState();
}

class _MyListingsScreenState extends State<MyListingsScreen>
    with SingleTickerProviderStateMixin {
  List<Map<String, dynamic>> properties = [];
  bool loading = true;
  String? error;
  String activeTab = "All";
  late TabController _tabController;

  final List<String> tabs = ["All", "Active", "Inactive", "Deleted"];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: tabs.length, vsync: this);
    _tabController.addListener(() {
      if (!_tabController.indexIsChanging) {
        setState(() => activeTab = tabs[_tabController.index]);
      }
    });
    loadProperties();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> loadProperties() async {
    setState(() {
      loading = true;
      error = null;
    });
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

  // ── Derived lists ─────────────────────────
  List<Map<String, dynamic>> get allProperties => properties;
  List<Map<String, dynamic>> get activeProperties =>
      properties.where((p) => p["isDraft"] == false && p["currentStep"] == 7).toList();
  List<Map<String, dynamic>> get inactiveProperties =>
      properties.where((p) => p["isDraft"] == true && p["currentStep"] >= 3).toList();
  List<Map<String, dynamic>> get deletedProperties =>
      properties.where((p) => p["isDeleted"] == true).toList();

  List<Map<String, dynamic>> get visibleProperties {
    switch (activeTab) {
      case "Active":
        return activeProperties;
      case "Inactive":
        return inactiveProperties;
      case "Deleted":
        return deletedProperties;
      default:
        return allProperties;
    }
  }

  // ── Helpers ───────────────────────────────
  String getTitle(Map<String, dynamic> p) =>
      p["propertyName"] ?? p["propertyType2"] ?? p["propertyType"] ?? "Property";

  String getAddress(Map<String, dynamic> p) {
    final parts = <String>[];
    if (p["locality"] != null) parts.add(p["locality"]);
    if (p["city"] != null) parts.add(p["city"]);
    return parts.join(", ");
  }

  Map<String, dynamic>? getRoom(Map<String, dynamic> p) {
    final roomList = p["roomType"];
    if (roomList is List && roomList.isNotEmpty && roomList[0] is Map) {
      return Map<String, dynamic>.from(roomList[0]);
    }
    return null;
  }

  String get listingCountLabel =>
      "${loading ? 0 : visibleProperties.length} total properties";

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _kBg,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildHeader(),
            _buildTabBar(),
            Expanded(child: _buildBody()),
          ],
        ),
      ),
    );
  }

  // ── Header ────────────────────────────────
  Widget _buildHeader() {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            "My Listings",
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: _kText,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            listingCountLabel,
            style: const TextStyle(fontSize: 12, color: _kText3),
          ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }

  // ── Tab Bar ───────────────────────────────
  Widget _buildTabBar() {
    return Container(
      color: Colors.white,
      child: Column(
        children: [
          TabBar(
            controller: _tabController,
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            labelColor: _kGreen,
            unselectedLabelColor: _kText3,
            labelStyle: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
            unselectedLabelStyle: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
            indicatorColor: _kGreen,
            indicatorWeight: 2.5,
            dividerColor: _kBorder,
            tabs: tabs.map((t) => Tab(text: t)).toList(),
          ),
        ],
      ),
    );
  }

  // ── Body ──────────────────────────────────
  Widget _buildBody() {
    if (loading) {
      return const Center(child: CircularProgressIndicator(color: _kGreen));
    }
    if (error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, color: _kRed, size: 44),
            const SizedBox(height: 12),
            Text(error!, style: const TextStyle(color: _kText2, fontSize: 13)),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: loadProperties,
              icon: const Icon(Icons.refresh, size: 16),
              label: const Text("Retry"),
              style: ElevatedButton.styleFrom(
                backgroundColor: _kGreen,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10)),
              ),
            ),
          ],
        ),
      );
    }
    if (visibleProperties.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text("🏚", style: TextStyle(fontSize: 52)),
            const SizedBox(height: 14),
            Text(
              "No ${activeTab == "All" ? "" : activeTab.toLowerCase()} listings",
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: _kText,
              ),
            ),
            const SizedBox(height: 6),
            const Text(
              "To start a listing, please contact support",
              style: TextStyle(fontSize: 12, color: _kText3),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: loadProperties,
      color: _kGreen,
      child: ListView.builder(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        itemCount: visibleProperties.length,
        itemBuilder: (_, i) => _buildListingCard(visibleProperties[i]),
      ),
    );
  }

  // ─────────────────────────────────────────
  //  LISTING CARD
  // ─────────────────────────────────────────
  Widget _buildListingCard(Map<String, dynamic> p) {
    final isDraft = p["isDraft"] == true;
    final currentStep = (p["currentStep"] ?? 1) as int;
    final isLive = !isDraft && currentStep == 7;
    final isPremiumExpired = p["premiumExpired"] == true;

    final images = p["images"] as List? ?? [];
    final room = getRoom(p);
    final rent = room?["rent"];
    final views = p["views"] ?? 0;
    final enquiries = p["enquiries"] ?? 0;
    final amenities = (room?["amenities"] as List?) ?? [];

    // Status config
    String statusLabel;
    Color statusColor;
    if (isLive) {
      statusLabel = "Active";
      statusColor = _kGreen;
    } else if (isDraft) {
      statusLabel = "Inactive";
      statusColor = _kOrange;
    } else {
      statusLabel = "Pending";
      statusColor = _kYellow;
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Image + Content Row ──
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Image thumbnail
              Stack(
                children: [
                  ClipRRect(
                    borderRadius: const BorderRadius.only(
                      topLeft: Radius.circular(16),
                      bottomLeft: Radius.circular(0),
                    ),
                    child: images.isNotEmpty
                        ? Image.network(
                            images[0].toString(),
                            width: 120,
                            height: 130,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => _placeholder(120, 130),
                          )
                        : _placeholder(120, 130),
                  ),
                  // Status badge
                  Positioned(
                    top: 8,
                    left: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: statusColor,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        statusLabel,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ],
              ),

              // Content
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Title + Price row
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Text(
                              getTitle(p),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: _kText,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          if (rent != null)
                            Text(
                              "₹ $rent/month",
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: _kGreen,
                              ),
                            ),
                        ],
                      ),

                      const SizedBox(height: 4),

                      // Address
                      Row(
                        children: [
                          const Icon(Icons.location_on_outlined,
                              size: 12, color: _kText3),
                          const SizedBox(width: 3),
                          Expanded(
                            child: Text(
                              getAddress(p),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontSize: 11, color: _kText3),
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 8),

                      // Stats row: views + enquiries
                      Row(
                        children: [
                          _statChip(Icons.visibility_outlined, "$views views"),
                          const SizedBox(width: 10),
                          _statChip(Icons.chat_bubble_outline,
                              "$enquiries enquiries"),
                        ],
                      ),

                      const SizedBox(height: 10),

                      // Action buttons
                      _buildActionButtons(p, isLive, isDraft, isPremiumExpired),
                    ],
                  ),
                ),
              ),
            ],
          ),

          // ── Boost / Premium expired banner ──
          if (isPremiumExpired) _buildPremiumExpiredBanner(),

          // ── Boost this listing (for active listings) ──
          if (isLive && !isPremiumExpired) _buildBoostBanner(p),
        ],
      ),
    );
  }

  Widget _buildActionButtons(
    Map<String, dynamic> p,
    bool isLive,
    bool isDraft,
    bool isPremiumExpired,
  ) {
    if (isLive) {
      // Active: Edit + Manage Rooms
      return Row(
        children: [
          _outlineBtn(Icons.edit_outlined, "Edit", () {}),
          const SizedBox(width: 8),
          _solidBtn("Manage Rooms", _kGreen, () {}),
        ],
      );
    } else if (isDraft) {
      // Inactive: Edit + Activate
      return Row(
        children: [
          _outlineBtn(Icons.edit_outlined, "Edit", () {}),
          const SizedBox(width: 8),
          _solidBtn("Activate", _kGreen, () {}),
        ],
      );
    } else {
      // Pending
      return Row(
        children: [
          _outlineBtn(Icons.edit_outlined, "Edit", () {}),
        ],
      );
    }
  }

  Widget _buildBoostBanner(Map<String, dynamic> p) {
    return Container(
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: _kBorder, width: 1)),
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(16),
          bottomRight: Radius.circular(16),
        ),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          const Icon(Icons.rocket_launch_outlined, size: 14, color: _kText3),
          const SizedBox(width: 6),
          const Expanded(
            child: Text(
              "Boost this listing",
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: _kText2,
              ),
            ),
          ),
          const Text(
            "Get 3x more enquiries",
            style: TextStyle(fontSize: 10, color: _kText3),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: () {},
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
              decoration: BoxDecoration(
                color: _kOrange,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Text(
                "Upgrade",
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPremiumExpiredBanner() {
    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFFFFF8F0),
        border: Border(top: BorderSide(color: Color(0xFFFFE0C0), width: 1)),
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(16),
          bottomRight: Radius.circular(16),
        ),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: _kOrange.withOpacity(0.15),
              borderRadius: BorderRadius.circular(6),
            ),
            child: const Text(
              "Premium expired",
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: _kOrange,
              ),
            ),
          ),
          const Spacer(),
          GestureDetector(
            onTap: () {},
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
              decoration: BoxDecoration(
                color: _kOrange,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Text(
                "Renew Plan",
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Reusable widgets ──────────────────────

  Widget _statChip(IconData icon, String label) {
    return Row(
      children: [
        Icon(icon, size: 13, color: _kText3),
        const SizedBox(width: 3),
        Text(label, style: const TextStyle(fontSize: 11, color: _kText3)),
      ],
    );
  }

  Widget _outlineBtn(IconData icon, String label, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: _kBorder, width: 1.5),
          borderRadius: BorderRadius.circular(9),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: _kText2),
            const SizedBox(width: 5),
            Text(
              label,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: _kText2,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _solidBtn(String label, Color color, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(9),
        ),
        child: Text(
          label,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 12,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }

  Widget _placeholder(double w, double h) => Container(
        width: w,
        height: h,
        decoration: const BoxDecoration(
          color: Color(0xFFF0F2F5),
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(16),
          ),
        ),
        child: const Icon(
          Icons.camera_alt_outlined,
          color: Color(0xFFD1D5DB),
          size: 28,
        ),
      );
}