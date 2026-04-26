import 'dart:convert';
import 'package:carousel_slider/carousel_slider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/svg.dart';
import 'package:http/http.dart' as http;
import 'package:geolocator/geolocator.dart';
import 'package:rentit/Locations/LocationScreen.dart';
import 'package:rentit/screen/nav/pg_owner_navigation_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:rentit/main/PropertyDetails.dart';
import 'package:rentit/main/ViewAllpropertys.dart';
import 'package:rentit/screen/DashboardScreen.dart';

const String _kBaseUrl = "https://rentit-vp5s.onrender.com";
const String _kSearchHistoryKey = "search_history";
const int _kMaxHistory = 8;

class LocationResult {
  final String mode;
  final String? city;
  final double? lat;
  final double? lng;

  LocationResult({required this.mode, this.city, this.lat, this.lng});
}

// ═══════════════════════════════════════════════════════════════════════════
//  _R  —  Mobile-first responsive helper
//
//  Design baseline = 390 px (iPhone 14).
//  _R.sp() scales any value proportionally to the real screen width,
//  clamped so tiny / large phones never look broken.
//  _R.hp() grows horizontal padding with screen width.
// ═══════════════════════════════════════════════════════════════════════════
class _R {
  static const double _base = 390.0;

  /// Scaled pixel — use for font sizes, icon sizes, fixed heights/widths.
  static double sp(BuildContext ctx, double v) {
    final ratio = MediaQuery.of(ctx).size.width / _base;
    return (v * ratio).clamp(v * 0.78, v * 1.18);
  }

  /// Horizontal page padding.
  static double hp(BuildContext ctx) {
    final w = MediaQuery.of(ctx).size.width;
    if (w < 360) return 12.0;
    if (w < 400) return 14.0;
    return 16.0;
  }

  static double sw(BuildContext ctx) => MediaQuery.of(ctx).size.width;

  /// True for phones narrower than 360 px (older Android / iPhone SE).
  static bool isSmall(BuildContext ctx) => sw(ctx) < 360;
}

// ═══════════════════════════════════════════════════════════════════════════
//  SCREEN
// ═══════════════════════════════════════════════════════════════════════════
class RentHomeScreen extends StatefulWidget {
  const RentHomeScreen({super.key});

  @override
  State<RentHomeScreen> createState() => _RentHomeScreenState();
}

class _RentHomeScreenState extends State<RentHomeScreen> {
  bool _showProfilePopup = false;
  bool _savingProfile = false;

  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();

  List<dynamic> _allProps = [];
  List<dynamic> _displayed = [];
  bool _loading = true;
  String? _error;
  final Map<int, int> _currentImage = {};

  String _filterMode = "all";
  String? _selectedCity;
  String? _propertyType;
  Map<String, double>? _userCoords;

  final _searchCtrl = TextEditingController();
  final _searchFocus = FocusNode();
  bool _showSearchHistory = false;
  List<String> _searchHistory = [];

  // ── lifecycle ────────────────────────────────────────────────────────────
  @override
  void initState() {
    super.initState();
    _checkProfileCompletion();
    _loadPersistedLocation();
    _loadSearchHistory();
    // _checkShouldOpenLocation();
    _fetchAll();

    _searchFocus.addListener(() {
      if (_searchFocus.hasFocus && _searchHistory.isNotEmpty) {
        _s(() => _showSearchHistory = true);
      } else if (!_searchFocus.hasFocus) {
        Future.delayed(
          const Duration(milliseconds: 200),
          () => _s(() => _showSearchHistory = false),
        );
      }
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _searchFocus.dispose();
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    super.dispose();
  }

  void _s(VoidCallback fn) {
    if (mounted) setState(fn);
  }

  // ── persistence ───────────────────────────────────────────────────────────
  Future<void> _loadSearchHistory() async {
    final p = await SharedPreferences.getInstance();
    _s(() => _searchHistory = p.getStringList(_kSearchHistoryKey) ?? []);
  }

  Future<void> _saveSearchQuery(String q) async {
    if (q.trim().isEmpty) return;
    final p = await SharedPreferences.getInstance();
    List<String> h = p.getStringList(_kSearchHistoryKey) ?? [];
    h.remove(q.trim());
    h.insert(0, q.trim());
    if (h.length > _kMaxHistory) h = h.sublist(0, _kMaxHistory);
    await p.setStringList(_kSearchHistoryKey, h);
    _s(() => _searchHistory = h);
  }

  Future<void> _clearSearchHistory() async {
    await (await SharedPreferences.getInstance()).remove(_kSearchHistoryKey);
    _s(() => _searchHistory = []);
  }

  Future<void> _removeHistoryItem(String item) async {
    final p = await SharedPreferences.getInstance();
    List<String> h = p.getStringList(_kSearchHistoryKey) ?? [];
    h.remove(item);
    await p.setStringList(_kSearchHistoryKey, h);
    _s(() => _searchHistory = h);
  }

  Future<void> _loadPersistedLocation() async {
    final p = await SharedPreferences.getInstance();
    final lat = p.getDouble('lastLat');
    final lng = p.getDouble('lastLng');
    _s(() {
      _filterMode = p.getString('filterMode') ?? 'all';
      _selectedCity = p.getString('selectedCity');
      _userCoords = (lat != null && lng != null)
          ? {"lat": lat, "lng": lng}
          : null;
    });
  }

  Future<String?> _token() async =>
      (await SharedPreferences.getInstance()).getString("token");

  // Future<void> _checkShouldOpenLocation() async {
  //   final p = await SharedPreferences.getInstance();
  //   if (p.getString("token") != null &&
  //       !(p.getBool("locationAsked") ?? false)) {
  //     await Future.delayed(const Duration(milliseconds: 400));
  //     if (mounted) _openLocationScreen();
  //   }
  // }

  // Future<void> _openLocationScreen() async {
  //   final result = await Navigator.push<LocationResult>(
  //     context,
  //     MaterialPageRoute(
  //       builder: (_) => LocationScreen(
  //         selectedCity: _selectedCity,
  //         filterMode: _filterMode,
  //       ),
  //     ),
  //   );
  //   if (!mounted || result == null) return;
  //   _s(() {
  //     _filterMode = result.mode;
  //     _selectedCity = result.city;
  //     _userCoords = (result.lat != null && result.lng != null)
  //         ? {"lat": result.lat!, "lng": result.lng!}
  //         : null;
  //   });
  //   _allProps.isNotEmpty ? _refilter() : await _fetchAll();
  // }

  Future<List<PGModel>> fetchPGs() async {
    _s(() {
      _loading = true;
      _error = null;
    });

    try {
      final token = await _token();

      final res = await http.get(
        Uri.parse("$_kBaseUrl/property/getallpropertys"),
        headers: {if (token != null) "Authorization": "Bearer $token"},
      );

      if (!mounted) return [];

      final ct = res.headers["content-type"] ?? "";
      if (!ct.contains("application/json")) {
        throw Exception("Unexpected server response (${res.statusCode})");
      }

      if (res.statusCode != 200) {
        final body = jsonDecode(res.body);
        throw Exception(body["message"] ?? "Failed (${res.statusCode})");
      }

      final all = jsonDecode(res.body) as List<dynamic>;

      // 🔥 FILTER ONLY PG
      final pgOnly = all.where((p) {
        final map = p as Map<String, dynamic>;
        return (map["propertyType"] ?? "").toString().toLowerCase() == "pg";
      }).toList();

      // 🔥 Convert to model
      final pgList = pgOnly
          .map((p) => PGModel.fromJson(p as Map<String, dynamic>))
          .toList();

      // (optional UI state)
      _s(() {
        _allProps = pgOnly;
        _displayed = pgOnly;
      });

      return pgList;
    } catch (e) {
      _s(() => _error = e.toString());
      return [];
    } finally {
      _s(() => _loading = false);
    }
  }

  Future<void> _fetchAll() async {
    _s(() {
      _loading = true;
      _error = null;
    });
    try {
      final token = await _token();
      final res = await http.get(
        Uri.parse("$_kBaseUrl/property/getallpropertys"),
        headers: {if (token != null) "Authorization": "Bearer $token"},
      );
      if (!mounted) return;
      final ct = res.headers["content-type"] ?? "";
      if (!ct.contains("application/json"))
        throw Exception("Unexpected server response (${res.statusCode})");
      if (res.statusCode != 200) {
        final body = jsonDecode(res.body);
        throw Exception(body["message"] ?? "Failed (${res.statusCode})");
      }
      final all = jsonDecode(res.body) as List<dynamic>;
      _s(() {
        _allProps = all;
        _displayed = _applyFilter(all);
      });
    } catch (e) {
      _s(() => _error = e.toString());
    } finally {
      _s(() => _loading = false);
    }
  }

  List<dynamic> _applyFilter(List<dynamic> all) {
    switch (_filterMode) {
      case "city":
        if (_selectedCity == null) return all;
        return all
            .where(
              (p) =>
                  (p as Map)["city"]?.toString().trim().toLowerCase() ==
                  _selectedCity!.trim().toLowerCase(),
            )
            .toList();
      case "location":
        if (_userCoords == null) return all;
        return all.where((p) {
          final lat = double.tryParse((p as Map)["latitude"]?.toString() ?? "");
          final lng = double.tryParse(p["longitude"]?.toString() ?? "");
          if (lat == null || lng == null) return false;
          return Geolocator.distanceBetween(
                _userCoords!["lat"]!,
                _userCoords!["lng"]!,
                lat,
                lng,
              ) <=
              50000;
        }).toList();
      default:
        return all;
    }
  }

  String getImageUrl(List<dynamic>? images) {
    if (images == null || images.isEmpty) {
      return "https://via.placeholder.com/300";
    }

    final img = images[0].toString();

    // 🔥 If already full URL
    if (img.startsWith("http")) {
      return img;
    }

    // 🔥 If relative path → attach base URL
    return "$_kBaseUrl/$img";
  }

  Iterable<dynamic> _applyFilterforpg(List<dynamic> all) {
    return all.where((p) {
      final map = p as Map<String, dynamic>;

      return (map["propertyType"] ?? "").toString().toLowerCase() == "pg";
    });
  }

  void _refilter() => _s(() => _displayed = _applyFilter(_allProps));

  String get _filterLabel {
    if (_filterMode == "city") return "📍 $_selectedCity";
    if (_filterMode == "location") return "📍 Near Me";
    return "🇮🇳 All India";
  }

  String _address(Map p) {
    final parts = [
      p["locality"],
      p["street"],
      p["city"],
    ].where((e) => e != null && "$e".isNotEmpty).map((e) => "$e").toList();
    return parts.isNotEmpty ? parts.join(", ") : (p["city"] ?? "");
  }

  String? _price(Map p) {
    if (p["rent"] == null) return null;
    return "₹${_inr(int.tryParse("${p["rent"]}") ?? 0)} /mo";
  }

  String _inr(int n) {
    if (n <= 0) return "0";
    final s = "$n";
    if (s.length <= 3) return s;
    final last3 = s.substring(s.length - 3);
    String rest = s.substring(0, s.length - 3), result = '';
    int count = 0;
    for (int i = rest.length - 1; i >= 0; i--) {
      result = rest[i] + result;
      count++;
      if (count == 2 && i != 0) {
        result = ',$result';
        count = 0;
      }
    }
    return '$result,$last3';
  }

  void _performSearch(String val) {
    if (val.trim().isEmpty) return;
    _saveSearchQuery(val.trim());
    _searchFocus.unfocus();
    _searchCtrl.clear();
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            AllPropertiesScreen(queryParams: {"search": val.trim()}),
      ),
    );
  }

  // ── profile ───────────────────────────────────────────────────────────────
  Future<void> _checkProfileCompletion() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString("token");
      if (token == null || (prefs.getBool("profilePopupShown") ?? false))
        return;
      final res = await http.get(
        Uri.parse("$_kBaseUrl/user/me"),
        headers: {"Authorization": "Bearer $token"},
      );
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        if (data["isProfileComplete"] != true) {
          _nameCtrl.text = data["name"] ?? "";
          _emailCtrl.text = data["email"] ?? "";
          Future.delayed(const Duration(milliseconds: 400), () {
            if (mounted) setState(() => _showProfilePopup = true);
          });
        }
      }
    } catch (e) {
      debugPrint("Profile check: $e");
    }
  }

  Future<void> _submitProfile() async {
    final name = _nameCtrl.text.trim();
    final email = _emailCtrl.text.trim();
    if (name.isEmpty || email.isEmpty || !email.contains("@")) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text("Enter valid name & email")));
      return;
    }
    setState(() => _savingProfile = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString("token");
      final res = await http.put(
        Uri.parse("$_kBaseUrl/user/complete-profile"),
        headers: {
          "Content-Type": "application/json",
          "Authorization": "Bearer $token",
        },
        body: jsonEncode({"name": name, "email": email}),
      );
      if (res.statusCode == 200) {
        await prefs.setBool("profilePopupShown", true);
        setState(() => _showProfilePopup = false);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text("Profile updated")));
      } else {
        throw Exception("Failed");
      }
    } catch (_) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text("Error saving profile")));
    } finally {
      setState(() => _savingProfile = false);
    }
  }

  // ══════════════════════════════════════════════════════════════════════════
  //  BUILD
  // ══════════════════════════════════════════════════════════════════════════
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFFFFFF),
      body: GestureDetector(
        onTap: () => _searchFocus.unfocus(),
        child: Stack(
          children: [
            CustomScrollView(
              slivers: [
                /// ✅ FIX HERE
                SliverToBoxAdapter(child: _headerUI()),

                SliverToBoxAdapter(
                  child: Column(
                    children: [
                      _pgCategories(),
                      _rentSection(),
                      const SizedBox(height: 8),
                      _sponsoredSection(),
                      const SizedBox(height: 8),
                      _ownerCTA(),
                      const SizedBox(height: 8),
                      _rentSection1(),
                      const SizedBox(height: 8),
                      _budgetSection(),
                      const SizedBox(height: 8),
                      _configSection(),
                      const SizedBox(height: 8),
                      _pgSection(),
                      SizedBox(
                        height: 40 + MediaQuery.of(context).padding.bottom,
                      ),
                    ],
                  ),
                ),
              ],
            ),

            if (_showProfilePopup) _profilePopupOverlay(),

            if (_showSearchHistory && _searchHistory.isNotEmpty)
              _searchHistoryOverlay(),
          ],
        ),
      ),
    );
  }

  // ──────────────────────────────────────────────
  //  PROFILE POPUP
  // ──────────────────────────────────────────────
  Widget _profilePopupOverlay() {
    return Container(
      color: Colors.black.withOpacity(0.5),
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            // handles landscape / small screens
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Container(
              margin: EdgeInsets.symmetric(horizontal: _R.hp(context) * 1.5),
              padding: EdgeInsets.all(_R.sp(context, 20)),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    "Complete Your Profile",
                    style: TextStyle(
                      fontSize: _R.sp(context, 17),
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  SizedBox(height: _R.sp(context, 12)),
                  TextField(
                    controller: _nameCtrl,
                    decoration: const InputDecoration(
                      hintText: "Enter name",
                      border: OutlineInputBorder(),
                    ),
                  ),
                  SizedBox(height: _R.sp(context, 10)),
                  TextField(
                    controller: _emailCtrl,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                      hintText: "Enter email",
                      border: OutlineInputBorder(),
                    ),
                  ),
                  SizedBox(height: _R.sp(context, 16)),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: _savingProfile ? null : _submitProfile,
                      child: _savingProfile
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2,
                              ),
                            )
                          : const Text("Submit"),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ──────────────────────────────────────────────
  //  SEARCH HISTORY OVERLAY
  // ──────────────────────────────────────────────
  Widget _searchHistoryOverlay() {
    final topOffset = MediaQuery.of(context).padding.top + 48.0;
    return Positioned(
      top: topOffset,
      left: 0,
      right: 0,
      child: Material(
        elevation: 8,
        color: Colors.white,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(
                _R.hp(context),
                12,
                _R.hp(context),
                4,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    "Recent Searches",
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: _R.sp(context, 13),
                      color: const Color(0xFF333333),
                    ),
                  ),
                  GestureDetector(
                    onTap: _clearSearchHistory,
                    child: Text(
                      "Clear all",
                      style: TextStyle(
                        fontSize: _R.sp(context, 12),
                        color: const Color(0xFF1A5276),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _searchHistory.length,
              itemBuilder: (_, i) {
                final item = _searchHistory[i];
                return InkWell(
                  onTap: () => _performSearch(item),
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: _R.hp(context),
                      vertical: 10,
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.history, size: 16, color: Colors.grey),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            item,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: _R.sp(context, 13)),
                          ),
                        ),
                        GestureDetector(
                          onTap: () => _removeHistoryItem(item),
                          child: const Icon(
                            Icons.close,
                            size: 16,
                            color: Colors.grey,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Widget _searchBar(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(30),
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) =>
                const LocationScreen(), // 👉 your screen
          ),
        );
      },
      child: Container(
        height: 46,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.9),
          borderRadius: BorderRadius.circular(30),
        ),
        child: Row(
          children: const [
            Icon(Icons.search, color: Colors.grey),
            SizedBox(width: 8),
            Text(
              "Search PG by locality, college or office area",
              style: TextStyle(color: Colors.grey, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }

  // ══════════════════════════════════════════════════════════════════════════
  //  NAVBAR
  //  – toolbarHeight is kept small (52 px) — just the logo row.
  //  – bottom PreferredSize holds the location chip + search bar.
  //  – Every element uses _R.sp() so it scales on small phones.
  // ══════════════════════════════════════════════════════════════════════════
  Widget _headerUI() {
    final hp = _R.hp(context);

    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(hp, 50, hp, 20),
      decoration: const BoxDecoration(
        color: Color(0xFF1EB6A8), // teal bg
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(28),
          bottomRight: Radius.circular(28),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          /// 🔹 Top Row
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                "Rent it",
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
              ),
              GestureDetector(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const PgOwnerNavigationScreen(),
                    ),
                  );
                },
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.teal.shade700,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Text(
                    "Post PG",
                    style: TextStyle(color: Colors.white, fontSize: 12),
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 18),

          /// 🔍 Search Bar
          _searchBar(context),

          const SizedBox(height: 20),

          /// 🧠 Title + subtitle
          const Text(
            "PG hunting, made easy.",
            style: TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            "From budget to premium, explore PGs that match your vibe",
            style: TextStyle(color: Colors.white70, fontSize: 12),
          ),

          const SizedBox(height: 12),

          /// 🔘 Explore button
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: Colors.white),
            ),
            child: const Text("Explore", style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  // ══════════════════════════════════════════════════════════════════════════
  //  CATEGORIES
  //  LayoutBuilder derives card width from available space — no fixed sizes.
  //  Works on every phone from 320 px to 430 px without overflow.
  // ══════════════════════════════════════════════════════════════════════════
  int selectedIndex = 0; // state variable

  Widget _pgCategories() {
    final cats = [
      {
        "label": "Mens PG",
        "icon": Icons.person_outline,
        "color": Color(0xFFE3F2FD),
      },
      {
        "label": "Womens PG",
        "icon": Icons.person_2_outlined,
        "color": Color(0xFFFCE4EC),
      },
      {
        "label": "Co-living",
        "icon": Icons.groups_outlined,
        "color": Color(0xFFFFF3E0),
      },
    ];

    return Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: List.generate(cats.length, (index) {
          final c = cats[index];

          return Expanded(
            child: Container(
              margin: EdgeInsets.only(right: index != 2 ? 10 : 0),
              padding: const EdgeInsets.symmetric(vertical: 18),
              decoration: BoxDecoration(
                color: c["color"] as Color,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Column(
                children: [
                  Icon(c["icon"] as IconData, size: 26, color: Colors.black54),
                  const SizedBox(height: 8),
                  Text(
                    c["label"] as String,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
          );
        }),
      ),
    );
  }

  // ══════════════════════════════════════════════════════════════════════════
  //  RENT SECTION  +  PROPERTY CARD
  // ══════════════════════════════════════════════════════════════════════════
  Widget _rentSection() {
    final hp = _R.hp(context);
    final cardH = _R.sp(context, 232.0); // ✅ FIXED
    return Container(
      color: Colors.white,
      padding: EdgeInsets.fromLTRB(hp, 14, hp, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            "Rent Properties",
            style: TextStyle(
              fontSize: _R.sp(context, 16),
              fontWeight: FontWeight.w600,
            ),
          ),
          SizedBox(height: _R.sp(context, 12)),
          if (_loading)
            _skeletonRow(cardH)
          else if (_error != null)
            _errorWidget()
          else if (_displayed.isEmpty)
            SizedBox(
              height: cardH,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.only(bottom: 14),
                itemCount: _displayed.length > 8 ? 8 : _displayed.length,
                itemBuilder: (_, i) =>
                    _propCard(_displayed[i] as Map<String, dynamic>),
              ),
            ),
        ],
      ),
    );
  }

  Widget _propCard(Map<String, dynamic> p) {
    final image = (p["images"] as List?)?.isNotEmpty == true
        ? p["images"][0]
        : null;

    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => PropertyDetailScreen(propertyId: p["id"]),
          ),
        );
      },
      child: Container(
        width: 280, // 🔥 increased width
        margin: const EdgeInsets.only(right: 16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          color: Colors.white,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 12,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min, // 🔥 IMPORTANT FIX

          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            /// 🔹 IMAGE SECTION
            ClipRRect(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(22),
              ),
              child: Stack(
                children: [
                  /// Image
                  SizedBox(
                    height: 180, // 🔥 FIXED HEIGHT (IMPORTANT)
                    width: double.infinity,
                    child: image != null
                        ? Image.network(image, fit: BoxFit.cover)
                        : Container(color: Colors.grey.shade300),
                  ),

                  /// Gradient
                  Container(
                    height: 180,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Colors.transparent,
                          Colors.black.withOpacity(0.65),
                        ],
                        begin: Alignment.center,
                        end: Alignment.bottomCenter,
                      ),
                    ),
                  ),

                  /// 🔹 BHK badge
                  Positioned(
                    top: 12,
                    left: 12,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF00998A),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        p["bhkType"] ?? "2BHK",
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),

                  /// ❤️ Favorite
                  const Positioned(
                    top: 12,
                    right: 12,
                    child: Icon(
                      Icons.favorite_border,
                      color: Colors.white,
                      size: 22,
                    ),
                  ),

                  /// 💰 Price
                  Positioned(
                    bottom: 14,
                    left: 12,
                    child: Text(
                      "${_price(p) ?? "₹10,000"} / month",
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.normal,
                        fontSize: 18, // 🔥 bigger like image
                      ),
                    ),
                  ),
                ],
              ),
            ),

            /// 🔹 LOCATION SECTION
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              child: Row(
                children: [
                  const Icon(
                    Icons.location_on_outlined,
                    size: 18,
                    color: Colors.grey,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      _address(p),
                      style: const TextStyle(
                        color: Colors.black87,
                        fontWeight: FontWeight.normal,
                        fontSize: 14,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _rentSection1() {
    final hp = _R.hp(context);
    final cardH = _R.sp(context, 284.0); // ✅ FIXED
    return Container(
      color: Colors.white,
      padding: EdgeInsets.fromLTRB(hp, 14, hp, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            "Recommended Properties",
            style: TextStyle(
              fontSize: _R.sp(context, 16),
              fontWeight: FontWeight.w600,
            ),
          ),
          SizedBox(height: _R.sp(context, 12)),
          if (_loading)
            _skeletonRow(cardH)
          else if (_error != null)
            _errorWidget()
          else if (_displayed.isEmpty)
            SizedBox(
              height: cardH,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.only(bottom: 14),
                itemCount: _displayed.length > 8 ? 8 : _displayed.length,
                itemBuilder: (_, i) =>
                    _propCard1(_displayed[i] as Map<String, dynamic>),
              ),
            ),
        ],
      ),
    );
  }

  Widget _propCard1(Map<String, dynamic> p) {
    final image = (p["images"] as List?)?.isNotEmpty == true
        ? p["images"][0]
        : null;

    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => PropertyDetailScreen(propertyId: p["id"]),
          ),
        );
      },
      child: Container(
        width: 230, // 🔥 increased width
        margin: const EdgeInsets.only(right: 16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          color: Colors.white,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 12,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min, // 🔥 IMPORTANT FIX
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            /// 🔹 IMAGE SECTION
            ClipRRect(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(22),
              ),
              child: Stack(
                children: [
                  /// Image
                  SizedBox(
                    height: 180, // 🔥 FIXED HEIGHT (IMPORTANT)
                    width: double.infinity,
                    child: image != null
                        ? Image.network(image, fit: BoxFit.cover)
                        : Container(color: Colors.grey.shade300),
                  ),

                  /// Gradient
                  Container(
                    height: 180,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Colors.transparent,
                          Colors.black.withOpacity(0.65),
                        ],
                        begin: Alignment.center,
                        end: Alignment.bottomCenter,
                      ),
                    ),
                  ),

                  /// 🔹 BHK badge
                  Positioned(
                    top: 12,
                    left: 12,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFF00998A),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        p["bhkType"] ?? "2BHK",
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),

                  /// ❤️ Favorite
                  const Positioned(
                    top: 12,
                    right: 12,
                    child: Icon(
                      Icons.favorite_border,
                      color: Colors.white,
                      size: 22,
                    ),
                  ),
                ],
              ),
            ),

            /// 🔹 LOCATION SECTION
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  /// 💰 PRICE
                  RichText(
                    text: TextSpan(
                      children: [
                        TextSpan(
                          text: _price(p) ?? "₹10,000",
                          style: const TextStyle(
                            color: Colors.black,
                            fontWeight: FontWeight.bold,
                            fontSize: 18,
                          ),
                        ),
                        const TextSpan(
                          text: " /month",
                          style: TextStyle(color: Colors.grey, fontSize: 14),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 6),

                  /// 🏠 PROPERTY TYPE
                  Text(
                    "${p["bhkType"] ?? ""} 2 BHK Apartment",
                    style: const TextStyle(
                      color: Color(0xff444444),
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                    ),
                  ),

                  const SizedBox(height: 6),

                  /// 📍 LOCATION
                  Row(
                    children: [
                      const Icon(
                        Icons.location_on_outlined,
                        size: 18,
                        color: Colors.grey,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          _address(p),
                          style: const TextStyle(
                            color: Colors.grey,
                            fontSize: 14,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ══════════════════════════════════════════════════════════════════════════
  //  SPONSORED
  // ══════════════════════════════════════════════════════════════════════════
  Widget _sponsoredSection() {
    final hp = _R.hp(context);
    final cardW = _R.sp(context, 165.0);
    final listH = _R.sp(context, 145.0);

    return Container(
      color: Colors.white,
      padding: EdgeInsets.fromLTRB(hp, 14, hp, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              // Title + AD badge — Flexible prevents overflow
              Flexible(
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        "Sponsored Properties",
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: _R.sp(context, 14.5),
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    SizedBox(width: _R.sp(context, 5)),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.amber.shade100,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: const Text(
                        "AD",
                        style: TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.bold,
                          color: Colors.amber,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                "View all →",
                style: TextStyle(
                  fontSize: _R.sp(context, 12),
                  color: const Color(0xFF1A5276),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          Text(
            "Handpicked for you",
            style: TextStyle(fontSize: _R.sp(context, 11), color: Colors.grey),
          ),
          SizedBox(height: _R.sp(context, 10)),
          SizedBox(
            height: listH,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              itemCount: 4,
              itemBuilder: (_, i) => Container(
                width: cardW,
                margin: const EdgeInsets.only(right: 12),
                decoration: BoxDecoration(
                  color: Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.grey.shade200),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.apartment_outlined,
                      color: Colors.grey.shade400,
                      size: _R.sp(context, 32),
                    ),
                    SizedBox(height: _R.sp(context, 6)),
                    Text(
                      "Property ${i + 1}",
                      style: TextStyle(
                        fontSize: _R.sp(context, 12),
                        color: Colors.grey.shade500,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ══════════════════════════════════════════════════════════════════════════
  //  BUDGET  — 2 columns on mobile
  // ══════════════════════════════════════════════════════════════════════════
  Widget _budgetSection() {
    final budgets = [
      {
        "label": "Under ₹10K",
        "sub": "Budget-friendly picks",
        "range": "0-10000",
        "img": "assets/apartment/10Kapartment.jpg",
      },
      {
        "label": "₹10K – ₹20K",
        "sub": "Mid-range comfort",
        "range": "10000-20000",
        "img": "assets/apartment/20aboveprice.jpg",
      },
      {
        "label": "Above ₹20K",
        "sub": "Premium homes",
        "range": "20000-99999999",
        "img": "assets/apartment/20avgapartment.jpg",
      },
    ];

    final hp = _R.hp(context);

    return Container(
      color: Colors.white,
      padding: EdgeInsets.fromLTRB(hp, 14, 0, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsets.only(right: hp),
            child: Text(
              "Select Budget",
              style: TextStyle(
                fontSize: _R.sp(context, 15),
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          SizedBox(height: 12),

          // 🔥 Horizontal Scroll Cards
          SizedBox(
            height: 150,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              itemCount: budgets.length,
              itemBuilder: (context, index) {
                final b = budgets[index];

                return GestureDetector(
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => AllPropertiesScreen(
                        queryParams: {"budget": b["range"]!},
                      ),
                    ),
                  ),
                  child: Container(
                    width: 240,
                    margin: EdgeInsets.only(right: 12),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                      image: DecorationImage(
                        image: AssetImage(b["img"]!),
                        fit: BoxFit.cover,
                      ),
                    ),
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(18),
                        gradient: LinearGradient(
                          colors: [
                            Colors.black.withOpacity(0.6),
                            Colors.transparent,
                          ],
                          begin: Alignment.bottomLeft,
                          end: Alignment.topRight,
                        ),
                      ),
                      padding: EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Text(
                            b["label"]!,
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: _R.sp(context, 16),
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          SizedBox(height: 4),
                          Text(
                            b["sub"]!,
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: _R.sp(context, 11),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  // ══════════════════════════════════════════════════════════════════════════
  //  OWNER CTA
  // ══════════════════════════════════════════════════════════════════════════
  Widget _ownerCTA() {
    final hp = _R.hp(context);

    return Container(
      margin: EdgeInsets.symmetric(horizontal: hp),
      padding: EdgeInsets.all(_R.sp(context, 20)),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF00998A), Color(0xFF007A6D)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          /// 🔹 LEFT CONTENT
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "Are you a property owner?",
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: _R.sp(context, 15),
                    fontWeight: FontWeight.w700,
                  ),
                ),

                SizedBox(height: _R.sp(context, 10)),

                /// Bullet points
                _bullet("Zero brokerage"),
                _bullet("On-demand assistance"),

                SizedBox(height: _R.sp(context, 14)),

                /// 🔹 BUTTON (pill style)
                GestureDetector(
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const DashboardPage()),
                  ),
                  child: Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: _R.sp(context, 18),
                      vertical: _R.sp(context, 10),
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(30),
                    ),
                    child: Text(
                      "Post Property",
                      style: TextStyle(
                        color: const Color(0xFF00998A),
                        fontWeight: FontWeight.w600,
                        fontSize: _R.sp(context, 13),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          /// 🔹 RIGHT ICON (illustration style)
          Container(
            width: 140,
            height: 140,

            child: Padding(
              padding: const EdgeInsets.all(2),
              child: SvgPicture.asset(
                "assets/apartment_icon.svg", // 🔥 your SVG path
                color: Colors.white70, // optional tint
                fit: BoxFit.contain,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 🔹 Bullet widget
  Widget _bullet(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          const Text("• ", style: TextStyle(color: Colors.white, fontSize: 16)),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(color: Colors.white70, fontSize: 14),
            ),
          ),
        ],
      ),
    );
  }

  // ══════════════════════════════════════════════════════════════════════════
  //  BHK CONFIG
  //  LayoutBuilder → chip width always fills available space.
  //  FittedBox inside → text never overflows on small phones.
  // ══════════════════════════════════════════════════════════════════════════
  Widget _configSection() {
    final hp = _R.hp(context);

    final bhkList = [
      {"label": "1 BHK", "img": "assets/bhk/1bhk.jpg"},
      {"label": "2 BHK", "img": "assets/bhk/2BHK.jpg"},
      {"label": "3 BHK", "img": "assets/bhk/3bhk.jpg"},
    ];

    return Container(
      color: Colors.white,
      padding: EdgeInsets.fromLTRB(hp, 14, 0, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsets.only(right: hp),
            child: Text(
              "Select BHK",
              style: TextStyle(
                fontSize: _R.sp(context, 16),
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          SizedBox(height: 12),

          // 🔥 Horizontal Scroll Cards
          SizedBox(
            height: 130,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              itemCount: bhkList.length,
              itemBuilder: (context, index) {
                final b = bhkList[index];

                return GestureDetector(
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => AllPropertiesScreen(
                        queryParams: {"bhk": b["label"]!},
                      ),
                    ),
                  ),
                  child: Container(
                    width: 140,
                    margin: EdgeInsets.only(right: 12),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                      image: DecorationImage(
                        image: AssetImage(b["img"]!),
                        fit: BoxFit.cover,
                      ),
                    ),
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(18),
                        gradient: LinearGradient(
                          colors: [
                            Colors.black.withOpacity(0.5),
                            Colors.transparent,
                          ],
                          begin: Alignment.bottomLeft,
                          end: Alignment.topRight,
                        ),
                      ),
                      alignment: Alignment.bottomLeft,
                      padding: EdgeInsets.all(12),
                      child: Text(
                        b["label"]!,
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: _R.sp(context, 14),
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _pgSection() {
    final hp = _R.hp(context);

    return Container(
      color: Colors.white,
      padding: EdgeInsets.fromLTRB(hp, 14, 0, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsets.only(right: hp),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  "PG Near You",
                  style: TextStyle(
                    fontSize: _R.sp(context, 16),
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text("See all →", style: TextStyle(color: Colors.teal)),
              ],
            ),
          ),

          SizedBox(height: 10),

          /// 🔥 Filter Chips (optional)
          SizedBox(
            height: 36,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: ["Male", "Female", "Co-living", "With Food"]
                  .map(
                    (f) => Container(
                      margin: EdgeInsets.only(right: 8),
                      padding: EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: Color(0xffF0F0F0),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: Color(0xffE0E0E0), width: 1),
                      ),
                      child: Text(f),
                    ),
                  )
                  .toList(),
            ),
          ),

          SizedBox(height: 12),

          /// 🔥 PG Cards
          FutureBuilder<List<PGModel>>(
            future: fetchPGs(),
            builder: (context, snapshot) {
              if (!snapshot.hasData) {
                return SizedBox(
                  height: 180,
                  child: Center(child: CircularProgressIndicator()),
                );
              }

              final list = snapshot.data!;

              return SizedBox(
                height: 210,
                child: ListView.builder(
                  scrollDirection: Axis.horizontal,
                  itemCount: list.length,
                  itemBuilder: (context, index) {
                    final pg = list[index];

                    return Container(
                      width: 260,
                      margin: EdgeInsets.only(right: 12),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(18),
                        boxShadow: [
                          BoxShadow(blurRadius: 6, color: Colors.black12),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          /// IMAGE
                          Stack(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.vertical(
                                  top: Radius.circular(18),
                                ),
                                child: Image.network(
                                  getImageUrl(pg.images),
                                  height: 130,
                                  width: double.infinity,
                                  fit: BoxFit.cover,

                                  // 🔥 Loading
                                  loadingBuilder: (context, child, progress) {
                                    if (progress == null) return child;
                                    return Container(
                                      height: 130,
                                      width: double.infinity,
                                      alignment: Alignment.center,
                                      child: CircularProgressIndicator(),
                                    );
                                  },

                                  // 🔥 Error fallback
                                  errorBuilder: (context, error, stackTrace) {
                                    return Container(
                                      height: 130,
                                      width: double.infinity,
                                      color: Colors.grey.shade300,
                                      child: Icon(
                                        Icons.image,
                                        color: Colors.grey,
                                      ),
                                    );
                                  },
                                ),
                              ),

                              /// TAG (Single / Sharing)
                              Positioned(
                                top: 10,
                                left: 10,
                                child: Container(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Color(0xff7C3AED),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    pg.sharingType ?? "Single",
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 11,
                                    ),
                                  ),
                                ),
                              ),

                              /// PRICE
                              Positioned(
                                bottom: 10,
                                left: 10,
                                child: Text(
                                  "₹${pg.rent.toInt()} /mo",
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14,
                                  ),
                                ),
                              ),
                            ],
                          ),

                          /// DETAILS
                          Padding(
                            padding: EdgeInsets.all(10),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (pg.foodIncluded)
                                  Row(
                                    children: [
                                      Icon(
                                        Icons.restaurant,
                                        size: 14,
                                        color: Colors.orange,
                                      ),
                                      SizedBox(width: 4),
                                      Text("With Food"),
                                    ],
                                  ),

                                SizedBox(height: 6),

                                Row(
                                  children: [
                                    Icon(
                                      Icons.location_on,
                                      size: 14,
                                      color: Colors.grey,
                                    ),
                                    SizedBox(width: 4),
                                    Expanded(
                                      child: Text(
                                        pg.location,
                                        style: TextStyle(fontSize: 12),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _skeletonRow(double h) => SizedBox(
    height: h,
    child: ListView.builder(
      scrollDirection: Axis.horizontal,
      itemCount: 3,
      itemBuilder: (_, __) => Container(
        width: _R.sp(context, 220),
        margin: const EdgeInsets.only(right: 12),
        decoration: BoxDecoration(
          color: Colors.grey.shade200,
          borderRadius: BorderRadius.circular(14),
        ),
      ),
    ),
  );

  Widget _errorWidget() => Container(
    padding: EdgeInsets.all(_R.sp(context, 12)),
    decoration: BoxDecoration(
      color: const Color(0xFFFFF3E0),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      children: [
        const Icon(Icons.warning_amber_rounded, color: Colors.orange, size: 20),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            "Could not load properties.\n$_error",
            style: const TextStyle(fontSize: 12, color: Colors.orange),
          ),
        ),
        TextButton(
          onPressed: _fetchAll,
          child: const Text(
            "Retry",
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
        ),
      ],
    ),
  );
}

class PGModel {
  final int id;
  final double rent;
  final bool foodIncluded;
  final String location;
  final List<dynamic> images;
  final String? sharingType;

  PGModel({
    required this.id,
    required this.rent,
    required this.foodIncluded,
    required this.location,
    required this.images,
    this.sharingType,
  });

  factory PGModel.fromJson(Map<String, dynamic> json) {
    return PGModel(
      id: json["id"],
      rent: (json["rent"] ?? 0).toDouble(),
      foodIncluded: json["foodIncluded"] ?? false,
      location: json["locality"] ?? json["location"] ?? "",
      images: json["images"] ?? [],
      sharingType: json["sharingType"] != null
          ? json["sharingType"]["type"] ?? "Single"
          : "Single",
    );
  }
}
