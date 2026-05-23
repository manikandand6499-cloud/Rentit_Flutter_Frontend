// rental_home.dart

import 'dart:async';
import 'dart:convert';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:rentit/Search/Search.dart';
import 'package:rentit/Search/SearchModel.dart';
import 'package:rentit/ViewDetailsPages/ApartmentViewDetails/ApartmentViewDetails.dart';
import 'package:rentit/ViewDetailsPages/Commercial/CommercialViewDetails.dart';
import 'package:rentit/ViewDetailsPages/FlatmateViewDetails/FlatmateViewDetails.dart';
import 'package:rentit/screen/LocationApi.dart';
import 'package:rentit/screen/account_screen.dart';
import 'package:rentit/screen/location_service.dart';
import 'package:rentit/screen/nav/mainnavigationscreen.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:rentit/Locations/LocationScreen.dart';
import 'package:rentit/screen/nav/pg_owner_navigation_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:rentit/main/PropertyDetails.dart';
import 'package:rentit/main/ViewAllpropertys.dart';
import 'package:rentit/main/DashboardScreen.dart';

// ─── Constants ────────────────────────────────────────────────────────────────
const String _kBaseUrl = "http://10.128.3.103:5000";
const String _kSearchHistoryKey = "search_history";
const int _kMaxHistory = 8;

const Color kPrimary = Color(0xFF2f4352);
const Color kPrimaryDark = Color(0xFF0D9488);
const Color kPrimaryLight = Color(0xFFE6FAF8);
const Color kText = Color(0xFF1A1A2E);
const Color kText2 = Color(0xFF4B5563);
const Color kText3 = Color(0xFF9CA3AF);
const Color kBorder = Color(0xFFE5E7EB);
const Color kBg = Color(0xFFFfffff);
const Color kRed = Color(0xFFEF4444);
const Color kBlue = Color(0xFF3B82F6);
const Color kPurple = Color(0xFF7C3AED);
const Color kOrange = Color(0xFFF97316);

// ─── Helpers ──────────────────────────────────────────────────────────────────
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

double? _minRent(Map p) {
  final roomType = p["roomType"];
  if (roomType is List && roomType.isNotEmpty) {
    final rents =
        roomType
            .map((r) => double.tryParse(r["rent"]?.toString() ?? "") ?? 0.0)
            .where((r) => r > 0)
            .toList()
          ..sort();
    if (rents.isNotEmpty) return rents.first;
  }
  if (roomType is String) {
    try {
      final parsed = jsonDecode(roomType);
      if (parsed is List && parsed.isNotEmpty) {
        final rents =
            parsed
                .map((r) => double.tryParse(r["rent"]?.toString() ?? "") ?? 0.0)
                .where((r) => r > 0)
                .toList()
              ..sort();
        if (rents.isNotEmpty) return rents.first;
      }
    } catch (_) {}
  }
  final direct = p["rent"] ?? p["expectedRent"];
  if (direct != null) return double.tryParse(direct.toString());
  return null;
}

String _priceLabel(Map p) {
  final r = _minRent(p);
  if (r == null || r <= 0) return "₹0";
  return "₹${_inr(r.toInt())}";
}

String _address(Map p) {
  final parts = [p["locality"], p["street"], p["city"]]
      .where((e) => e != null && "$e".trim().isNotEmpty)
      .map((e) => "$e".trim())
      .toList();
  return parts.isNotEmpty ? parts.join(", ") : (p["city"] ?? "");
}

String _addressFull(Map p) {
  final parts = [p["locality"], p["landmark"], p["city"]]
      .where((e) => e != null && "$e".trim().isNotEmpty)
      .map((e) => "$e".trim())
      .toList();
  return parts.isNotEmpty ? parts.join(", ") : (p["street"] ?? "");
}

String _imageUrl(String? url) {
  if (url == null || url.isEmpty) {
    return "https://via.placeholder.com/400x300"; // fallback
  }

  // 🔥 if backend gives relative path
  if (url.startsWith("/")) {
    return "http://10.128.3.103:5000$url";
  }

  return url;
}

List<dynamic> _parseJson(dynamic val) {
  if (val == null) return [];
  if (val is List) return val;
  if (val is Map) return val.values.toList();
  try {
    final p = jsonDecode(val.toString());
    return p is List ? p : [];
  } catch (_) {
    return [];
  }
}

String? _jsonText(dynamic val) {
  if (val == null) return null;
  if (val is String) return val;
  final arr = _parseJson(val);
  return arr.isNotEmpty ? arr.join(", ") : null;
}

bool _hasAmenity(Map p, String kw) {
  final joined = [
    ..._parseJson(p["societyAmenities"]),
    ..._parseJson(p["amenities"]),
  ].join(" ").toLowerCase();
  return joined.contains(kw.toLowerCase());
}

String _timeAgo(String? d) {
  if (d == null) return "";
  try {
    final diff = DateTime.now().difference(DateTime.parse(d));
    final days = diff.inDays;
    if (days == 0) return "Today";
    if (days == 1) return "1 day ago";
    if (days < 7) return "$days days ago";
    if (days < 30) {
      final w = (days / 7).floor();
      return "$w week${w > 1 ? 's' : ''} ago";
    }
    final m = (days / 30).floor();
    return "$m month${m > 1 ? 's' : ''} ago";
  } catch (_) {
    return "";
  }
}

// ─── PGModel ──────────────────────────────────────────────────────────────────
// PG model la JSON fields parse pannum code
// type 'String' is not a subtype of Map<String, dynamic>
// error fix

class PGModel {
  final int id;
  final String propertyName;
  final String locality;
  final List<String> roomType;
  final List<String> foodType;
  final List<String> pgAmenities;
  final List<String> preferredTenant;
  final List<String> preferredGuests;
  final List<String> restrictions;
  final List<String> images;

  PGModel({
    required this.id,
    required this.propertyName,
    required this.locality,
    required this.roomType,
    required this.foodType,
    required this.pgAmenities,
    required this.preferredTenant,
    required this.preferredGuests,
    required this.restrictions,
    required this.images,
  });

  /// Handles:
  /// - null
  /// - List<dynamic>
  /// - JSON String
  static List<String> _parseList(dynamic value) {
    if (value == null) return [];

    // Already List
    if (value is List) {
      return value.map((e) => e.toString()).toList();
    }

    // JSON String => '["WiFi","AC"]'
    if (value is String) {
      try {
        final decoded = jsonDecode(value);
        if (decoded is List) {
          return decoded.map((e) => e.toString()).toList();
        }
      } catch (_) {
        // Plain String => "WiFi"
        return [value];
      }
    }

    return [];
  }

  factory PGModel.fromJson(Map<String, dynamic> json) {
    return PGModel(
      id: json['id'] ?? 0,
      propertyName: json['propertyName'] ?? '',
      locality: json['locality'] ?? '',

      roomType: _parseList(json['roomType']),
      foodType: _parseList(json['foodType']),
      pgAmenities: _parseList(json['pgAmenities']),
      preferredTenant: _parseList(json['preferredTenant']),
      preferredGuests: _parseList(json['preferredGuests']),
      restrictions: _parseList(json['restrictions']),
      images: _parseList(json['images']),
    );
  }
}
// ══════════════════════════════════════════════════════════════════════════════
//  RentHomeScreen
// ══════════════════════════════════════════════════════════════════════════════
class RentHomeScreen extends StatefulWidget {
  const RentHomeScreen({super.key});

  @override
  State<RentHomeScreen> createState() => _RentHomeScreenState();
}

class _RentHomeScreenState extends State<RentHomeScreen> {
  
  
  int _navIndex = 0;

  // data
  List<dynamic> _allProps = [];
  bool _loading = true;
  String? _error;
  final GlobalKey _locationKey = GlobalKey();
  String selectedChip = "All";
  Timer? _openTimer;
  Timer? _closeTimer;
  // search
  final _searchCtrl = TextEditingController();
  final _searchFocus = FocusNode();
  bool _showHistory = false;
  List<String> _history = [];
  bool _isHomeScreenActive = false;
  // ── FIX: Single flag to track if city has been fetched ──────────────────────
  bool _cityLoaded = false;

  // ── FIX: Normalised current city (lowercase, trimmed) for comparison ────────
  String? _currentCityNormalised;
  bool _dropdownShownOnce = false;
  bool _isDropdownOpen = false;
  // All available cities to show in "Explore More Areas"
  static const List<String> _allExploreCities = [
    "Chennai",
    "Bangalore",
    "Coimbatore",
    "Hyderabad",
  ];

  // ── profile popup
  bool _showProfilePopup = false;
  bool _savingProfile = false;
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  Future<List<dynamic>>? _recommendedFuture;
  // saved map for food cards
  final Map<String, bool> _saved = {};

  String selectedCity = "Chennai";

  final List<String> cities = [
    "Chennai",
    "Bangalore",
    "Coimbatore",
    "Hyderabad",
  ];

  final Map<String, String> cityImages = {
    "chennai": "assets/chennaiimage.png",
    "bangalore": "assets/bangalorecity.png",
    "coimbatore": "assets/coimimage.png",
    "hyderabad": "assets/hyderbadcity.png",
  };

  // ── lifecycle ───────────────────────────────────────────────────────────────
  @override
  void initState() {
    super.initState();
  WidgetsBinding.instance.addPostFrameCallback((_) {
    _initApp();
  });

    _loadSavedCity(); // ✅ ADD THIS
     _loadSavedCityThenFetch();
    // ── FIX: Call _initLocation() only ONCE — it internally calls _getUserCity()
    // _initLocation();
    _recommendedFuture = fetchRecommended();
    _openTimer?.cancel(); // 🔥 cancel open
    _closeTimer?.cancel(); // 🔥 cancel close
    _loadHistory();
    _checkProfile();
    _searchFocus.addListener(() {
      if (_searchFocus.hasFocus && _history.isNotEmpty) {
        setState(() => _showHistory = true);
      } else if (!_searchFocus.hasFocus) {
        Future.delayed(const Duration(milliseconds: 180), () {
          if (mounted) setState(() => _showHistory = false);
        });
      }
    });
    _loadSavedCityThenFetch(); // ✅ load city then fetch data based on it
    _isHomeScreenActive = true;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      _autoShowDropdownOnce();
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _searchFocus.dispose();
    _nameCtrl.dispose();
    _emailCtrl.dispose();

    _isHomeScreenActive = false;

    // 🔥 THIS IS THE MAIN FIX
    _openTimer?.cancel();
    _closeTimer?.cancel();

    super.dispose();
  }

  Future<void> _initApp() async {
  bool ok = await _checkLocationRequired();

  if (!ok) return; // ❌ stop everything

  // ✅ ONLY if location ON
  _loadSavedCityThenFetch();
  _recommendedFuture = fetchRecommended();
}




Future<bool> _checkLocationRequired() async {
  bool serviceEnabled = await Geolocator.isLocationServiceEnabled();

  if (!serviceEnabled) {
    _showLocationDialog();
    return false;
  }

  LocationPermission permission = await Geolocator.checkPermission();

  if (permission == LocationPermission.denied) {
    permission = await Geolocator.requestPermission();
  }

  if (permission == LocationPermission.denied ||
      permission == LocationPermission.deniedForever) {
    _showLocationDialog();
    return false;
  }

  return true;
}

void _showLocationDialog() {
  if (!mounted) return;
  showDialog(
    context: context,
    barrierDismissible: false, // ❗ user escape panna mudiyathu
    builder: (_) => AlertDialog(
      title: const Text("Location Required"),
      content: const Text(
        "Location ON pannina tha app use panna mudiyum.",
      ),
      actions: [
        TextButton(
          onPressed: () async {
            await Geolocator.openLocationSettings();
          },
          child: const Text("Turn ON"),
        ),
      ],
    ),
  );
}

  Future<void> _fetchAll() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final token = await _token();

      // ✅ CORRECT ENDPOINT IS /property/all
      final res = await http.get(
        Uri.parse("$_kBaseUrl/property/all"),
        headers: {if (token != null) "Authorization": "Bearer $token"},
      );

      print("🔥 STATUS: ${res.statusCode}");
      if (!mounted) return;
      if (res.statusCode != 200) {
        throw Exception(jsonDecode(res.body)["message"] ?? "Error");
      }
      final all = jsonDecode(res.body) as List<dynamic>;
      print("🔥 LOADED: ${all.length} properties");
      if (!mounted) return;
      setState(() {
        _allProps = all;
        _loading = false;
      });
    } catch (e) {
      print("🔥 FETCHALL ERROR: $e");
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _loadSavedCityThenFetch() async {
    // Step 1: load saved city first
    final prefs = await SharedPreferences.getInstance();
    final savedCity = prefs.getString("selected_city");
    if (savedCity != null && savedCity.isNotEmpty) {
      if (mounted) setState(() => selectedCity = savedCity);
    }

    // Step 2: NOW fetch properties and recommended
    await _fetchAll();
    if (mounted) {
      setState(() {
        _recommendedFuture = fetchRecommended();
      });
    }
  }

  Future<void> _loadSavedCity() async {
    final prefs = await SharedPreferences.getInstance();

    final savedCity = prefs.getString("selected_city");

    if (savedCity != null && savedCity.isNotEmpty) {
      setState(() {
        selectedCity = savedCity;
      });
    }
  }

  void _autoShowDropdownOnce() {
    if (_dropdownShownOnce) return;

    _dropdownShownOnce = true;

    _openTimer = Timer(const Duration(seconds: 0), () {
      // 🔥 STRONG CHECK
      if (!mounted ||
          !_isHomeScreenActive ||
          !ModalRoute.of(context)!.isCurrent)
        return;

      _isDropdownOpen = true;
      _showCityDropdown();
      // 🔥 AUTO CLOSE
      _closeTimer = Timer(const Duration(seconds: 1), () {
        if (!mounted || !_isHomeScreenActive) return;

        if (_isDropdownOpen) {
          Navigator.of(context, rootNavigator: true).pop();
          _isDropdownOpen = false;
        }
      });
    });
  }

  void _s(VoidCallback fn) {
    if (mounted) setState(fn);
  }

  Future<int?> getUserId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getInt("userId"); // 🔥 you must store this at login
  }

Future<List<dynamic>> fetchRecommended() async {
  try {
    final userId = await getUserId();
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString("token");

    if (userId == null || token == null) return [];

    final url =
        "$_kBaseUrl/property/recommend/$userId?city=$selectedCity";

    print("API URL: $url");

    final res = await http.get(
      Uri.parse(url),
      headers: {
        "Authorization": "Bearer $token",
        "Content-Type": "application/json",
      },
    );

    print("STATUS: ${res.statusCode}");
    print("BODY: ${res.body}");

    if (res.statusCode == 200) {
      return jsonDecode(res.body);
    }
  } catch (e) {
    print("fetchRecommended ERROR: $e");
  }

  return [];
}

  void _showCityDropdown() {
    _isDropdownOpen = true;
    final RenderBox renderBox =
        _locationKey.currentContext!.findRenderObject() as RenderBox;

    // 🔥 Get the BOTTOM edge of the GestureDetector, not top + height
    final Offset topLeft = renderBox.localToGlobal(Offset.zero);
    final double bottomEdge = topLeft.dy + renderBox.size.height;
    final double leftEdge = topLeft.dx;

    final filteredCities = cities.where((c) => c != selectedCity).toList();

    showDialog(
      context: context,
      barrierColor: Colors.transparent,
      builder: (dialogContext) {
        return Stack(
          children: [
            // Tap outside to dismiss
            Positioned.fill(
              child: GestureDetector(
                onTap: () => Navigator.pop(dialogContext),
                behavior: HitTestBehavior.translucent,
              ),
            ),

            Positioned(
              left: leftEdge,
              top: bottomEdge - 36, // 🔥 exactly 2px below the location row
              child: Material(
                color: Colors.transparent,
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0.95, end: 1.0),
                  duration: const Duration(milliseconds: 160),
                  curve: Curves.easeOutCubic,
                  builder: (context, scale, child) => Transform.scale(
                    scale: scale,
                    alignment: Alignment.topLeft,
                    child: child,
                  ),
                  child: Container(
                    width: 170, // 🔥 perfect fit
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    decoration: BoxDecoration(
                      color: const Color(0xffFDF6F2),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: const Color(0xffE8D8CF),
                        width: 1.0,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xff21374F).withOpacity(0.10),
                          blurRadius: 16,
                          offset: const Offset(0, 6),
                        ),
                        BoxShadow(
                          color: const Color(0xff21374F).withOpacity(0.05),
                          blurRadius: 4,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
                          child: Text(
                            "SELECT CITY",
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: const Color(0xff636F7B),
                              letterSpacing: 0.8,
                            ),
                          ),
                        ),
                        const Divider(
                          height: 1,
                          thickness: 0.8,
                          color: Color(0xffE8D8CF),
                          indent: 16,
                          endIndent: 16,
                        ),
                        const SizedBox(height: 4),
                        ...filteredCities.map((city) {
                          return InkWell(
                            borderRadius: BorderRadius.circular(10),
                            splashColor: const Color(0xffF7EAE4),
                            highlightColor: const Color(0xffF0DDD5),
                            onTap: () async {
                              final prefs =
                                  await SharedPreferences.getInstance();

                              await prefs.setString(
                                "selected_city",
                                city,
                              ); // ✅ SAVE

                              setState(() {
                                selectedCity = city;
                                _recommendedFuture = fetchRecommended();
                              });

                              _isDropdownOpen = false;
                              Navigator.pop(dialogContext);
                            },
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 12,
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    height: 7,
                                    width: 7,
                                    decoration: const BoxDecoration(
                                      color: Color(0xFFF7F1EE),
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      city,
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w500,
                                        color: Color(0xff21374F),
                                      ),
                                    ),
                                  ),
                                  const Icon(
                                    Icons.arrow_forward_ios_rounded,
                                    size: 11,
                                    color: Color(0xff9BAAB8),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }),
                        const SizedBox(height: 4),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  // ── data ────────────────────────────────────────────────────────────────────
  Future<String?> _token() async =>
      (await SharedPreferences.getInstance()).getString("token");

  List<dynamic> get _pgOnly => _allProps.where((p) {
    final t = (p as Map)["propertyType"]?.toString().toLowerCase() ?? "";
    return t == "pg" || t.contains("pg");
  }).toList();

  List<dynamic> _pgForGender(String g) => _pgOnly.where((p) {
    final raw =
        (p as Map)["gender"]?.toString().toLowerCase() ??
        (p)["preferredTenant"]?.toString().toLowerCase() ??
        "";
    if (g == "boys") {
      return (raw.contains("boy") || raw.contains("male")) &&
          !raw.contains("female");
    }
    if (g == "girls") return raw.contains("girl") || raw.contains("female");
    return true;
  }).toList();

  bool _hasFoodType(Map p) {
    final food = p["foodType"];
    if (food == null) return false;

    try {
      final f = food is Map ? food : jsonDecode(food.toString());

      if (f is! Map) return false;

      return (f["breakfast"] == true ||
          f["lunch"] == true ||
          f["dinner"] == true);
    } catch (_) {
      return false;
    }
  }

  List<dynamic> get _withFood =>
      _pgOnly.where((p) => _hasFoodType(p as Map)).toList();

  String _foodLabel(Map p) {
    final food = p["foodType"];
    if (food == null) return "With Food";
    try {
      Map<String, dynamic> f;
      if (food is Map) {
        f = Map<String, dynamic>.from(food);
      } else {
        final decoded = jsonDecode(food.toString());
        if (decoded is! Map) return "With Food";
        f = Map<String, dynamic>.from(decoded);
      }
      final parts = <String>[];
      if (f["breakfast"] == true) parts.add("Breakfast");
      if (f["lunch"] == true) parts.add("Lunch");
      if (f["dinner"] == true) parts.add("Dinner");
      if (parts.isEmpty) return "With Food";
      if (parts.length == 3) return "All Meals";
      return parts.join(" + ");
    } catch (_) {
      return "With Food";
    }
  }

  // ── search history ──────────────────────────────────────────────────────────
  Future<void> _loadHistory() async {
    final p = await SharedPreferences.getInstance();
    _s(() => _history = p.getStringList(_kSearchHistoryKey) ?? []);
  }

  Future<void> _saveQuery(String q) async {
    if (q.trim().isEmpty) return;
    final p = await SharedPreferences.getInstance();
    List<String> h = p.getStringList(_kSearchHistoryKey) ?? [];
    h.remove(q.trim());
    h.insert(0, q.trim());
    if (h.length > _kMaxHistory) h = h.sublist(0, _kMaxHistory);
    await p.setStringList(_kSearchHistoryKey, h);
    _s(() => _history = h);
  }

  Future<void> _clearHistory() async {
    await (await SharedPreferences.getInstance()).remove(_kSearchHistoryKey);
    _s(() => _history = []);
  }

  Future<void> _removeHistoryItem(String item) async {
    final p = await SharedPreferences.getInstance();
    List<String> h = p.getStringList(_kSearchHistoryKey) ?? [];
    h.remove(item);
    await p.setStringList(_kSearchHistoryKey, h);
    _s(() => _history = h);
  }

  void _performSearch(String val) {
    if (val.trim().isEmpty) return;
    _saveQuery(val.trim());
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

  // ── profile ─────────────────────────────────────────────────────────────────
  Future<void> _checkProfile() async {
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
    } catch (_) {}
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
        ).showSnackBar(const SnackBar(content: Text("Profile updated ✓")));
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

  // ── FIX: _getUserCity — fetches city from /user/me and stores normalised ────
  // Called only from _initLocation(), never called directly anywhere else.
  Future<void> _getUserCity() async {
    try {
      final token = await _token();
      if (token == null) {
        // No token — mark as loaded so the section renders with all cities
        if (mounted) setState(() => _cityLoaded = true);
        return;
      }

      final res = await http.get(
        Uri.parse("$_kBaseUrl/user/me"),
        headers: {"Authorization": "Bearer $token"},
      );

      print("USER API RESPONSE: ${res.body}");

      if (!mounted) return;

      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        final rawCity = data["city"]?.toString().trim() ?? "";
        setState(() {
          // ── FIX: store both the raw value and the normalised (lowercase)
          //         version so the comparison in _buildExploreAreas is robust.
          _currentCityNormalised = rawCity.toLowerCase();
          _cityLoaded = true;
        });
        print(
          "✅ CURRENT CITY SET: $rawCity (normalised: $_currentCityNormalised)",
        );
      } else {
        // Non-200 — still mark loaded so UI doesn't stay in shimmer forever
        setState(() => _cityLoaded = true);
      }
    } catch (e) {
      print("_getUserCity error: $e");
      // On error mark as loaded — fall back to showing all cities
      if (mounted) setState(() => _cityLoaded = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kBg,
      body: GestureDetector(
        onTap: () => _searchFocus.unfocus(),
        child: Stack(
          children: [
            CustomScrollView(
              slivers: [
                SliverToBoxAdapter(child: _buildHeader()),
                SliverToBoxAdapter(
                  child: Column(
                    children: [
                      _buildRecommended(),
                      _buildBanner(),
                      _buildWhyRentit(),
                      const SizedBox(height: 8),
                      _buildBudgetSection(),
                      // const SizedBox(height: 8),
                      // _buildAllPGsHorizontal(),

                      // _buildInstantMoveIn(),
                      _buildSharingType(),
                      const SizedBox(height: 8),
                      _buildPgWithFood(),
                      const SizedBox(height: 8),
                      _buildPopularRightNow(),
                      const SizedBox(height: 8),
                      _buildExploreAreas(),
                      SizedBox(
                        height: 24 + MediaQuery.of(context).padding.bottom,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (_showHistory && _history.isNotEmpty) _buildHistoryOverlay(),
            if (_showProfilePopup) _buildProfilePopup(),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      width: double.infinity,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Color(0xffF7EAE4), // 🔝 top color
            Color(0xffFBFDFC), // 🔻 bottom color
          ],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
        borderRadius: BorderRadius.only(
          bottomLeft: Radius.circular(28),
          bottomRight: Radius.circular(28),
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 🔥 ROW 1: Rentit title + List Property button
              Row(
      children: [

        Image.asset(
          "assets/rentit_logo.png",
          height: 30,
          fit: BoxFit.contain,
        ),
                  const Spacer(),
                  

                  // "+ List Property" outlined pill button
                  OutlinedButton.icon(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const PgOwnerNavigationScreen(),
                        ),
                      );
                    },
                    icon: const Icon(
                      CupertinoIcons.add,
                      size: 16,
                      color: Color(0xff1A1A1A),
                    ),
                    label: const Text(
                      "List Property",
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: Color(0xff1B3653),
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(
                        color: Color(0xff636F7B),
                        width: 1.2,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(30),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 8,
                      ),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 12),

              // 📍 ROW 2: Location (left) + Notification badge + Heart + Person (right)
              Row(
                children: [
                  // Location
                  GestureDetector(
                    key:
                        _locationKey, // 🔥 key must be HERE, on the GestureDetector only
                    onTap: _showCityDropdown,
                    child: Row(
                      children: [
                        Icon(
                          CupertinoIcons.location_solid,
                          size: 20,
                          color: Color(0xff1A1A1A),
                        ),
                        const SizedBox(width: 4),

                        RichText(
                          text: TextSpan(
                            children: [
                              const TextSpan(
                                text: "Search in ",
                                style: TextStyle(
                                  color: Colors.black,
                                  fontSize: 13,
                                ),
                              ),
                              TextSpan(
                                text: selectedCity,
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.black,
                                ),
                              ),
                            ],
                          ),
                        ),

                        Icon(
                          (Icons.keyboard_arrow_down),
                          size: 20,
                          color: Color(0xff1A1A1A),
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),

                  GestureDetector(
                    onTap: () {
                      Navigator.pushAndRemoveUntil(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const MainNavigationScreen(
                            initialIndex: 2,
                          ), // ✅ Chat tab
                        ),
                        (route) => false,
                      );
                    },
                    child: const Icon(
                      CupertinoIcons.heart,
                      size: 24,
                      color: Color(0xff1A1A1A),
                    ),
                  ),

                  const SizedBox(width: 16),

                  // 👤 Person avatar
                  IconButton(
                    icon: const Icon(
                      CupertinoIcons.person,
                      size: 24,
                      color: Color(0xff1A1A1A),
                    ),
                    onPressed: () {
                      Navigator.pushAndRemoveUntil(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const AccountScreen(),
                        ),
                        (route) => false,
                      );
                    },
                  ),
                  // Container(
                  //   height: 28,
                  //   width: 28,
                  //   decoration: BoxDecoration(
                  //     shape: BoxShape.circle,
                  //     border: Border.all(
                  //       color: const Color(0xff1A1A1A),
                  //       width: 1.2,
                  //     ),
                  //   ),
                  //   child: const Icon(
                  //     CupertinoIcons.person,
                  //     size: 24,
                  //     color: Color(0xff1A1A1A),
                  //   ),
                  // ),
                ],
              ),

              const SizedBox(height: 14),

              // 🔍 ROW 3: Search bar + Filter button
              Row(
                children: [
                  // Search bar
                  Expanded(
  child: Material(
    color: Colors.transparent,
    child: InkWell(
      borderRadius: BorderRadius.circular(30),
onTap: () {
  Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => SearchScreen(
        // Empty search filter model
        initial: SearchModel(),

        // Pass all loaded properties from RentHomeScreen
        allProperties: _allProps,

        // When user taps Apply in SearchScreen
        onApply: (filter) {
          Navigator.pushReplacementNamed(
            context,
            '/properties',
            arguments: filter.toQueryParams(),
          );
        },
      ),
    ),
  );
},
      child: Container(
        height: 46,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(30),
        ),
        child: Row(
          children: const [
            Icon(
              CupertinoIcons.search,
              color: Colors.grey,
              size: 20,
            ),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                "Search PGs, areas or localities",
                style: TextStyle(
                  color: Colors.grey,
                  fontSize: 13,
                ),
              ),
            ),
            SizedBox(
              height: 20,
              child: VerticalDivider(
                color: Colors.grey,
                thickness: 0.8,
                width: 16,
              ),
            ),
            Icon(
              CupertinoIcons.mic,
              color: Colors.grey,
              size: 20,
            ),
          ],
        ),
      ),
    ),
  ),
),
                  
                  const SizedBox(width: 10),

                ],
              ),

              const SizedBox(height: 16),

              // 🔥 ROW 4: Category chips + dark QR-like button at end
              SizedBox(
                height: 90,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    

                 
_chip(
  "Apartments",
  CupertinoIcons.building_2_fill,
  const Color(0xffE67E22),

  onTap: () {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const ApartmentPropertiesScreen(),
      ),
    );
  },
),
_chip(
  "Commercial",
  CupertinoIcons.building_2_fill,
  const Color(0xffE67E22),

  onTap: () {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const CommercialPropertiesScreen(),
      ),
    );
  },
),
// ✅ Navigate code

// rental_home.dart

_chip(
  "Flatmates",
  CupertinoIcons.building_2_fill,
  const Color(0xffE67E22),
  onTap: () {
    print("🔥 Flatmates chip clicked");

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const FlatmateViewDetailsScreen(),
      ),
    );
  },
),
_chip(
  "PG",
  CupertinoIcons.building_2_fill,
  const Color(0xffE67E22),

  onTap: () {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const AllPropertiesScreen(),
      ),
    );
  },
),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  

 Widget _chip(
  String title,
  IconData icon,
  Color iconColor, {
  Map<String, String>? query,
  VoidCallback? onTap, // ✅ ADD THIS
}) {
  return GestureDetector(
    onTap: onTap ??
        () {
          setState(() => selectedChip = title);

          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
              builder: (_) => AllPropertiesScreen(
                queryParams: query ?? {},
              ),
            ),
          );
        },

    child: Container(
      width: 78,
      margin: const EdgeInsets.only(right: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            height: 36,
            width: 36,
            decoration: BoxDecoration(
              color: iconColor.withOpacity(0.12),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 20, color: iconColor),
          ),
          const SizedBox(height: 6),
          Text(
            title,
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w500,
              color: Color(0xff2C3E50),
            ),
          ),
        ],
      ),
    ),
  );
}

  // ─── RECOMMENDED PGs ───────────────────────────────────────────────────────
  Widget _buildRecommended() {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 🔥 HEADER
          Row(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    "Recommended for you",
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                      color: kText,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    "Based on your search & preferences",
                    style: TextStyle(fontSize: 12, color: kText3),
                  ),
                ],
              ),
              const Spacer(),
              GestureDetector(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => const AllPropertiesScreen(),
                    ),
                  );
                },
                child: Row(
                  children: const [
                    Text(
                      "See all",
                      style: TextStyle(
                        color: Color(0xff6B7280),
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    SizedBox(width: 4),
                    Icon(
                      CupertinoIcons.chevron_right, // ✅ iOS style arrow
                      size: 16,
                      color: Color(0xff6B7280),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          // 🔥 LIST
          Container(
            height: 240, // 🔥 slightly bigger for premium card
            color: Colors.white, // ✅ correct place for background color
            child: FutureBuilder<List<dynamic>>(
              future: _recommendedFuture,
              builder: (context, snapshot) {
                // 🔥 LOADING
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return _shimmerCard(double.infinity, 220);
                }

                final data = snapshot.data ?? [];

                // 🔥 EMPTY
                if (data.isEmpty) {
                  return _emptyPlaceholder(150);
                }

                // 🔥 LIST
                return ListView.separated(
                  padding: const EdgeInsets.symmetric(horizontal: 0),
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(), // 🔥 smooth iOS feel
                  itemCount: data.length,
                  separatorBuilder: (_, __) =>
                      const SizedBox(width: 4), // 🔥 gap
                  itemBuilder: (_, i) {
                    return _recommendedCardPremium(data[i]);
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  List<String> _getAmenities(Map p) {
    final raw = p["pgAmenities"];

    if (raw == null) return [];

    try {
      final Map<String, dynamic> data = raw is Map
          ? Map<String, dynamic>.from(raw)
          : jsonDecode(raw);

      return data.entries
          .where((e) => e.value == true) // ✅ ONLY TRUE
          .map((e) => _formatAmenity(e.key)) // 🔥 format name
          .toList();
    } catch (e) {
      return [];
    }
  }

  String _formatAmenity(String key) {
    switch (key.toLowerCase()) {
      case "wifi":
        return "WiFi";
      case "powerbackup":
        return "Power Backup";
      case "laundry":
        return "Laundry";
      case "lift":
        return "Lift";
      default:
        return key;
    }
  }

  Widget _recommendedCardPremium(Map<String, dynamic> p) {
    final imgs = (p["images"] as List?) ?? [];
    final imgUrl = imgs.isNotEmpty ? _imageUrl(imgs[0]) : "";
    final price = _priceLabel(p);
    final address = _address(p);
    final amenities = _getAmenities(p);
    final chips = [...amenities, if (_hasFoodType(p)) "Food"];
    return Container(
      width: 220,
      height: 240,
      margin: const EdgeInsets.only(right: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: Colors.black.withOpacity(0.08),
          width: .5,
        ), // 🔥 premium highlight
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.08),
            blurRadius: 12,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 🔥 IMAGE
          Stack(
            children: [
              ClipRRect(
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(20),
                ),
                child: imgUrl.isNotEmpty
                    ? Image.network(
                        imgUrl,
                        height: 140,
                        width: double.infinity,
                        fit: BoxFit.cover,
                      )
                    : _noImg(140),
              ),

              // 🔥 TOP BADGE
              Positioned(
                top: 10,
                left: 10,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: kPrimary,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Text(
                    "Recommended",
                    style: TextStyle(color: Colors.white, fontSize: 10),
                  ),
                ),
              ),
            ],
          ),

          // 🔥 DETAILS
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "$price / month",
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                  ),
                ),

                const SizedBox(height: 6),

                Text(
                  address,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12, color: Colors.grey),
                ),

                const SizedBox(height: 8),

                if (chips.isNotEmpty)
                  Wrap(
                    spacing: 6,
                    children: chips
                        .take(3)
                        .map((c) => _featureChip(c))
                        .toList(),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _featureChip(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.grey.shade100,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(text, style: const TextStyle(fontSize: 10)),
    );
  }

  Widget _buildBanner() {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 0),
      height: 140,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        image: const DecorationImage(
          image: AssetImage("assets/hoorror_b.png"), // 🔥 your image
          fit: BoxFit.fill,
        ),
      ),
    );
  }

  Widget _buildWhyRentit() {
    final items = [
      {
        "title": "Verified PGs",
        "subtitle": "100% verified listings",
        "icon": CupertinoIcons.xmark_shield, // ✅ outline
        "color": const Color(0xffE3F2FD),
        "iconColor": const Color(0xff1565C0),
      },
      {
        "title": "No Brokerage",
        "subtitle": "Zero hidden charges",
        "icon": CupertinoIcons.money_dollar_circle, // ✅ outline
        "color": const Color(0xffFFF3E0),
        "iconColor": const Color(0xffEF6C00),
      },
      {
        "title": "Direct Contact",
        "subtitle": "Connect directly with owner",
        "icon": CupertinoIcons.phone, // ✅ outline
        "color": const Color(0xffF3E5F5),
        "iconColor": const Color(0xff8E24AA),
      },
      {
        "title": "Easy Booking",
        "subtitle": "Hassle free experience",
        "icon": CupertinoIcons.doc_append, // ✅ outline
        "color": const Color(0xffE8F5E9),
        "iconColor": const Color(0xff2E7D32),
      },
    ];

    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            "Why Rentit?",
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: Color(0xff1A1A1A),
            ),
          ),

          const SizedBox(height: 16),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: List.generate(items.length, (i) {
              final item = items[i];

              return Expanded(
                child: Column(
                  children: [
                    Container(
                      height: 44,
                      width: 44,
                      decoration: BoxDecoration(
                        color: item["color"] as Color,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        item["icon"] as IconData,
                        color: item["iconColor"] as Color,
                        size: 22,
                      ),
                    ),

                    const SizedBox(height: 10),

                    Text(
                      item["title"] as String,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: Color(0xff1A1A1A),
                      ),
                    ),

                    const SizedBox(height: 4),

                    Text(
                      item["subtitle"] as String,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 11,
                        color: Colors.black54,
                      ),
                    ),
                  ],
                ),
              );
            }),
          ),
        ],
      ),
    );
  }

  // ─── PG BY BUDGET ──────────────────────────────────────────────────────────
  Widget _buildBudgetSection() {
    final budgets = [
      {"label": "Under ₹5K", "range": "0-5000", "image": "assets/bud1.png"},
      {
        "label": "₹5K – ₹10K",
        "range": "5000-10000",
        "image": "assets/bud22.png",
      },
      {
        "label": "₹10K – ₹20K",
        "range": "10000-20000",
        "image": "assets/bud3.png",
      },
      {"label": "₹20K+", "range": "20000-99999", "image": "assets/bud4.png"},
    ];

    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(16, 18, 0, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          /// 🔥 HEADER
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  "PG by Budget",
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: Color(0xff1A1A1A),
                  ),
                ),
                GestureDetector(
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const AllPropertiesScreen(),
                      ),
                    );
                  },
                  child: Row(
                    children: const [
                      Text(
                        "See all",
                        style: TextStyle(
                          color: Color(0xff6B7280),
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      SizedBox(width: 4),
                      Icon(
                        CupertinoIcons.chevron_right, // ✅ iOS style arrow
                        size: 16,
                        color: Color(0xff6B7280),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 14),

          /// 🔥 LIST
          SizedBox(
            height: 110,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              itemCount: budgets.length,
              itemBuilder: (_, i) {
                final b = budgets[i]; // ✅ FIX

                return GestureDetector(
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => AllPropertiesScreen(
                        queryParams: {
                          "budget": b["range"].toString(),
                          "city": selectedCity, // 🔥 ADD THIS
                        },
                      ),
                    ),
                  ),
                  child: Container(
                    width: 140,
                    margin: const EdgeInsets.only(right: 12),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      image: DecorationImage(
                        image: AssetImage(b["image"] as String),
                        fit: BoxFit.cover,
                      ),
                    ),
                    child: Stack(
                      children: [
                        /// 🔥 OVERLAY
                        Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(18),
                            gradient: LinearGradient(
                              colors: [
                                Colors.black.withOpacity(0.1),
                                Colors.black.withOpacity(0.6),
                              ],
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                            ),
                          ),
                        ),

                        /// 🔥 TEXT
                        Padding(
                          padding: const EdgeInsets.all(10),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              Text(
                                b["label"] as String, // ✅ FIX
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 4),
                              const Text(
                                "PGs available",
                                style: TextStyle(
                                  color: Colors.white70,
                                  fontSize: 11,
                                ),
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
        ],
      ),
    );
  }

  // ─── INSTANT MOVE-IN ───────────────────────────────────────────────────────
  Widget _buildInstantMoveIn() {
    final items = _pgOnly.take(5).toList();
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(16, 14, 0, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(right: 16),
            child: Text(
              "Instant Move-In",
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: kText,
              ),
            ),
          ),
          const SizedBox(height: 2),
          const Padding(
            padding: EdgeInsets.only(right: 16),
            child: Text(
              "Handpicked properties for you",
              style: TextStyle(color: kText3, fontSize: 12),
            ),
          ),
          const SizedBox(height: 12),
          if (_loading)
            _shimmerCard(280, 180)
          else if (items.isEmpty)
            _emptyPlaceholder(140)
          else
            SizedBox(
              height: 200,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.only(right: 16),
                itemCount: items.length,
                itemBuilder: (_, i) =>
                    _instantCard(items[i] as Map<String, dynamic>),
              ),
            ),
        ],
      ),
    );
  }

  Widget _instantCard(Map<String, dynamic> p) {
    final imgs = (p["images"] as List?)?.cast<dynamic>() ?? [];
    final imgUrl = imgs.isNotEmpty ? _imageUrl(imgs[0]) : "";
    final price = _priceLabel(p);
    final name = p["propertyName"]?.toString() ?? "PG";
    final addr = _address(p);
    final gender = (p["gender"] ?? p["preferredTenant"] ?? "").toString();
    final gLabel = gender.toLowerCase().contains("boy")
        ? "MENS PG"
        : gender.toLowerCase().contains("girl")
        ? "WOMENS PG"
        : "CO-LIVING";
    final hasMeals = _hasFoodType(p);

    return GestureDetector(
      onTap: () {
        final id = int.tryParse(p["id"].toString());
        if (id != null) {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => PropertyDetailScreen(propertyId: id),
            ),
          );
        }
      },
      child: Container(
        width: 240,
        margin: const EdgeInsets.only(right: 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.07),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(18),
          child: Stack(
            children: [
              imgUrl.isNotEmpty
                  ? Image.network(
                      imgUrl,
                      width: 240,
                      height: 200,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => _noImg(200),
                    )
                  : _noImg(200),
              Container(
                width: 240,
                height: 200,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      Colors.transparent,
                      Colors.black.withOpacity(0.75),
                    ],
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                  ),
                ),
              ),
              Positioned(
                top: 12,
                left: 12,
                child: Text(
                  "$price/ month",
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Positioned(
                bottom: 52,
                left: 12,
                child: Text(
                  gLabel,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Positioned(
                bottom: 34,
                left: 12,
                right: 12,
                child: Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white70, fontSize: 11),
                ),
              ),
              Positioned(
                bottom: 12,
                left: 12,
                child: Text(
                  addr,
                  style: const TextStyle(color: Colors.white60, fontSize: 10),
                ),
              ),
              if (hasMeals)
                Positioned(
                  top: 12,
                  right: 12,
                  child: _simpleBadge("With Food", kOrange),
                ),
            ],
          ),
        ),
      ),
    );
  }

  // ─── SHARING TYPE ──────────────────────────────────────────────────────────
  Widget _buildSharingType() {
    final types = [
      {
        "label": "Private room",
        "type": "Single room",
        "desc": "Solo, full comfort",
        "icon": CupertinoIcons.lock_shield,
        "iconBg": const Color(0xFFEEEDFE),
        "iconColor": const Color(0xFF534AB7),
      },
      {
        "label": "Double sharing",
        "type": "Double sharing",
        "desc": "Affordable, social",
        "icon": CupertinoIcons.person_2,
        "iconBg": const Color(0xFFE1F5EE),
        "iconColor": const Color(0xFF0F6E56),
      },
      {
        "label": "Triple sharing",
        "type": "Three sharing",
        "desc": "Budget friendly",
        "icon": CupertinoIcons.person_3,
        "iconBg": const Color(0xFFFAEEDA),
        "iconColor": const Color(0xFF854F0B),
      },
      {
        "label": "Four sharing",
        "type": "4 sharing",
        "desc": "Max savings",
        "icon": CupertinoIcons.group,
        "iconBg": const Color(0xFFFBEAF0),
        "iconColor": const Color(0xFF993556),
      },
    ];

    return Container(
      color: Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            "Sharing type",
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.bold,
              color: kText,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            "Pick what suits you best",
            style: TextStyle(
              color: Color(0xff6B7280),
              fontSize: 13,
              fontWeight: FontWeight.normal,
            ),
          ),
          const SizedBox(height: 16),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            padding: EdgeInsets.zero,
            itemCount: types.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              childAspectRatio: 1.9,
            ),
            itemBuilder: (_, i) {
              final t = types[i];
              return GestureDetector(
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => AllPropertiesScreen(
                      queryParams: {
                        "roomType": t["type"].toString(),
                        "city": selectedCity,
                      },
                    ),
                  ),
                ),
               child: Column(
  crossAxisAlignment: CrossAxisAlignment.start,
  children: [
    Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        color: t["iconBg"] as Color,
        shape: BoxShape.circle,
      ),
      child: Icon(
        t["icon"] as IconData,
        size: 18,
        color: t["iconColor"] as Color,
      ),
    ),
    const SizedBox(height: 8),   // ← REPLACE Spacer with this
    Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          t["label"].toString(),
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: Color(0xFF1A1A1A),
          ),
        ),
        const Icon(
          CupertinoIcons.chevron_right,
          size: 13,
          color: Color(0xFFB0B7C3),
        ),
      ],
    ),
    const SizedBox(height: 3),
    Text(
      t["desc"].toString(),
      style: const TextStyle(
        fontSize: 12,
        color: Color(0xFF6B7280),
      ),
    ),
  ],
),
              );
            },
          ),
        ],
      ),
    );
  }

  // ─── PG WITH FOOD ──────────────────────────────────────────────────────────
  Widget _buildPgWithFood() {
    final items = _withFood
        .where((p) => _matchesSelectedCity(p as Map))
        .toList();

    //  // BEFORE
    // final items = _withFood.where((p) {
    //   final city = (p["city"] ?? "").toString().toLowerCase().trim();
    //   final selected = selectedCity.toLowerCase().trim();
    //   return city == selected;
    // }).toList();

    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          /// 🔥 HEADER
          Row(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: const [
                  Text(
                    "PG with food",
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                  ),
                  SizedBox(height: 2),
                  Text(
                    "Meals included PGs",
                    style: TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                ],
              ),
              const Spacer(),
              GestureDetector(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => AllPropertiesScreen(
                        queryParams: {"food": "true", "city": selectedCity},
                      ),
                    ),
                  );
                },
                child: Row(
                  children: const [
                    Text(
                      "See all",
                      style: TextStyle(
                        color: Color(0xff6B7280),
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    SizedBox(width: 4),
                    Icon(
                      CupertinoIcons.chevron_right,
                      size: 16,
                      color: Color(0xff6B7280),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          /// 🔥 IMPORTANT FIX
          SizedBox(
            height: 230, // 🔥 increase height
            child: items.isEmpty
                ? _emptyPlaceholder(150)
                : ListView.separated(
                    scrollDirection: Axis.horizontal,
                    physics: const BouncingScrollPhysics(),
                    itemCount: items.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 12),
                    itemBuilder: (_, i) {
                      return _foodCardPremium(items[i]);
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _foodCardPremium(Map<String, dynamic> p) {
    final imgs = (p["images"] as List?) ?? [];
    final imgUrl = imgs.isNotEmpty ? _imageUrl(imgs[0]) : "";
    final price = _priceLabel(
      p,
    ); // ← remove the stray "final items = ..." line here
    final address = _address(p);

    return Container(
      width: 220,
      margin: const EdgeInsets.only(right: 4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.black.withOpacity(0.06)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          /// IMAGE
          Stack(
            children: [
              ClipRRect(
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(16),
                ),
                child: imgUrl.isNotEmpty
                    ? Image.network(
                        imgUrl,
                        height: 130,
                        width: double.infinity,
                        fit: BoxFit.cover,
                      )
                    : _noImg(130),
              ),

              /// FOOD BADGE
              Positioned(
                top: 10,
                left: 10,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.orange,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Text(
                    "Food Included",
                    style: TextStyle(color: Colors.white, fontSize: 10),
                  ),
                ),
              ),
            ],
          ),

          /// DETAILS
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "$price / month",
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  address,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 12, color: Colors.grey),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  bool _matchesSelectedCity(Map p) {
    final city = (p["city"] ?? p["locality"] ?? p["area"] ?? "")
        .toString()
        .toLowerCase()
        .trim();
    final selected = selectedCity.toLowerCase().trim();

    if (selected.isEmpty) return true; // show all if no city selected
    if (city.isEmpty) return true; // show if property has no city set
    if (city == selected) return true;

    const Map<String, List<String>> aliases = {
      "bangalore": ["bengaluru", "bengalore", "bangaluru", "blr"],
      "chennai": ["madras", "chennay"],
      "hyderabad": ["hyd", "hyderabad city", "secunderabad"],
      "coimbatore": ["coimbatore city", "kovai", "cbe"],
    };

    final aliasesForSelected = aliases[selected] ?? [];
    if (aliasesForSelected.contains(city)) return true;
    if (aliasesForSelected.any((a) => city.contains(a))) return true;
    if (city.contains(selected) || selected.contains(city)) return true;

    return false;
  }
  // AFTER

  Widget _buildAllPGsHorizontal() {
    final items = _pgOnly.where((p) => _matchesSelectedCity(p as Map)).toList();

    // DEBUG — remove after confirming fix
    print(
      "🏠 PGs for $selectedCity: ${items.length} / total PGs: ${_pgOnly.length}",
    );
    return Container(
      color: Colors.white,
      height: 270,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          /// 🔥 HEADER
          Row(
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    "PGs in $selectedCity",
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 2),
                  const Text(
                    "Explore all available PGs",
                    style: TextStyle(fontSize: 12, color: Colors.grey),
                  ),
                ],
              ),
              const Spacer(),
              GestureDetector(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => AllPropertiesScreen(
                        queryParams: {"city": selectedCity},
                      ),
                    ),
                  );
                },
                child: Row(
                  children: const [
                    Text(
                      "See all",
                      style: TextStyle(
                        color: Color(0xff6B7280),
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    SizedBox(width: 4),
                    Icon(
                      CupertinoIcons.chevron_right,
                      size: 16,
                      color: Color(0xff6B7280),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 14),

          /// 🔥 LIST
          SizedBox(
            height: 230,
            child: items.isEmpty
                ? _emptyPlaceholder(150)
                : ListView.separated(
                    scrollDirection: Axis.horizontal,
                    physics: const BouncingScrollPhysics(),
                    itemCount: items.length,
                    separatorBuilder: (_, __) => const SizedBox(width: 12),
                    itemBuilder: (_, i) {
                      return _recommendedCardPremium(items[i]);
                    },
                  ),
          ),
        ],
      ),
    );
  }

  // ─── POPULAR RIGHT NOW ─────────────────────────────────────────────────────
  Widget _buildPopularRightNow() {
    final items = _pgOnly.take(6).toList();
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                "Popular Right Now",
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: kText,
                ),
              ),
              GestureDetector(
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const AllPropertiesScreen(),
                  ),
                ),
                child: const Text(
                  "See all",
                  style: TextStyle(
                    color: kPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (_loading)
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              padding: EdgeInsets.zero,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: 0.72,
              ),
              itemCount: 6,
              itemBuilder: (_, __) => _shimmerCard(double.infinity, 120),
            )
          else if (items.isEmpty)
            _emptyPlaceholder(120)
          else
            GridView.builder(
              shrinkWrap: true,
              padding: EdgeInsets.zero,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: 0.72,
              ),
              itemCount: items.length,
              itemBuilder: (_, i) =>
                  _popularCard(items[i] as Map<String, dynamic>),
            ),
        ],
      ),
    );
  }

  Widget _popularCard(Map<String, dynamic> p) {
    final imgs = (p["images"] as List?)?.cast<dynamic>() ?? [];
    final imgUrl = imgs.isNotEmpty ? _imageUrl(imgs[0]) : "";
    final price = _priceLabel(p);
    final addr = _address(p);

    return GestureDetector(
      onTap: () {
        final id = int.tryParse(p["id"].toString());
        if (id != null) {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => PropertyDetailScreen(propertyId: id),
            ),
          );
        }
      },
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.06),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(14),
              ),
              child: imgUrl.isNotEmpty
                  ? Image.network(
                      imgUrl,
                      height: 90,
                      width: double.infinity,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => _noImg(90),
                    )
                  : _noImg(90),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(7, 6, 7, 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    "$price / month",
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: kText,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    addr,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 9, color: kText3),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ─── EXPLORE AREAS ─────────────────────────────────────────────────────────
  // ── FIX: Show shimmer while city is loading; once loaded, exclude the
  //         user's current city and always show exactly 3 cities. ─────────────
  Widget _buildExploreAreas() {
    final current = selectedCity.toLowerCase().trim();

    final citiesToShow = _allExploreCities
        .where((c) => c.toLowerCase().trim() != current)
        .toList();

    if (citiesToShow.isEmpty) return const SizedBox.shrink();

    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            "Explore More Areas",
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.bold,
              color: kText,
            ),
          ),

          const SizedBox(height: 4),

          const Text(
            "Explore PGs based on popular Areas",
            style: TextStyle(color: Color(0xff6B7280), fontSize: 13),
          ),

          const SizedBox(height: 14),

          Column(
            children: [
              Row(
                children: [
                  Expanded(child: _areaCard(citiesToShow[0])),
                  const SizedBox(width: 10),
                  if (citiesToShow.length > 1)
                    Expanded(child: _areaCard(citiesToShow[1])),
                ],
              ),

              const SizedBox(height: 10),

              if (citiesToShow.length > 2)
                _areaCard(citiesToShow[2], fullWidth: true),
            ],
          ),
        ],
      ),
    );
  }

  Widget _areaCard(String city, {bool fullWidth = false}) {
    final imagePath =
        cityImages[city.toLowerCase().trim()] ??
        "assets/chennaiimage.png"; // fallback

    return GestureDetector(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => AllPropertiesScreen(queryParams: {"city": city}),
        ),
      ),
      child: Container(
        height: 120,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          image: DecorationImage(
            image: AssetImage(imagePath), // ✅ dynamic image
            fit: BoxFit.fill,
          ),
        ),
        child: Stack(
          children: [
            /// 🔥 OVERLAY
            Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                gradient: LinearGradient(
                  colors: [
                    Colors.black.withOpacity(0.2),
                    Colors.black.withOpacity(0.6),
                  ],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
              ),
            ),

            /// 🔥 TEXT
            Padding(
              padding: const EdgeInsets.all(12),
              child: Align(
                alignment: Alignment.bottomLeft,
                child: Text(
                  city,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ─── PROFILE POPUP ─────────────────────────────────────────────────────────
  Widget _buildProfilePopup() {
    return Container(
      color: Colors.black54,
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
            ),
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  "Complete Your Profile",
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _nameCtrl,
                  decoration: const InputDecoration(
                    hintText: "Your name",
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.person_outline),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _emailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    hintText: "Your email",
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.email_outlined),
                  ),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    onPressed: _savingProfile ? null : _submitProfile,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: kPrimary,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: _savingProfile
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2,
                            ),
                          )
                        : const Text(
                            "Submit",
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                  ),
                ),
                TextButton(
                  onPressed: () => setState(() => _showProfilePopup = false),
                  child: const Text(
                    "Skip for now",
                    style: TextStyle(color: kText3),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ─── HISTORY OVERLAY ───────────────────────────────────────────────────────
  Widget _buildHistoryOverlay() {
    final top = MediaQuery.of(context).padding.top + 52.0;
    return Positioned(
      top: top,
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
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    "Recent Searches",
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                  GestureDetector(
                    onTap: _clearHistory,
                    child: const Text(
                      "Clear all",
                      style: TextStyle(
                        color: kPrimary,
                        fontSize: 12,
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
              itemCount: _history.length,
              itemBuilder: (_, i) {
                final item = _history[i];
                return InkWell(
                  onTap: () => _performSearch(item),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.history, size: 16, color: kText3),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            item,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 13),
                          ),
                        ),
                        GestureDetector(
                          onTap: () => _removeHistoryItem(item),
                          child: const Icon(
                            Icons.close,
                            size: 16,
                            color: kText3,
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

  // ─── SHARED WIDGETS ────────────────────────────────────────────────────────
  Widget _noImg(double h) => Container(
    height: h,
    width: double.infinity,
    color: kPrimaryLight,
    child: const Center(
      child: Icon(Icons.apartment_outlined, size: 32, color: kPrimary),
    ),
  );

  Widget _simpleBadge(String label, Color bg) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: bg,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      label,
      style: const TextStyle(
        color: Colors.white,
        fontSize: 10,
        fontWeight: FontWeight.w600,
      ),
    ),
  );

  Widget _shimmerCard(double w, double h) => Container(
    width: w,
    height: h,
    margin: const EdgeInsets.only(right: 12, bottom: 12),
    decoration: BoxDecoration(
      color: const Color(0xFFEEF0F3),
      borderRadius: BorderRadius.circular(16),
    ),
  );

  Widget _emptyPlaceholder(double h) => Container(
    height: h,
    width: double.infinity,
    decoration: BoxDecoration(
      color: kPrimaryLight,
      borderRadius: BorderRadius.circular(14),
    ),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: const [
        Icon(Icons.apartment_outlined, size: 32, color: kPrimary),
        SizedBox(height: 8),
        Text(
          "No properties found",
          style: TextStyle(color: kText3, fontSize: 12),
        ),
      ],
    ),
  );

  static const Color kPrimaryDark = Color(0xFF0D9488);
}
