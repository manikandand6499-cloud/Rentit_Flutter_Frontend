// Listingscreen.dart
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:rentit/screen/Apartment/ApartmentPropertydetails.dart';
import 'package:rentit/screen/Commercial/CommercialPropertydetails.dart';
import 'package:rentit/screen/Flatmate/FlatmatePropertydetails.dart';
import 'package:rentit/screen/nav/mainnavigationscreen.dart';
import 'package:rentit/screen/nav/pg_owner_navigation_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:rentit/pg_page/pg_post/PGRoomTypeDetailsScreen.dart';

const String API_BASE = "http://10.128.3.103:5000";

// ── Palette ───────────────────────────────────────────────────────────────────
const Color _kGreen      = Color(0xFF0A7C66);
const Color _kGreenDark  = Color(0xFF085F4E);
const Color _kGreenLight = Color(0xFFE8F5F0);
const Color _kOrange     = Color(0xFFFF6B35);
const Color _kYellow     = Color(0xFFFFB800);
const Color _kBg         = Color(0xFFF5F6F8);
const Color _kBorder     = Color(0xFFE5E7EB);
const Color _kText       = Color(0xFF2F4253);
const Color _kText2      = Color(0xFF4B5563);
const Color _kText3      = Color(0xFF9CA3AF);
const Color _kRed        = Color(0xFFEF4444);
// ─────────────────────────────────────────────────────────────────────────────

class MyListingsScreen extends StatefulWidget {
  const MyListingsScreen({super.key});

  @override
  State<MyListingsScreen> createState() => _MyListingsScreenState();
}

class _MyListingsScreenState extends State<MyListingsScreen>
    with SingleTickerProviderStateMixin {
  // ── State ──────────────────────────────────────────────────────────────────
  List<Map<String, dynamic>> properties = [];
  bool loading = true;
  String? error;
  String activeTab = "All";
  late TabController _tabController;
  Map<int, Map<String, int>> propertyStats = {};
  String selectedCategory = 'PG';

  final List<String> tabs = ["All", "Active", "Inactive", "Deleted"];
  final List<String> listingCategories = [
    'PG',
    'Commercial',
    'Apartment',
    'Flatmates',
  ];

  // ── Lifecycle ──────────────────────────────────────────────────────────────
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

  // ── API Calls ──────────────────────────────────────────────────────────────
  Future<void> loadProperties() async {
    setState(() {
      loading = true;
      error = null;
    });

    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString("token");
      final userId = prefs.getInt("userId");

      final headers = {
        "Authorization": "Bearer $token",
        "Content-Type": "application/json",
      };

      List<Map<String, dynamic>> allListings = [];

      // ── PG Listings ──────────────────────────────────────────────────────
      try {
        final propertyRes = await http.get(
          Uri.parse("$API_BASE/property/my"),
          headers: headers,
        );
        if (propertyRes.statusCode == 200) {
          final data = jsonDecode(propertyRes.body);
          final List<Map<String, dynamic>> items =
              List<Map<String, dynamic>>.from(data);
          for (final item in items) {
            item['_listingType'] = 'pg';
          }
          allListings.addAll(items);
        }
      } catch (e) {
        debugPrint("PG fetch error: $e");
      }

      // ── Commercial Listings ───────────────────────────────────────────────
      try {
        final commercialRes = await http.get(
          Uri.parse("$API_BASE/commercial"),
          headers: headers,
        );
        if (commercialRes.statusCode == 200) {
          final data = jsonDecode(commercialRes.body);
          final List<Map<String, dynamic>> items =
              List<Map<String, dynamic>>.from(data);
          for (final item in items) {
            item['_listingType'] = 'commercial';
          }
          allListings.addAll(items);
        }
      } catch (e) {
        debugPrint("Commercial fetch error: $e");
      }

      // ── Apartment Listings ────────────────────────────────────────────────
      try {
        final apartmentRes = await http.get(
          Uri.parse("$API_BASE/apartment/my"),
          headers: headers,
        );
        if (apartmentRes.statusCode == 200) {
          final data = jsonDecode(apartmentRes.body);
          final List<Map<String, dynamic>> items =
              List<Map<String, dynamic>>.from(data);
          for (final item in items) {
            item['_listingType'] = 'apartment';
          }
          allListings.addAll(items);
        }
      } catch (e) {
        debugPrint("Apartment fetch error: $e");
      }

      // ── Flatmate Listings ─────────────────────────────────────────────────
      try {
        final flatmateRes = await http.get(
          Uri.parse("$API_BASE/flatmate/all"),
          headers: headers,
        );
        if (flatmateRes.statusCode == 200) {
          final data = jsonDecode(flatmateRes.body);
          final List<Map<String, dynamic>> allFlatmates =
              List<Map<String, dynamic>>.from(data);

          final myFlatmates = allFlatmates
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

      setState(() {
        properties = allListings;
        loading = false;
      });

      for (final p in allListings) {
        final listingType = p['_listingType'] ?? '';
        if (p["id"] != null && listingType != 'flatmate') {
          fetchPropertyStats(p["id"]);
        }
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        error = e.toString();
        loading = false;
      });
    }
  }

  Future<void> fetchPropertyStats(int propertyId) async {
    try {
      final res = await http.get(
        Uri.parse("$API_BASE/property/stats/$propertyId"),
      );
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        if (!mounted) return;
        setState(() {
          propertyStats[propertyId] = {
            "views": data["views"] ?? 0,
            "enquiries": data["enquiries"] ?? 0,
          };
        });
      }
    } catch (e) {
      debugPrint("Stats error: $e");
    }
  }

  // ── Derived Lists ──────────────────────────────────────────────────────────
  bool _isFlatmate(Map<String, dynamic> p) =>
      (p['_listingType'] ?? '') == 'flatmate';

  List<Map<String, dynamic>> get allProperties => properties;

  List<Map<String, dynamic>> get activeProperties => properties.where((p) {
        if (_isFlatmate(p)) return true;
        return p["isDraft"] == false && (p["currentStep"] ?? 0) == 7;
      }).toList();

  List<Map<String, dynamic>> get inactiveProperties => properties.where((p) {
        if (_isFlatmate(p)) return false;
        return p["isDraft"] == true && (p["currentStep"] ?? 0) >= 3;
      }).toList();

  List<Map<String, dynamic>> get deletedProperties => properties
      .where((p) => !_isFlatmate(p) && p["isDeleted"] == true)
      .toList();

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

  List<Map<String, dynamic>> get categoryFilteredProperties {
    return visibleProperties.where((p) {
      final listingType =
          (p['_listingType'] ?? '').toString().toLowerCase();
      switch (selectedCategory) {
        case 'PG':
          return listingType == 'pg';
        case 'Commercial':
          return listingType == 'commercial';
        case 'Apartment':
          return listingType == 'apartment';
        case 'Flatmates':
          return listingType == 'flatmate';
        default:
          return true;
      }
    }).toList();
  }

  // ── Helpers ────────────────────────────────────────────────────────────────
  String getTitle(Map<String, dynamic> p) {
    final listingType = (p['_listingType'] ?? '').toString();
    if (listingType == 'flatmate') {
      return p["apartmentName"] ??
          p["apartmentType"] ??
          p["propertyType"] ??
          "Flatmate Listing";
    }
    return p["propertyName"] ??
        p["commercialPropertyType"] ??
        p["propertyType2"] ??
        p["propertyType"] ??
        "Property";
  }

  String getAddress(Map<String, dynamic> p) {
    final parts = <String>[];
    if ((p["locality"] ?? '').toString().trim().isNotEmpty) {
      parts.add(p["locality"]);
    }
    if ((p["city"] ?? '').toString().trim().isNotEmpty) {
      parts.add(p["city"]);
    }
    return parts.isEmpty ? "Location not available" : parts.join(", ");
  }

  dynamic getRent(Map<String, dynamic> p) {
    final roomList = p["roomType"];
    if (roomList is List && roomList.isNotEmpty && roomList[0] is Map) {
      return roomList[0]["rent"];
    }
    return p["expectedRent"];
  }

  String? getFirstImage(Map<String, dynamic> p) {
    final images = p["images"];
    if (images is List && images.isNotEmpty) {
      return images[0].toString();
    }
    return null;
  }

  String get listingCountLabel =>
      "${loading ? 0 : categoryFilteredProperties.length} total properties";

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

  // ── Build ──────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xffF5F6FA),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, size: 24, color: _kText),
          onPressed: _handleBack,
        ),
        title: const Text(
          "My Listings",
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w600,
            color: _kText,
          ),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(48),
          child: _buildTabBar(),
        ),
      ),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildCategoryFilter(),
            Expanded(child: _buildBody()),
          ],
        ),
      ),
    );
  }

  // ── Tab Bar ────────────────────────────────────────────────────────────────
  Widget _buildTabBar() {
    return Container(
      color: Colors.white,
      child: TabBar(
        controller: _tabController,
        isScrollable: true,
        tabAlignment: TabAlignment.start,
        labelColor: _kGreen,
        unselectedLabelColor: _kText3,
        labelStyle:
            const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
        unselectedLabelStyle:
            const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
        indicatorColor: _kGreen,
        indicatorWeight: 2.5,
        dividerColor: _kBorder,
        tabs: tabs.map((t) => Tab(text: t)).toList(),
      ),
    );
  }

  // ── Category Filter Chips ──────────────────────────────────────────────────
  Widget _buildCategoryFilter() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: SizedBox(
        height: 42,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: listingCategories.length,
          separatorBuilder: (_, __) => const SizedBox(width: 8),
          itemBuilder: (context, index) {
            final category = listingCategories[index];
            final isSelected = selectedCategory == category;
            return GestureDetector(
              onTap: () => setState(() => selectedCategory = category),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(
                  horizontal: 18,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: isSelected ? _kGreen : Colors.white,
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: isSelected ? _kGreen : _kBorder,
                  ),
                ),
                child: Center(
                  child: Text(
                    category,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: isSelected ? Colors.white : _kText,
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  // ── Body ───────────────────────────────────────────────────────────────────
  Widget _buildBody() {
    if (loading) {
      return const Center(
        child: CircularProgressIndicator(color: _kGreen),
      );
    }

    if (error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, color: _kRed, size: 44),
            const SizedBox(height: 12),
            Text(
              error!,
              style: const TextStyle(color: _kText2, fontSize: 13),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: loadProperties,
              icon: const Icon(Icons.refresh, size: 16),
              label: const Text("Retry"),
              style: ElevatedButton.styleFrom(
                backgroundColor: _kGreen,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ],
        ),
      );
    }

    if (categoryFilteredProperties.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text("🏚", style: TextStyle(fontSize: 52)),
            const SizedBox(height: 14),
            Text(
              "No ${activeTab == 'All' ? '' : activeTab.toLowerCase()} $selectedCategory listings",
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
        itemCount: categoryFilteredProperties.length,
        itemBuilder: (_, i) =>
            _buildListingCard(categoryFilteredProperties[i]),
      ),
    );
  }

  // ── Listing Card ───────────────────────────────────────────────────────────
  Widget _buildListingCard(Map<String, dynamic> p) {
    final isFlatmateListing = _isFlatmate(p);

    final isDraft = isFlatmateListing ? false : p["isDraft"] == true;
    final currentStep =
        isFlatmateListing ? 7 : (p["currentStep"] ?? 1) as int;
    final isLive = !isDraft && currentStep == 7;
    final isPremiumExpired = p["premiumExpired"] == true;

    final firstImage = getFirstImage(p);
    final rent = getRent(p);
    final stats = propertyStats[p["id"]] ?? {};
    final views = stats["views"] ?? 0;

    final String statusLabel;
    final Color statusColor;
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
      margin: const EdgeInsets.only(bottom: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.07),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── Image + Status Badge ─────────────────────────────────────────
          Stack(
            children: [
              ClipRRect(
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(16),
                  topRight: Radius.circular(16),
                ),
                child: firstImage != null
                    ? Image.network(
                        firstImage,
                        width: double.infinity,
                        height: 180,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => _placeholderFull(),
                      )
                    : _placeholderFull(),
              ),
              Positioned(
                top: 10,
                right: 10,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: statusColor,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    statusLabel,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
              if (isFlatmateListing)
                Positioned(
                  top: 10,
                  left: 10,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: _kText.withOpacity(0.80),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Text(
                      "Flatmate",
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

          // ── Card Content ─────────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        getTitle(p),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w500,
                          color: _kText,
                        ),
                      ),
                    ),
                    if (rent != null) ...[
                      const SizedBox(width: 8),
                      Text(
                        "₹ $rent/month",
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: _kText,
                        ),
                      ),
                    ],
                  ],
                ),

                const SizedBox(height: 5),

                Row(
                  children: [
                    const Icon(
                      Icons.location_on_outlined,
                      size: 18,
                      color: Color(0xff6B7C7C),
                    ),
                    const SizedBox(width: 3),
                    Expanded(
                      child: Text(
                        getAddress(p),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xff6B7C7C),
                        ),
                      ),
                    ),
                  ],
                ),

                if (isFlatmateListing) ...[
                  const SizedBox(height: 8),
                  _buildFlatmateDetails(p),
                ],

                const SizedBox(height: 10),

                if (!isFlatmateListing)
                  _statChip(Icons.visibility_outlined, "$views views"),

                const SizedBox(height: 14),

                _buildActionButtons(p, isLive, isDraft, isPremiumExpired),
              ],
            ),
          ),

          if (isPremiumExpired) _buildPremiumExpiredBanner(),
          if (isLive && !isPremiumExpired) _buildBoostBanner(p),
        ],
      ),
    );
  }

  // ── Flatmate Details Row ───────────────────────────────────────────────────
  Widget _buildFlatmateDetails(Map<String, dynamic> p) {
    final chips = <String>[];

    final bhk = (p['bhkType'] ?? '').toString().trim();
    if (bhk.isNotEmpty) chips.add(bhk);

    final roomType = (p['roomType'] ?? '').toString().trim();
    if (roomType.isNotEmpty) chips.add(roomType);

    final tenantType = (p['tenantType'] ?? '').toString().trim();
    if (tenantType.isNotEmpty) chips.add(tenantType);

    final furnishing = (p['furnishing'] ?? '').toString().trim();
    if (furnishing.isNotEmpty) chips.add(furnishing);

    if (chips.isEmpty) return const SizedBox.shrink();

    return Wrap(
      spacing: 6,
      runSpacing: 4,
      children: chips
          .map(
            (label) => Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: _kGreenLight,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                label,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: _kGreenDark,
                ),
              ),
            ),
          )
          .toList(),
    );
  }

  // ── Action Buttons ─────────────────────────────────────────────────────────
  Widget _buildActionButtons(
    Map<String, dynamic> p,
    bool isLive,
    bool isDraft,
    bool isPremiumExpired,
  ) {
    Future<void> handleEdit() async {
      final prefs = await SharedPreferences.getInstance();
      final listingType =
          (p['_listingType'] ?? '').toString().toLowerCase();

      if (listingType == 'commercial') {
        await prefs.setInt('commercialId', p['id']);
      } else if (listingType == 'apartment') {
        await prefs.setInt('apartmentId', p['id']);
      } else if (listingType == 'flatmate') {
        await prefs.setInt('flatmateId', p['id']);
      } else {
        await prefs.setInt('propertyId', p['id']);
      }

      if (!mounted) return;

      if (listingType == 'commercial') {
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => const CommercialPropertyDetailsScreen(),
          ),
        );
        await loadProperties();
        return;
      }

      if (listingType == 'apartment') {
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ApartmentPropertyDetailsScreen(
              apartmentId: p['id'] as int,
            ),
          ),
        );
        await loadProperties();
        return;
      }

      if (listingType == 'flatmate') {
        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => const FlatmatePropertyDetailsScreen(),
          ),
        );
        await loadProperties();
        return;
      }

      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) =>
              PGRoomTypeDetailsScreen(selectedCity: p["city"] ?? ""),
        ),
      );
      await loadProperties();
    }

    void handlePremium() {
      if (!mounted) return;
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(
          builder: (_) => const MainNavigationScreen(initialIndex: 3),
        ),
        (route) => false,
      );
    }

    return Row(
      children: [
        Expanded(
          child: SizedBox(
            height: 44,
            child: ElevatedButton.icon(
              onPressed: handleEdit,
              icon: const Icon(
                Icons.edit_outlined,
                size: 18,
                color: Color(0xFF1C1C1E),
              ),
              label: const Text(
                "Edit",
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF1C1C1E),
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFE5E7EB),
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: SizedBox(
            height: 44,
            child: ElevatedButton(
              onPressed: handlePremium,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF2F4253),
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              child: const Text(
                "Get Premium",
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ── Boost Banner ───────────────────────────────────────────────────────────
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
          const Icon(
            Icons.rocket_launch_outlined,
            size: 14,
            color: _kText3,
          ),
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
            onTap: () {
              // TODO: implement boost/upgrade navigation
            },
            child: Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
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

  // ── Premium Expired Banner ─────────────────────────────────────────────────
  Widget _buildPremiumExpiredBanner() {
    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFFFFF8F0),
        border: Border(
          top: BorderSide(color: Color(0xFFFFE0C0), width: 1),
        ),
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
            onTap: () {
              // TODO: implement renew plan navigation
            },
            child: Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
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

  // ── Reusable Widgets ───────────────────────────────────────────────────────
  Widget _statChip(IconData icon, String label) {
    return Row(
      children: [
        Icon(icon, size: 18, color: const Color(0xff6B7C7C)),
        const SizedBox(width: 4),
        Text(
          label,
          style: const TextStyle(
            fontSize: 13,
            color: Color(0xff6B7C7C),
          ),
        ),
      ],
    );
  }

  Widget _placeholderFull() => Container(
        width: double.infinity,
        height: 180,
        decoration: const BoxDecoration(
          color: Color(0xFFF0F2F5),
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(16),
            topRight: Radius.circular(16),
          ),
        ),
        child: const Icon(
          Icons.camera_alt_outlined,
          color: Color(0xFFD1D5DB),
          size: 36,
        ),
      );
}