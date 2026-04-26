import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:rentit/main/PropertyDetails.dart';

const String baseUrl = "https://rentit-vp5s.onrender.com";

const List<String> kRoomTypes = ["Single", "Double", "Triple", "Dormitory"];
const List<String> kPgForOpts = ["Anyone", "Boys", "Girls"];
const List<String> kFurnishTypes = [
  "Fully Furnished",
  "Semi-Furnished",
  "Unfurnished",
];
const List<String> kMealsTypes = [
  "All Meals",
  "Breakfast",
  "Lunch",
  "Dinner",
  "No Meals",
];
const List<String> kAvailTypes = [
  "Immediately",
  "Within 15 days",
  "Within 1 Month",
];
const List<String> kBathroomTypes = ["Attached", "Common"];
const List<String> kGateTimings = ["24 Hours", "11 PM", "10 PM", "9 PM"];
const List<String> kNoticePeriod = ["1 Week", "15 Days", "1 Month"];
const List<String> kFloorPref = ["Ground", "Low (1-3)", "High (4+)"];
const List<String> kOccupancy = ["1", "2", "3", "4+"];
const List<String> kNearbyOpts = [
  "Bus Stop",
  "Metro",
  "School",
  "Hospital",
  "Market",
  "Park",
];

const int kItemsPerPage = 8;

const Color kGreen = Color(0xFF0A7C66);
const Color kGreenDark = Color(0xFF085F4E);
const Color kGreenLight = Color(0xFFF0FAF4);
const Color kGreenMid = Color(0xFFD1FAE5);
const Color kText = Color(0xFF1A1A2E);
const Color kText2 = Color(0xFF4B5563);
const Color kText3 = Color(0xFF9CA3AF);
const Color kBorder = Color(0xFFE5E7EB);
const Color kBg = Color(0xFFF5F6F8);
const Color kCard = Colors.white;
const Color kRed = Color(0xFFEF4444);
const Color kBlue = Color(0xFF3B82F6);

List<dynamic> parseJson(dynamic val) {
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

String? jsonText(dynamic val) {
  if (val == null) return null;
  if (val is String) return val;
  final arr = parseJson(val);
  return arr.isNotEmpty ? arr.join(", ") : null;
}

String formatIndian(int n) {
  if (n <= 0) return "0";
  final s = n.toString();
  if (s.length <= 3) return s;
  final last3 = s.substring(s.length - 3);
  String rest = s.substring(0, s.length - 3);
  String result = '';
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

String timeAgo(String? d) {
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

bool _hasAmenity(Map p, String kw) {
  final joined = [
    ...parseJson(p["societyAmenities"]),
    ...parseJson(p["amenities"]),
  ].join(" ").toLowerCase();
  return joined.contains(kw.toLowerCase());
}

class AllPropertiesScreen extends StatefulWidget {
  final Map<String, String> queryParams;
  const AllPropertiesScreen({super.key, this.queryParams = const {}});
  @override
  State<AllPropertiesScreen> createState() => _AllPropertiesScreenState();
}

class _AllPropertiesScreenState extends State<AllPropertiesScreen> {
  List<dynamic> _properties = [];
  bool _loading = true;
  String? _error;
  final Map<String, bool> _saved = {};
  int _page = 1;

  late String _search;
  late String _locality;
  late String _pgFor;
  late String _filterCity;

  List<String> _roomTypes = [];
  List<String> _occupancy = [];
  List<String> _bathroomType = [];
  List<String> _furnishing = [];
  List<String> _floorPref = [];
  List<String> _meals = [];
  List<String> _gateTimings = [];
  List<String> _noticePeriod = [];
  List<String> _avail = [];
  List<String> _nearby = [];

  double _budgetMax = 20000;
  double _depositMax = 100000;
  bool _noDeposit = false;
  bool _petAllowed = false;
  bool _femaleCaretaker = false;
  bool _powerBackup = false;
  bool _wifiRequired = false;
  bool _acRequired = false;

  String _sortBy = "price-low";

  final TextEditingController _searchCtrl = TextEditingController();
  final ScrollController _scrollCtrl = ScrollController();

  // Quick filter state: set of "label" strings
  final Set<String> _activeQuick = {};

  // Quick filter definitions [label, iconKey, filterAction]
  static const List<Map<String, String>> kQuickFilters = [
    {"label": "WiFi", "icon": "wifi"},
    {"label": "AC Room", "icon": "ac"},
    {"label": "Meals Incl.", "icon": "food"},
    {"label": "No Deposit", "icon": "deposit"},
    {"label": "24Hr Gate", "icon": "gate"},
    {"label": "Attached Bath", "icon": "bath"},
    {"label": "Female Guard", "icon": "guard"},
    {"label": "Power Backup", "icon": "power"},
    {"label": "Pet Friendly", "icon": "pet"},
  ];

  @override
  void initState() {
    super.initState();

    _search = widget.queryParams["search"] ?? "";
    _locality = widget.queryParams["locality"] ?? "";
    _pgFor = widget.queryParams["pgFor"] ?? "Anyone";
    _filterCity = (widget.queryParams["city"] ?? "").isNotEmpty
        ? widget.queryParams["city"]!
        : "All";
    final initRoom = widget.queryParams["roomType"] ?? "";
    if (initRoom.isNotEmpty) {
      _roomTypes = [initRoom];
    }

    /// ✅ FIXED: Don't override search wrongly
    if (_locality.isNotEmpty) {
      _searchCtrl.text = _locality;
    } else {
      _searchCtrl.text = _search;
    }

    _fetchProperties();
    print("RECEIVED PARAMS => ${widget.queryParams}");
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  Future<String?> _getToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString("token");
  }

  Future<void> _fetchProperties() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final token = await _getToken();
      final res = await http.get(
        Uri.parse("$baseUrl/property/all"),
        headers: {if (token != null) "Authorization": "Bearer $token"},
      );
      final ct = res.headers["content-type"] ?? "";
      if (!ct.contains("application/json"))
        throw Exception("Server error (${res.statusCode})");
      if (res.statusCode != 200) {
        final b = jsonDecode(res.body);
        throw Exception(b["message"] ?? "Error ${res.statusCode}");
      }
      final all = jsonDecode(res.body) as List<dynamic>;
      setState(
        () => _properties = all.where((p) {
          final m = p as Map;
          final t = (m["propertyType"] ?? "").toString().toLowerCase();
          final t2 = (m["propertyType2"] ?? "").toString().toLowerCase();
          final c = (m["category"] ?? "").toString().toLowerCase();
          return t == "pg" ||
              t2 == "pg" ||
              c == "pg" ||
              t.contains("pg") ||
              c.contains("pg");
        }).toList(),
      );
    } catch (e) {
      setState(() => _error = e.toString());
    } finally {
      setState(() => _loading = false);
    }
  }

  void _toggle(List<String> list, String val, void Function(List<String>) set) {
    final copy = List<String>.from(list);
    copy.contains(val) ? copy.remove(val) : copy.add(val);
    set(copy);
    setState(() => _page = 1);
  }

  void _resetAll() => setState(() {
    _search = "";
    _locality = "";
    _pgFor = "Anyone";
    _searchCtrl.clear();
    _filterCity = "All";
    _roomTypes = [];
    _occupancy = [];
    _bathroomType = [];
    _furnishing = [];
    _floorPref = [];
    _meals = [];
    _gateTimings = [];
    _noticePeriod = [];
    _avail = [];
    _nearby = [];
    _budgetMax = 20000;
    _depositMax = 100000;
    _noDeposit = false;
    _petAllowed = false;
    _femaleCaretaker = false;
    _powerBackup = false;
    _wifiRequired = false;
    _acRequired = false;
    _activeQuick.clear();
    _page = 1;
  });

  List<String> get _cities {
    final s = <String>{};
    for (final p in _properties) {
      final city = (p as Map)["city"];
      if (city != null && city.toString().trim().isNotEmpty)
        s.add(city.toString().trim());
    }
    return ["All", ...(s.toList()..sort())];
  }

  void _toggleQuick(String label) {
    setState(() {
      if (_activeQuick.contains(label)) {
        _activeQuick.remove(label);
        _setQuick(label, false);
      } else {
        _activeQuick.add(label);
        _setQuick(label, true);
      }
      _page = 1;
    });
  }

  void _setQuick(String label, bool on) {
    switch (label) {
      case "WiFi":
        _wifiRequired = on;
        break;
      case "AC Room":
        _acRequired = on;
        break;
      case "Meals Incl.":
        if (on) {
          if (!_meals.contains("All Meals")) _meals.add("All Meals");
        } else
          _meals.remove("All Meals");
        break;
      case "No Deposit":
        _noDeposit = on;
        break;
      case "24Hr Gate":
        if (on) {
          if (!_gateTimings.contains("24 Hours")) _gateTimings.add("24 Hours");
        } else
          _gateTimings.remove("24 Hours");
        break;
      case "Attached Bath":
        if (on) {
          if (!_bathroomType.contains("Attached"))
            _bathroomType.add("Attached");
        } else
          _bathroomType.remove("Attached");
        break;
      case "Female Guard":
        _femaleCaretaker = on;
        break;
      case "Power Backup":
        _powerBackup = on;
        break;
      case "Pet Friendly":
        _petAllowed = on;
        break;
    }
  }

  String _getTitle(Map p) =>
      p["propertyName"]?.toString().trim().isNotEmpty == true
      ? p["propertyName"].toString().trim()
      : "PG Accommodation";

  String _getAddress(Map p) {
    final parts = [p["locality"], p["landmark"], p["city"]]
        .where((e) => e != null && e.toString().trim().isNotEmpty)
        .map((e) => e.toString().trim())
        .toList();
    return parts.isNotEmpty ? parts.join(", ") : (p["street"] ?? "");
  }

  String? _getPrice(Map p) {
    final rent = p["rent"] ?? p["expectedRent"];
    if (rent == null) return null;
    final val = double.tryParse(rent.toString());
    if (val == null || val <= 0) return null;
    return "Rs.${formatIndian(val.toInt())}";
  }

  String _genderLabel(Map p) {
    final g = p["gender"]?.toString().toLowerCase() ?? "";
    if (g == "boys") return "Boys";
    if (g == "girls") return "Girls";
    return "Co-ed";
  }

  Color _genderColor(Map p) {
    final g = p["gender"]?.toString().toLowerCase() ?? "";
    if (g == "boys") return kBlue;
    if (g == "girls") return kRed;
    return kGreen;
  }

  void _scrollTop() {
    if (_scrollCtrl.hasClients)
      _scrollCtrl.animateTo(
        0,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
  }

  List<dynamic> get _filtered {
    List<dynamic> list = List.from(_properties);

    if (_search.trim().isNotEmpty) {
      final q = _search.toLowerCase();
      list = list.where((p) {
        final m = p as Map;
        return (m["city"]?.toString().toLowerCase().contains(q) ?? false) ||
            (m["locality"]?.toString().toLowerCase().contains(q) ?? false) ||
            (m["landmark"]?.toString().toLowerCase().contains(q) ?? false) ||
            (m["propertyName"]?.toString().toLowerCase().contains(q) ??
                false) ||
            (m["street"]?.toString().toLowerCase().contains(q) ?? false);
      }).toList();
    }

    if (_locality.trim().isNotEmpty) {
      final q = _locality.toLowerCase();
      list = list.where((p) {
        final m = p as Map;
        return (m["locality"]?.toString().toLowerCase().contains(q) ?? false) ||
            (m["landmark"]?.toString().toLowerCase().contains(q) ?? false) ||
            (m["street"]?.toString().toLowerCase().contains(q) ?? false) ||
            (m["pincode"]?.toString() == q);
      }).toList();
    }

    if (_filterCity != "All") {
      list = list
          .where(
            (p) =>
                (p as Map)["city"]?.toString().toLowerCase() ==
                _filterCity.toLowerCase(),
          )
          .toList();
    }

    if (_pgFor != "Anyone") {
      list = list.where((p) {
        final g = (p as Map)["gender"]?.toString().toLowerCase() ?? "";
        return g.isEmpty ||
            g == _pgFor.toLowerCase() ||
            g == 'anyone' ||
            g == 'any';
      }).toList();
    }

    if (_roomTypes.isNotEmpty) {
      list = list.where((p) {
        final rt = jsonText((p as Map)["roomType"]) ?? "";
        return _roomTypes.any(
          (r) => rt.toLowerCase().contains(r.toLowerCase()),
        );
      }).toList();
    }

    if (_occupancy.isNotEmpty) {
      list = list.where((p) {
        final m = p as Map;
        final occ =
            (m["occupancy"] ?? m["sharingType"] ?? m["maxOccupancy"] ?? "")
                .toString();
        final cap4 = _occupancy.contains("4+") && (int.tryParse(occ) ?? 0) >= 4;
        return _occupancy.any((o) => o == "4+" ? cap4 : occ == o);
      }).toList();
    }

    if (_bathroomType.isNotEmpty) {
      list = list.where((p) {
        final bt =
            (p as Map)["bathroomType"]?.toString() ??
            jsonText((p as Map)["bathroom"]) ??
            "";
        return _bathroomType.any(
          (b) => bt.toLowerCase().contains(b.toLowerCase()),
        );
      }).toList();
    }

    if (_furnishing.isNotEmpty) {
      list = list.where((p) {
        final f = jsonText((p as Map)["furnishing"]) ?? "";
        return _furnishing.any(
          (fn) => f.toLowerCase().contains(fn.toLowerCase()),
        );
      }).toList();
    }

    if (_floorPref.isNotEmpty) {
      list = list.where((p) {
        final fl = int.tryParse((p as Map)["floor"]?.toString() ?? "") ?? -1;
        if (fl < 0) return true;
        for (final fp in _floorPref) {
          if (fp == "Ground" && fl == 0) return true;
          if (fp == "Low (1-3)" && fl >= 1 && fl <= 3) return true;
          if (fp == "High (4+)" && fl >= 4) return true;
        }
        return false;
      }).toList();
    }

    if (_meals.isNotEmpty) {
      list = list.where((p) {
        final m = p as Map;
        final ml = (jsonText(m["meals"]) ?? jsonText(m["mealsIncluded"]) ?? "")
            .toLowerCase();
        if (ml.isEmpty) return false;
        return _meals.any((meal) => ml.contains(meal.toLowerCase()));
      }).toList();
    }

    if (_gateTimings.isNotEmpty) {
      list = list.where((p) {
        final gt =
            (p as Map)["gateClosingTime"]?.toString().toLowerCase() ?? "";
        if (gt.isEmpty) return true;
        return _gateTimings.any((t) => gt.contains(t.toLowerCase()));
      }).toList();
    }

    if (_noticePeriod.isNotEmpty) {
      list = list.where((p) {
        final np = (p as Map)["noticePeriod"]?.toString().toLowerCase() ?? "";
        if (np.isEmpty) return true;
        return _noticePeriod.any((n) => np.contains(n.toLowerCase()));
      }).toList();
    }

    if (_avail.isNotEmpty) {
      list = list.where((p) {
        final av = jsonText((p as Map)["availability"]) ?? "";
        if (av.isEmpty) return true;
        return _avail.any((a) => av.toLowerCase().contains(a.toLowerCase()));
      }).toList();
    }

    list = list.where((p) {
      final m = p as Map;
      final rent = m["rent"] ?? m["expectedRent"];
      return rent == null ||
          (double.tryParse(rent.toString()) ?? 0) <= _budgetMax;
    }).toList();

    if (_noDeposit) {
      list = list.where((p) {
        final dep = double.tryParse((p as Map)["deposit"]?.toString() ?? "");
        return dep == null || dep == 0;
      }).toList();
    }

    if (_wifiRequired)
      list = list.where((p) => _hasAmenity(p as Map, "wifi")).toList();
    if (_acRequired)
      list = list.where((p) => _hasAmenity(p as Map, "ac")).toList();
    if (_powerBackup)
      list = list.where((p) => _hasAmenity(p as Map, "power backup")).toList();

    if (_petAllowed) {
      list = list
          .where(
            (p) =>
                (p as Map)["petAllowed"] == true ||
                (p)["pets"]?.toString().toLowerCase() == "allowed",
          )
          .toList();
    }

    if (_femaleCaretaker) {
      list = list.where((p) {
        final m = p as Map;
        return m["femaleCaretaker"] == true ||
            (m["caretaker"]?.toString().toLowerCase().contains("female") ??
                false);
      }).toList();
    }

    if (_nearby.isNotEmpty) {
      list = list.where((p) {
        final nb = parseJson(
          (p as Map)["nearbyFacilities"],
        ).join(" ").toLowerCase();
        return _nearby.any((n) => nb.contains(n.toLowerCase()));
      }).toList();
    }

    list.sort((a, b) {
      final am = a as Map;
      final bm = b as Map;
      if (_sortBy == "newest" || _sortBy == "oldest") {
        final ad =
            DateTime.tryParse(am["createdAt"]?.toString() ?? "") ?? DateTime(0);
        final bd =
            DateTime.tryParse(bm["createdAt"]?.toString() ?? "") ?? DateTime(0);
        return _sortBy == "newest" ? bd.compareTo(ad) : ad.compareTo(bd);
      }
      if (_sortBy == "deposit-low") {
        final ad = double.tryParse(am["deposit"]?.toString() ?? "0") ?? 0;
        final bd = double.tryParse(bm["deposit"]?.toString() ?? "0") ?? 0;
        return ad.compareTo(bd);
      }
      final ar =
          double.tryParse(
            (am["rent"] ?? am["expectedRent"])?.toString() ?? "0",
          ) ??
          0;
      final br =
          double.tryParse(
            (bm["rent"] ?? bm["expectedRent"])?.toString() ?? "0",
          ) ??
          0;
      return _sortBy == "price-low" ? ar.compareTo(br) : br.compareTo(ar);
    });

    return list;
  }

  int get _totalPages =>
      (_filtered.length / kItemsPerPage).ceil().clamp(1, 99999);

  List<dynamic> get _paginated {
    final f = _filtered;
    final start = (_page - 1) * kItemsPerPage;
    final end = (start + kItemsPerPage).clamp(0, f.length);
    return start < f.length ? f.sublist(start, end) : [];
  }

  int get _filterCount =>
      _roomTypes.length +
      _occupancy.length +
      _bathroomType.length +
      _furnishing.length +
      _floorPref.length +
      _meals.length +
      _gateTimings.length +
      _noticePeriod.length +
      _avail.length +
      _nearby.length +
      (_filterCity != "All" ? 1 : 0) +
      (_pgFor != "Anyone" ? 1 : 0) +
      (_budgetMax < 20000 ? 1 : 0) +
      (_noDeposit ? 1 : 0) +
      (_petAllowed ? 1 : 0) +
      (_femaleCaretaker ? 1 : 0) +
      (_wifiRequired ? 1 : 0) +
      (_acRequired ? 1 : 0) +
      (_powerBackup ? 1 : 0);

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    final isMobile = width < 600;
    return Scaffold(
      backgroundColor: kBg,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,

        /// 🔙 BACK BUTTON
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, color: Colors.black),
          onPressed: () => Navigator.pop(context),
        ),

        /// 🔍 SEARCH BAR INSIDE APPBAR
        title: Container(
          height: 38,
          decoration: BoxDecoration(
            color: kBg,
            border: Border.all(color: kBorder, width: 1.5),
            borderRadius: BorderRadius.circular(12),
          ),
          child: TextField(
            controller: _searchCtrl,
            style: const TextStyle(fontSize: 13),

            decoration: const InputDecoration(
              hintText: "Search city, locality...",
              hintStyle: TextStyle(fontSize: 13, color: kText3),
              border: InputBorder.none,

              /// 👇 IMPORTANT ALIGN FIX
              isDense: true,
              contentPadding: EdgeInsets.symmetric(
                horizontal: 10,
                vertical: 10,
              ),

              prefixIcon: Icon(Icons.search, size: 18, color: kText3),
            ),

            onChanged: (val) {
              setState(() {
                _search = val;
                _locality = "";
                _page = 1;
              });
            },
          ),
        ),

        /// 🔥 removes default extra spacing
        titleSpacing: 0,
      ),
      body: Column(
        children: [
          Expanded(
            child: width >= 600
                ? Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(width: 278, child: _buildSidebar()),
                      Expanded(child: _buildMain(isMobile)),
                    ],
                  )
                : _buildMain(isMobile),
          ),
        ],
      ),
      bottomNavigationBar: isMobile ? _buildBottomBar() : null,
    );
  }

  // Widget _buildNavBar(bool isMobile) {
  //   return Container(
  //     height: 58,
  //     padding: EdgeInsets.symmetric(
  //       horizontal: isMobile ? 12 : 20,
  //       vertical: 8,
  //     ),
  //     decoration: const BoxDecoration(
  //       color: Colors.white,
  //       border: Border(bottom: BorderSide(color: kBorder)),
  //     ),
  //     child: Row(
  //       crossAxisAlignment: CrossAxisAlignment.center,
  //       children: [
  //         GestureDetector(
  //           onTap: () =>
  //               Navigator.pushNamedAndRemoveUntil(context, "/", (_) => false),
  //           child: Row(
  //             children: [
  //               Container(
  //                 width: 30,
  //                 height: 30,
  //                 decoration: BoxDecoration(
  //                   color: kGreen,
  //                   borderRadius: BorderRadius.circular(8),
  //                 ),
  //                 child: const Center(
  //                   child: Text(
  //                     "R",
  //                     style: TextStyle(
  //                       color: Colors.white,
  //                       fontWeight: FontWeight.w800,
  //                       fontSize: 16,
  //                     ),
  //                   ),
  //                 ),
  //               ),
  //               const SizedBox(width: 8),
  //               const Text(
  //                 "Rentit",
  //                 style: TextStyle(
  //                   fontSize: 18,
  //                   fontWeight: FontWeight.w800,
  //                   color: kText,
  //                   letterSpacing: -0.5,
  //                 ),
  //               ),
  //             ],
  //           ),
  //         ),
  //         const SizedBox(width: 12),
  //         Container(
  //           padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
  //           decoration: BoxDecoration(
  //             color: kGreenLight,
  //             border: Border.all(color: kGreen, width: 1.5),
  //             borderRadius: BorderRadius.circular(20),
  //           ),
  //           child: const Text(
  //             "PG / Hostels",
  //             style: TextStyle(
  //               fontSize: 12,
  //               fontWeight: FontWeight.w700,
  //               color: kGreen,
  //             ),
  //           ),
  //         ),
  //         if (!isMobile) ...[
  //           const SizedBox(width: 18),
  //           for (final t in ["Housing", "Apartments", "Commercial"])
  //             GestureDetector(
  //               onTap: () => Navigator.pushReplacementNamed(
  //                 context,
  //                 "/properties",
  //                 arguments: {"type": t},
  //               ),
  //               child: Padding(
  //                 padding: const EdgeInsets.symmetric(horizontal: 10),
  //                 child: Text(
  //                   t,
  //                   style: const TextStyle(
  //                     fontSize: 13,
  //                     color: kText2,
  //                     fontWeight: FontWeight.w500,
  //                   ),
  //                 ),
  //               ),
  //             ),
  //         ],
  //         const Spacer(),
  //         if (!isMobile)
  //           Container(
  //             width: 220,
  //             height: 36,
  //             decoration: BoxDecoration(
  //               color: kBg,
  //               border: Border.all(color: kBorder, width: 1.5),
  //               borderRadius: BorderRadius.circular(10),
  //             ),
  //             child: TextField(
  //               controller: _searchCtrl,
  //               style: const TextStyle(fontSize: 13),
  //               decoration: const InputDecoration(
  //                 hintText: "Search city, locality...",
  //                 hintStyle: TextStyle(fontSize: 13, color: kText3),
  //                 border: InputBorder.none,
  //                 contentPadding: EdgeInsets.symmetric(
  //                   horizontal: 10,
  //                   vertical: 10,
  //                 ),
  //                 prefixIcon: Icon(Icons.search, size: 16, color: kText3),
  //               ),
  //               onChanged: (val) => setState(() {
  //                 _search = val;
  //                 _locality = "";
  //                 _page = 1;
  //               }),
  //             ),
  //           ),
  //         if (!isMobile) const SizedBox(width: 10),
  //         ElevatedButton(
  //           onPressed: () => Navigator.pushNamed(context, "/userDashboard"),
  //           style: ElevatedButton.styleFrom(
  //             backgroundColor: kGreen,
  //             shape: RoundedRectangleBorder(
  //               borderRadius: BorderRadius.circular(10),
  //             ),
  //             padding: EdgeInsets.symmetric(
  //               horizontal: isMobile ? 12 : 16,
  //               vertical: 8,
  //             ),
  //             elevation: 0,
  //           ),
  //           child: Text(
  //             isMobile ? "Post" : "Post PG",
  //             style: const TextStyle(
  //               fontSize: 13,
  //               color: Colors.white,
  //               fontWeight: FontWeight.bold,
  //             ),
  //           ),
  //         ),
  //         const SizedBox(width: 8),
  //         Container(
  //           width: 34,
  //           height: 34,
  //           decoration: BoxDecoration(
  //             color: kGreenLight,
  //             shape: BoxShape.circle,
  //             border: Border.all(color: kGreenMid, width: 1.5),
  //           ),
  //           child: const Icon(Icons.person_outline, size: 18, color: kGreen),
  //         ),
  //       ],
  //     ),
  //   );
  // }

  Widget _buildSidebar() {
    return Container(
      margin: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: kCard,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: kBorder),
        boxShadow: const [
          BoxShadow(color: Colors.black12, blurRadius: 8, offset: Offset(0, 2)),
        ],
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 12, 10),
            child: Row(
              children: [
                const Icon(Icons.tune_rounded, size: 18, color: kGreen),
                const SizedBox(width: 6),
                const Text(
                  "Filters",
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: kText,
                  ),
                ),
                if (_filterCount > 0) ...[
                  const SizedBox(width: 6),
                  Container(
                    width: 20,
                    height: 20,
                    decoration: const BoxDecoration(
                      color: kGreen,
                      shape: BoxShape.circle,
                    ),
                    child: Center(
                      child: Text(
                        "$_filterCount",
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ],
                const Spacer(),
                TextButton(
                  onPressed: _resetAll,
                  style: TextButton.styleFrom(
                    padding: EdgeInsets.zero,
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: const Text(
                    "Reset All",
                    style: TextStyle(
                      color: kGreen,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1, color: kBorder),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _fs(
                    "PG For",
                    icon: Icons.people_outline,
                    child: _chipRow(
                      kPgForOpts,
                      (t) => _pgFor == t,
                      (t) => setState(() {
                        _pgFor = t;
                        _page = 1;
                      }),
                      single: true,
                    ),
                  ),
                  _fs(
                    "Monthly Rent",
                    icon: Icons.currency_rupee,
                    child: Column(
                      children: [
                        SliderTheme(
                          data: SliderTheme.of(
                            context,
                          ).copyWith(trackHeight: 3),
                          child: Slider(
                            value: _budgetMax,
                            min: 1000,
                            max: 25000,
                            divisions: 48,
                            activeColor: kGreen,
                            onChanged: (v) => setState(() {
                              _budgetMax = v;
                              _page = 1;
                            }),
                          ),
                        ),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              "Rs.1K",
                              style: TextStyle(fontSize: 11, color: kText3),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: kGreenLight,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                "Up to Rs.${formatIndian(_budgetMax.toInt())}",
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: kGreenDark,
                                ),
                              ),
                            ),
                            const Text(
                              "Rs.25K",
                              style: TextStyle(fontSize: 11, color: kText3),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  _fs(
                    "Deposit",
                    icon: Icons.account_balance_wallet_outlined,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _toggleRow(
                          "No / Zero Deposit",
                          _noDeposit,
                          (v) => setState(() {
                            _noDeposit = v;
                            _page = 1;
                          }),
                        ),
                        if (!_noDeposit) ...[
                          const SizedBox(height: 6),
                          SliderTheme(
                            data: SliderTheme.of(
                              context,
                            ).copyWith(trackHeight: 3),
                            child: Slider(
                              value: _depositMax.clamp(0, 100000),
                              min: 0,
                              max: 100000,
                              divisions: 20,
                              activeColor: kGreen,
                              onChanged: (v) => setState(() {
                                _depositMax = v;
                                _page = 1;
                              }),
                            ),
                          ),
                          Center(
                            child: Text(
                              "Up to Rs.${formatIndian(_depositMax.toInt())}",
                              style: const TextStyle(
                                fontSize: 11,
                                color: kText3,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  _fs(
                    "Room Type",
                    icon: Icons.bed_outlined,
                    child: _chipRow(
                      kRoomTypes,
                      (r) => _roomTypes.contains(r),
                      (r) => _toggle(
                        _roomTypes,
                        r,
                        (v) => setState(() => _roomTypes = v),
                      ),
                    ),
                  ),
                  _fs(
                    "Sharing / Occupancy",
                    icon: Icons.group_outlined,
                    child: _chipRow(
                      kOccupancy,
                      (o) => _occupancy.contains(o),
                      (o) => _toggle(
                        _occupancy,
                        o,
                        (v) => setState(() => _occupancy = v),
                      ),
                    ),
                  ),
                  _fs(
                    "Bathroom",
                    icon: Icons.bathtub_outlined,
                    child: _chipRow(
                      kBathroomTypes,
                      (b) => _bathroomType.contains(b),
                      (b) => _toggle(
                        _bathroomType,
                        b,
                        (v) => setState(() => _bathroomType = v),
                      ),
                    ),
                  ),
                  _fs(
                    "Furnishing",
                    icon: Icons.chair_outlined,
                    child: _chipRow(
                      kFurnishTypes,
                      (f) => _furnishing.contains(f),
                      (f) => _toggle(
                        _furnishing,
                        f,
                        (v) => setState(() => _furnishing = v),
                      ),
                    ),
                  ),
                  _fs(
                    "Floor Preference",
                    icon: Icons.layers_outlined,
                    child: _chipRow(
                      kFloorPref,
                      (f) => _floorPref.contains(f),
                      (f) => _toggle(
                        _floorPref,
                        f,
                        (v) => setState(() => _floorPref = v),
                      ),
                    ),
                  ),
                  _fs(
                    "Meals",
                    icon: Icons.restaurant_outlined,
                    child: _chipRow(
                      kMealsTypes,
                      (m) => _meals.contains(m),
                      (m) =>
                          _toggle(_meals, m, (v) => setState(() => _meals = v)),
                    ),
                  ),
                  _fs(
                    "Gate Closing Time",
                    icon: Icons.lock_clock_outlined,
                    child: _chipRow(
                      kGateTimings,
                      (g) => _gateTimings.contains(g),
                      (g) => _toggle(
                        _gateTimings,
                        g,
                        (v) => setState(() => _gateTimings = v),
                      ),
                    ),
                  ),
                  _fs(
                    "Notice Period",
                    icon: Icons.event_note_outlined,
                    child: _chipRow(
                      kNoticePeriod,
                      (n) => _noticePeriod.contains(n),
                      (n) => _toggle(
                        _noticePeriod,
                        n,
                        (v) => setState(() => _noticePeriod = v),
                      ),
                    ),
                  ),
                  _fs(
                    "Availability",
                    icon: Icons.calendar_today_outlined,
                    child: _chipRow(
                      kAvailTypes,
                      (a) => _avail.contains(a),
                      (a) =>
                          _toggle(_avail, a, (v) => setState(() => _avail = v)),
                    ),
                  ),
                  _fs(
                    "Must-Have Amenities",
                    icon: Icons.star_outline,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _toggleRow(
                          "WiFi",
                          _wifiRequired,
                          (v) => setState(() {
                            _wifiRequired = v;
                            _page = 1;
                          }),
                        ),
                        _toggleRow(
                          "AC",
                          _acRequired,
                          (v) => setState(() {
                            _acRequired = v;
                            _page = 1;
                          }),
                        ),
                        _toggleRow(
                          "Power Backup",
                          _powerBackup,
                          (v) => setState(() {
                            _powerBackup = v;
                            _page = 1;
                          }),
                        ),
                      ],
                    ),
                  ),
                  _fs(
                    "Preferences",
                    icon: Icons.favorite_border,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _toggleRow(
                          "Pet Allowed",
                          _petAllowed,
                          (v) => setState(() {
                            _petAllowed = v;
                            _page = 1;
                          }),
                        ),
                        _toggleRow(
                          "Female Caretaker",
                          _femaleCaretaker,
                          (v) => setState(() {
                            _femaleCaretaker = v;
                            _page = 1;
                          }),
                        ),
                      ],
                    ),
                  ),
                  if (_cities.length > 2)
                    _fs(
                      "City",
                      icon: Icons.location_city_outlined,
                      child: _chipRow(
                        _cities,
                        (c) => _filterCity == c,
                        (c) => setState(() {
                          _filterCity = c;
                          _page = 1;
                        }),
                        single: true,
                      ),
                    ),
                  _fs(
                    "Nearby",
                    icon: Icons.near_me_outlined,
                    showDivider: false,
                    child: _chipRow(
                      kNearbyOpts,
                      (n) => _nearby.contains(n),
                      (n) => _toggle(
                        _nearby,
                        n,
                        (v) => setState(() => _nearby = v),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () {},
                      style: ElevatedButton.styleFrom(
                        backgroundColor: kGreen,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        elevation: 0,
                      ),
                      child: Text(
                        "Show ${_filtered.length} PG${_filtered.length == 1 ? '' : 's'}",
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _fs(
    String title, {
    required Widget child,
    IconData? icon,
    bool showDivider = true,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            if (icon != null) ...[
              Icon(icon, size: 13, color: kText2),
              const SizedBox(width: 4),
            ],
            Text(
              title.toUpperCase(),
              style: const TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: kText2,
                letterSpacing: 0.6,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        child,
        if (showDivider) ...[
          const SizedBox(height: 14),
          const Divider(color: kBorder, height: 1),
          const SizedBox(height: 14),
        ],
      ],
    );
  }

  Widget _chipRow(
    List<String> items,
    bool Function(String) isActive,
    void Function(String) onTap, {
    bool single = false,
  }) {
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: items.map((item) {
        final active = isActive(item);
        return GestureDetector(
          onTap: () => onTap(item),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: active ? kGreen : Colors.white,
              border: Border.all(color: active ? kGreen : kBorder, width: 1.5),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              item,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: active ? Colors.white : kText2,
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _toggleRow(String label, bool value, ValueChanged<bool> onChanged) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(fontSize: 12, color: kText2),
            ),
          ),
          Transform.scale(
            scale: 0.8,
            child: Switch(
              value: value,
              onChanged: onChanged,
              activeColor: kGreen,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMain(bool isMobile) {
    final filtered = _filtered;
    final paginated = _paginated;
    return SingleChildScrollView(
      controller: _scrollCtrl,
      padding: EdgeInsets.all(isMobile ? 12 : 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (isMobile)
            Container(
              height: 44,
              margin: const EdgeInsets.only(bottom: 10),
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border.all(color: kBorder, width: 1.5),
                borderRadius: BorderRadius.circular(12),
              ),
              child: TextField(
                controller: _searchCtrl,
                style: const TextStyle(fontSize: 13),
                decoration: const InputDecoration(
                  hintText: "Search city, locality, PG name...",
                  hintStyle: TextStyle(fontSize: 13, color: kText3),
                  border: InputBorder.none,
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 12,
                  ),
                  prefixIcon: Icon(Icons.search, size: 18, color: kText3),
                ),
                onChanged: (val) => setState(() {
                  _search = val;
                  _locality = "";
                  _page = 1;
                }),
              ),
            ),

          // Quick filters bar
          SizedBox(
            height: 38,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: kQuickFilters.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (_, i) {
                final qf = kQuickFilters[i];
                final label = qf["label"]!;
                final iconKey = qf["icon"]!;
                final active = _activeQuick.contains(label);
                return GestureDetector(
                  onTap: () => _toggleQuick(label),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: active ? kGreen : Colors.white,
                      border: Border.all(
                        color: active ? kGreen : kBorder,
                        width: 1.5,
                      ),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          _qfIcon(iconKey),
                          size: 13,
                          color: active ? Colors.white : kText2,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          label,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: active ? Colors.white : kText2,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 12),

          if (_filterCity != "All" || _locality.isNotEmpty)
            Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: kGreenLight,
                border: Border.all(color: kGreenMid),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  const Icon(Icons.location_on, size: 14, color: kGreen),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      [
                        if (_locality.isNotEmpty) _locality,
                        if (_filterCity != "All") _filterCity,
                        if (_pgFor != "Anyone") "$_pgFor PG",
                      ].join("  .  "),
                      style: const TextStyle(
                        fontSize: 12,
                        color: kGreenDark,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  GestureDetector(
                    onTap: () => setState(() {
                      _filterCity = "All";
                      _locality = "";
                      _page = 1;
                    }),
                    child: const Icon(Icons.close, size: 14, color: kGreenDark),
                  ),
                ],
              ),
            ),

          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "PG / Hostels${_filterCity != 'All' ? ' in $_filterCity' : ''}",
                      style: TextStyle(
                        fontSize: isMobile ? 16 : 18,
                        fontWeight: FontWeight.w700,
                        color: kText,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      "${filtered.length} propert${filtered.length == 1 ? 'y' : 'ies'} found",
                      style: const TextStyle(fontSize: 12, color: kText3),
                    ),
                  ],
                ),
              ),
              _buildSortDropdown(),
            ],
          ),
          const SizedBox(height: 12),

          if (_filterCount > 0) _buildActiveChips(),
          if (_loading) _buildSkeleton(isMobile),
          if (_error != null) _buildError(),
          if (!_loading && _error == null && paginated.isEmpty) _buildEmpty(),
          if (!_loading && _error == null && paginated.isNotEmpty)
            _buildGrid(paginated, isMobile),
          if (!_loading && _error == null && _totalPages > 1)
            _buildPagination(isMobile),
          if (isMobile) const SizedBox(height: 20),
        ],
      ),
    );
  }

  IconData _qfIcon(String key) {
    switch (key) {
      case "wifi":
        return Icons.wifi;
      case "ac":
        return Icons.ac_unit;
      case "food":
        return Icons.restaurant_outlined;
      case "deposit":
        return Icons.money_off;
      case "gate":
        return Icons.lock_clock_outlined;
      case "bath":
        return Icons.bathtub_outlined;
      case "guard":
        return Icons.security;
      case "power":
        return Icons.bolt;
      case "pet":
        return Icons.pets;
      default:
        return Icons.check_circle_outline;
    }
  }

  Widget _buildSortDropdown() {
    const opts = {
      "price-low": "Price: Low to High",
      "price-high": "Price: High to Low",
      "deposit-low": "Deposit: Low to High",
      "newest": "Newest First",
      "oldest": "Oldest First",
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: kBorder, width: 1.5),
        borderRadius: BorderRadius.circular(8),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: _sortBy,
          style: const TextStyle(
            fontSize: 12,
            color: kText,
            fontWeight: FontWeight.w500,
          ),
          icon: const Icon(Icons.keyboard_arrow_down, size: 16, color: kText3),
          onChanged: (v) => setState(() {
            _sortBy = v!;
            _page = 1;
          }),
          items: opts.entries
              .map((e) => DropdownMenuItem(value: e.key, child: Text(e.value)))
              .toList(),
        ),
      ),
    );
  }

  Widget _buildActiveChips() {
    final chips = <Widget>[];
    void add(String label, VoidCallback rm) => chips.add(_aChip(label, rm));
    for (final r in _roomTypes)
      add(
        r,
        () => _toggle(_roomTypes, r, (v) => setState(() => _roomTypes = v)),
      );
    for (final o in _occupancy)
      add(
        "$o sharing",
        () => _toggle(_occupancy, o, (v) => setState(() => _occupancy = v)),
      );
    for (final b in _bathroomType)
      add(
        "$b Bath",
        () =>
            _toggle(_bathroomType, b, (v) => setState(() => _bathroomType = v)),
      );
    for (final f in _furnishing)
      add(
        f,
        () => _toggle(_furnishing, f, (v) => setState(() => _furnishing = v)),
      );
    for (final m in _meals)
      add(m, () => _toggle(_meals, m, (v) => setState(() => _meals = v)));
    for (final g in _gateTimings)
      add(
        "Gate $g",
        () => _toggle(_gateTimings, g, (v) => setState(() => _gateTimings = v)),
      );
    for (final n in _noticePeriod)
      add(
        "Notice $n",
        () =>
            _toggle(_noticePeriod, n, (v) => setState(() => _noticePeriod = v)),
      );
    for (final n in _nearby)
      add(n, () => _toggle(_nearby, n, (v) => setState(() => _nearby = v)));
    if (_noDeposit)
      add(
        "No Deposit",
        () => setState(() {
          _noDeposit = false;
          _page = 1;
        }),
      );
    if (_wifiRequired)
      add(
        "WiFi",
        () => setState(() {
          _wifiRequired = false;
          _page = 1;
        }),
      );
    if (_acRequired)
      add(
        "AC",
        () => setState(() {
          _acRequired = false;
          _page = 1;
        }),
      );
    if (_powerBackup)
      add(
        "Power Backup",
        () => setState(() {
          _powerBackup = false;
          _page = 1;
        }),
      );
    if (_petAllowed)
      add(
        "Pet Friendly",
        () => setState(() {
          _petAllowed = false;
          _page = 1;
        }),
      );
    if (_femaleCaretaker)
      add(
        "Female Caretaker",
        () => setState(() {
          _femaleCaretaker = false;
          _page = 1;
        }),
      );
    if (_pgFor != "Anyone")
      add(
        "$_pgFor PG",
        () => setState(() {
          _pgFor = "Anyone";
          _page = 1;
        }),
      );
    if (_filterCity != "All")
      add(
        _filterCity,
        () => setState(() {
          _filterCity = "All";
          _locality = "";
          _page = 1;
        }),
      );
    if (chips.isEmpty) return const SizedBox.shrink();
    chips.add(
      GestureDetector(
        onTap: _resetAll,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          decoration: BoxDecoration(
            border: Border.all(color: kRed, width: 1.5),
            borderRadius: BorderRadius.circular(20),
          ),
          child: const Text(
            "Clear All",
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: kRed,
            ),
          ),
        ),
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Wrap(spacing: 8, runSpacing: 6, children: chips),
    );
  }

  Widget _aChip(String label, VoidCallback onRemove) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
    decoration: BoxDecoration(
      color: kGreenLight,
      border: Border.all(color: kGreenMid),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: kGreenDark,
          ),
        ),
        const SizedBox(width: 4),
        GestureDetector(
          onTap: onRemove,
          child: const Icon(Icons.close, size: 14, color: kGreenDark),
        ),
      ],
    ),
  );

  Widget _buildSkeleton(bool isMobile) {
    if (isMobile) {
      return Column(
        children: List.generate(
          3,
          (_) => Container(
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              children: [
                _shim(
                  double.infinity,
                  200,
                  radius: const BorderRadius.vertical(top: Radius.circular(14)),
                ),
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    children: [
                      _shim(double.infinity, 14),
                      const SizedBox(height: 8),
                      _shim(200, 12),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 320,
        mainAxisSpacing: 14,
        crossAxisSpacing: 14,
        childAspectRatio: 0.68,
      ),
      itemCount: 6,
      itemBuilder: (_, __) => Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          children: [
            _shim(
              double.infinity,
              200,
              radius: const BorderRadius.vertical(top: Radius.circular(14)),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                children: [
                  _shim(double.infinity, 14),
                  const SizedBox(height: 8),
                  _shim(160, 12),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _shim(double w, double h, {BorderRadius? radius}) => Container(
    width: w,
    height: h,
    decoration: BoxDecoration(
      color: const Color(0xFFEEEFF1),
      borderRadius: radius ?? BorderRadius.circular(6),
    ),
  );

  Widget _buildError() => Container(
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: const Color(0xFFFFF0F0),
      border: Border.all(color: const Color(0xFFFFB3B3)),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      children: [
        const Icon(Icons.warning_amber_rounded, color: kRed, size: 20),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            _error!,
            style: const TextStyle(color: Color(0xFFC0392B), fontSize: 13),
          ),
        ),
        TextButton(
          onPressed: _fetchProperties,
          child: const Text("Retry", style: TextStyle(color: kGreen)),
        ),
      ],
    ),
  );

  Widget _buildEmpty() => Center(
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 60),
      child: Column(
        children: [
          Container(
            width: 80,
            height: 80,
            decoration: const BoxDecoration(
              color: kGreenLight,
              shape: BoxShape.circle,
            ),
            child: const Center(
              child: Icon(Icons.apartment_outlined, size: 40, color: kGreen),
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            "No PGs found",
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: kText,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            "Try adjusting your filters or search.",
            style: TextStyle(fontSize: 13, color: kText3),
          ),
          const SizedBox(height: 20),
          ElevatedButton(
            onPressed: _resetAll,
            style: ElevatedButton.styleFrom(
              backgroundColor: kGreen,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              elevation: 0,
            ),
            child: const Text(
              "Clear Filters",
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _buildGrid(List<dynamic> list, bool isMobile) {
    if (isMobile) {
      return ListView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: list.length,
        itemBuilder: (ctx, i) =>
            _buildCardMobile(list[i] as Map<String, dynamic>),
      );
    }
    final width = MediaQuery.of(context).size.width;
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: width < 1024 ? 2 : 3,
        mainAxisSpacing: 14,
        crossAxisSpacing: 14,
        childAspectRatio: width < 1024 ? 0.68 : 0.65,
      ),
      itemCount: list.length,
      itemBuilder: (ctx, i) => _buildCardGrid(list[i] as Map<String, dynamic>),
    );
  }

  Widget _cardImage(Map<String, dynamic> p, double height) {
    final images = p["images"] as List<dynamic>? ?? [];
    final isSaved = _saved[p["id"]?.toString()] ?? false;
    final gLabel = _genderLabel(p);
    final gColor = _genderColor(p);
    final gateVal = p["gateClosingTime"]?.toString() ?? "";

    return Stack(
      children: [
        ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(14)),
          child: images.isNotEmpty
              ? Image.network(
                  images[0].toString(),
                  height: height,
                  width: double.infinity,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => _noImg(height),
                )
              : _noImg(height),
        ),
        Positioned(
          top: 10,
          left: 10,
          child: _badge(
            gLabel,
            gColor,
            icon: gLabel == "Girls"
                ? Icons.female
                : gLabel == "Boys"
                ? Icons.male
                : Icons.people,
          ),
        ),
        if (gateVal == "24 Hours")
          Positioned(
            top: 10,
            left: gLabel.length * 7 + 52.0,
            child: _badge(
              "24Hr",
              Colors.black54,
              icon: Icons.lock_open_outlined,
            ),
          ),
        if (p["isDraft"] != true)
          Positioned(
            top: 10,
            right: 44,
            child: _badge(
              "Verified",
              Colors.black54.withOpacity(0.75),
              icon: Icons.verified,
            ),
          ),
        Positioned(
          bottom: 10,
          left: 10,
          child: _badge(timeAgo(p["createdAt"]?.toString()), Colors.black54),
        ),
        if (images.length > 1)
          Positioned(
            bottom: 10,
            right: 44,
            child: _badge(
              "${images.length} photos",
              Colors.black54,
              icon: Icons.photo_library_outlined,
            ),
          ),
        Positioned(
          top: 6,
          right: 6,
          child: Column(
            children: [
              _iconBtn(
                isSaved ? Icons.favorite : Icons.favorite_border,
                color: isSaved ? kRed : Colors.white,
                bgColor: isSaved ? Colors.white : Colors.black38,
                onTap: () =>
                    setState(() => _saved[p["id"].toString()] = !isSaved),
              ),
              const SizedBox(height: 6),
              _iconBtn(
                Icons.share_outlined,
                color: Colors.white,
                bgColor: Colors.black38,
                onTap: () {},
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _badge(String label, Color bg, {IconData? icon}) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
    decoration: BoxDecoration(
      color: bg,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[
          Icon(icon, size: 11, color: Colors.white),
          const SizedBox(width: 3),
        ],
        Text(
          label,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 10,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    ),
  );

  Widget _cardBody(Map<String, dynamic> p, {bool isGrid = false}) {
    final price = _getPrice(p);
    final roomType = jsonText(p["roomType"]);
    final mealsText = jsonText(p["meals"]) ?? jsonText(p["mealsIncluded"]);
    final deposit = int.tryParse(p["deposit"]?.toString() ?? "") ?? 0;
    final hasWifi = _hasAmenity(p, "wifi");
    final hasAC = _hasAmenity(p, "ac");
    final gateTime = p["gateClosingTime"]?.toString() ?? "";
    final amenities = parseJson(p["societyAmenities"]);

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  _getTitle(p),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: kText,
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    price ?? "N/A",
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: price != null ? kGreen : kText3,
                    ),
                  ),
                  if (price != null)
                    const Text(
                      "/month",
                      style: TextStyle(fontSize: 10, color: kText3),
                    ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 3),
          Row(
            children: [
              const Icon(Icons.location_on, size: 12, color: kGreen),
              const SizedBox(width: 3),
              Expanded(
                child: Text(
                  _getAddress(p),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 11, color: kText2),
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: deposit == 0
                ? const Row(
                    children: [
                      Icon(Icons.money_off, size: 12, color: kGreen),
                      SizedBox(width: 3),
                      Text(
                        "No deposit",
                        style: TextStyle(
                          fontSize: 11,
                          color: kGreen,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  )
                : Row(
                    children: [
                      const Icon(
                        Icons.account_balance_wallet_outlined,
                        size: 12,
                        color: kText3,
                      ),
                      const SizedBox(width: 3),
                      Text(
                        "Rs.${formatIndian(deposit)} deposit",
                        style: const TextStyle(fontSize: 11, color: kText3),
                      ),
                    ],
                  ),
          ),
          const SizedBox(height: 7),
          Wrap(
            spacing: 5,
            runSpacing: 5,
            children: [
              if (roomType != null)
                _iChip(
                  Icons.bed_outlined,
                  roomType.split(",")[0].trim(),
                  kGreenLight,
                  kGreenDark,
                ),
              if (mealsText != null)
                _iChip(
                  Icons.restaurant_outlined,
                  "Meals incl.",
                  const Color(0xFFFFF3E0),
                  const Color(0xFFB45309),
                ),
              if (hasWifi)
                _iChip(
                  Icons.wifi,
                  "WiFi",
                  const Color(0xFFEFF6FF),
                  const Color(0xFF1D4ED8),
                ),
              if (hasAC)
                _iChip(
                  Icons.ac_unit,
                  "AC",
                  const Color(0xFFEFF6FF),
                  const Color(0xFF1D4ED8),
                ),
              if (gateTime == "24 Hours")
                _iChip(
                  Icons.lock_open_outlined,
                  "24Hr Gate",
                  const Color(0xFFF0FDF4),
                  const Color(0xFF166534),
                ),
              if (p["petAllowed"] == true)
                _iChip(
                  Icons.pets,
                  "Pet OK",
                  const Color(0xFFFFF7ED),
                  const Color(0xFFC2410C),
                ),
              if (p["femaleCaretaker"] == true)
                _iChip(
                  Icons.security,
                  "Female Guard",
                  const Color(0xFFFDF2F8),
                  const Color(0xFF9D174D),
                ),
            ],
          ),
          const SizedBox(height: 6),
          if (amenities.isNotEmpty)
            Wrap(
              spacing: 4,
              runSpacing: 4,
              children: amenities
                  .take(3)
                  .map((a) => _tag(a.toString()))
                  .toList(),
            ),
          if (isGrid) const Spacer(),
          const SizedBox(height: 8),
          const Divider(color: kBorder, height: 1),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () {
                    final id = int.tryParse(p["id"].toString());
                    if (id != null)
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => PropertyDetailScreen(propertyId: id),
                        ),
                      );
                  },
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: kBorder, width: 1.5),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    padding: EdgeInsets.symmetric(vertical: isGrid ? 8 : 10),
                  ),
                  child: const Text(
                    "View Details",
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: kText,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () async {
                    final mobile = p["mobileNo"]?.toString();
                    if (mobile != null && mobile.isNotEmpty) {
                      final uri = Uri.parse("tel:$mobile");
                      if (await canLaunchUrl(uri)) await launchUrl(uri);
                    }
                  },
                  icon: const Icon(
                    Icons.call_outlined,
                    size: 14,
                    color: Colors.white,
                  ),
                  label: const Text(
                    "Contact",
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: kGreen,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    padding: EdgeInsets.symmetric(vertical: isGrid ? 8 : 10),
                    elevation: 0,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCardMobile(Map<String, dynamic> p) => Container(
    margin: const EdgeInsets.only(bottom: 12),
    decoration: BoxDecoration(
      color: kCard,
      borderRadius: BorderRadius.circular(14),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withOpacity(0.06),
          blurRadius: 10,
          offset: const Offset(0, 2),
        ),
      ],
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [_cardImage(p, 200), _cardBody(p)],
    ),
  );

  Widget _buildCardGrid(Map<String, dynamic> p) => Container(
    decoration: BoxDecoration(
      color: kCard,
      borderRadius: BorderRadius.circular(14),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withOpacity(0.06),
          blurRadius: 10,
          offset: const Offset(0, 2),
        ),
      ],
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _cardImage(p, 180),
        Expanded(child: _cardBody(p, isGrid: true)),
      ],
    ),
  );

  Widget _noImg(double h) => Container(
    height: h,
    width: double.infinity,
    decoration: const BoxDecoration(
      color: kGreenLight,
      borderRadius: BorderRadius.vertical(top: Radius.circular(14)),
    ),
    child: const Center(
      child: Icon(Icons.apartment_outlined, size: 40, color: kGreenMid),
    ),
  );

  Widget _iconBtn(
    IconData icon, {
    required Color color,
    required Color bgColor,
    required VoidCallback onTap,
  }) => GestureDetector(
    onTap: onTap,
    child: Container(
      width: 32,
      height: 32,
      decoration: BoxDecoration(color: bgColor, shape: BoxShape.circle),
      child: Center(child: Icon(icon, color: color, size: 15)),
    ),
  );

  Widget _iChip(IconData icon, String label, Color bg, Color textColor) =>
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(6),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 11, color: textColor),
            const SizedBox(width: 3),
            Text(
              label,
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                color: textColor,
              ),
            ),
          ],
        ),
      );

  Widget _tag(String label) {
    if (label.isEmpty) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: kBg,
        border: Border.all(color: kBorder),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w500,
          color: kText2,
        ),
      ),
    );
  }

  Widget _buildPagination(bool isMobile) {
    final total = _totalPages;
    List<int> pages;
    if (total <= 5)
      pages = List.generate(total, (i) => i + 1);
    else if (_page <= 3)
      pages = [1, 2, 3, 4, 5];
    else if (_page >= total - 2)
      pages = List.generate(5, (i) => total - 4 + i);
    else
      pages = [_page - 2, _page - 1, _page, _page + 1, _page + 2];
    if (isMobile && total > 3) {
      if (_page <= 2)
        pages = [1, 2, 3];
      else if (_page >= total - 1)
        pages = [total - 2, total - 1, total];
      else
        pages = [_page - 1, _page, _page + 1];
    }
    return Padding(
      padding: const EdgeInsets.only(top: 24, bottom: 12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          _pBtn("<", _page > 1, () {
            setState(() => _page--);
            _scrollTop();
          }),
          ...pages.map(
            (n) => _pBtn(n.toString(), true, () {
              setState(() => _page = n);
              _scrollTop();
            }, active: _page == n),
          ),
          if (!isMobile && total > 5 && _page < total - 2) ...[
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 4),
              child: Text("...", style: TextStyle(color: kText3)),
            ),
            _pBtn(total.toString(), true, () {
              setState(() => _page = total);
              _scrollTop();
            }),
          ],
          _pBtn(">", _page < total, () {
            setState(() => _page++);
            _scrollTop();
          }),
        ],
      ),
    );
  }

  Widget _pBtn(
    String label,
    bool enabled,
    VoidCallback onTap, {
    bool active = false,
  }) => GestureDetector(
    onTap: enabled ? onTap : null,
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      margin: const EdgeInsets.symmetric(horizontal: 3),
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        color: active ? kGreen : Colors.white,
        border: Border.all(color: active ? kGreen : kBorder, width: 1.5),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Center(
        child: Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: active ? Colors.white : (enabled ? kText2 : kText3),
          ),
        ),
      ),
    ),
  );

  Widget _buildBottomBar() => Container(
    decoration: const BoxDecoration(
      color: Colors.white,
      border: Border(top: BorderSide(color: kBorder)),
      boxShadow: [
        BoxShadow(color: Colors.black12, blurRadius: 8, offset: Offset(0, -2)),
      ],
    ),
    child: SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            Expanded(
              child: SizedBox(
                height: 38,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: kPgForOpts.map((t) {
                    final active = _pgFor == t;
                    Color chipColor = kGreen;
                    if (t == "Boys") chipColor = kBlue;
                    if (t == "Girls") chipColor = kRed;
                    return GestureDetector(
                      onTap: () => setState(() {
                        _pgFor = t;
                        _page = 1;
                      }),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 150),
                        margin: const EdgeInsets.only(right: 8),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: active ? chipColor : kBg,
                          border: Border.all(
                            color: active ? chipColor : kBorder,
                            width: 1.5,
                          ),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              t == "Boys"
                                  ? Icons.male
                                  : t == "Girls"
                                  ? Icons.female
                                  : Icons.people,
                              size: 14,
                              color: active ? Colors.white : kText2,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              t,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: active ? Colors.white : kText2,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),
            ),
            const SizedBox(width: 10),
            GestureDetector(
              onTap: () => _showMobileFilter(context),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 150),
                height: 38,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                  color: _filterCount > 0 ? kGreen : Colors.white,
                  border: Border.all(
                    color: _filterCount > 0 ? kGreen : kBorder,
                    width: 1.5,
                  ),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.tune_rounded,
                      size: 16,
                      color: _filterCount > 0 ? Colors.white : kText2,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      _filterCount > 0 ? "Filters ($_filterCount)" : "Filters",
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: _filterCount > 0 ? Colors.white : kText2,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );

  void _showMobileFilter(BuildContext ctx) {
    showModalBottomSheet(
      context: ctx,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => StatefulBuilder(
        builder: (ctx2, setSheet) {
          void tS(
            List<String> list,
            String val,
            void Function(List<String>) setter,
          ) {
            final copy = List<String>.from(list);
            copy.contains(val) ? copy.remove(val) : copy.add(val);
            setter(copy);
            setSheet(() {});
            setState(() => _page = 1);
          }

          Widget cRow(
            List<String> items,
            bool Function(String) isA,
            void Function(String) onT, {
            bool single = false,
          }) => Wrap(
            spacing: 6,
            runSpacing: 6,
            children: items.map((item) {
              final active = isA(item);
              return GestureDetector(
                onTap: () => onT(item),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: active ? kGreen : Colors.white,
                    border: Border.all(
                      color: active ? kGreen : kBorder,
                      width: 1.5,
                    ),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    item,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: active ? Colors.white : kText2,
                    ),
                  ),
                ),
              );
            }).toList(),
          );
          Widget tRow(String label, bool value, ValueChanged<bool> onC) =>
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        label,
                        style: const TextStyle(fontSize: 12, color: kText2),
                      ),
                    ),
                    Transform.scale(
                      scale: 0.8,
                      child: Switch(
                        value: value,
                        onChanged: onC,
                        activeColor: kGreen,
                      ),
                    ),
                  ],
                ),
              );
          Widget sLbl(String t, {IconData? icon}) => Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 13, color: kText2),
                  const SizedBox(width: 4),
                ],
                Text(
                  t.toUpperCase(),
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: kText2,
                    letterSpacing: 0.6,
                  ),
                ),
              ],
            ),
          );
          Widget div() => const Padding(
            padding: EdgeInsets.symmetric(vertical: 14),
            child: Divider(color: kBorder, height: 1),
          );

          return DraggableScrollableSheet(
            expand: false,
            initialChildSize: 0.93,
            maxChildSize: 0.96,
            minChildSize: 0.5,
            builder: (__, ctrl) => Column(
              children: [
                Container(
                  margin: const EdgeInsets.only(top: 10, bottom: 8),
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: kBorder,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Row(
                    children: [
                      const Icon(Icons.tune_rounded, size: 18, color: kGreen),
                      const SizedBox(width: 8),
                      Text(
                        "Filters${_filterCount > 0 ? ' ($_filterCount)' : ''}",
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const Spacer(),
                      TextButton(
                        onPressed: () {
                          _resetAll();
                          setSheet(() {});
                        },
                        child: const Text(
                          "Reset All",
                          style: TextStyle(color: kGreen),
                        ),
                      ),
                    ],
                  ),
                ),
                const Divider(color: kBorder, height: 1),
                Expanded(
                  child: SingleChildScrollView(
                    controller: ctrl,
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        sLbl("PG For", icon: Icons.people_outline),
                        cRow(kPgForOpts, (t) => _pgFor == t, (t) {
                          setState(() {
                            _pgFor = t;
                            _page = 1;
                          });
                          setSheet(() {});
                        }, single: true),
                        div(),
                        sLbl("Monthly Rent", icon: Icons.currency_rupee),
                        SliderTheme(
                          data: SliderTheme.of(
                            context,
                          ).copyWith(trackHeight: 3),
                          child: Slider(
                            value: _budgetMax,
                            min: 1000,
                            max: 25000,
                            divisions: 48,
                            activeColor: kGreen,
                            onChanged: (v) {
                              setState(() {
                                _budgetMax = v;
                                _page = 1;
                              });
                              setSheet(() {});
                            },
                          ),
                        ),
                        Center(
                          child: Text(
                            "Up to Rs.${formatIndian(_budgetMax.toInt())}",
                            style: const TextStyle(fontSize: 12, color: kText3),
                          ),
                        ),
                        div(),
                        sLbl(
                          "Deposit",
                          icon: Icons.account_balance_wallet_outlined,
                        ),
                        tRow("No / Zero Deposit", _noDeposit, (v) {
                          setState(() {
                            _noDeposit = v;
                            _page = 1;
                          });
                          setSheet(() {});
                        }),
                        div(),
                        sLbl("Room Type", icon: Icons.bed_outlined),
                        cRow(
                          kRoomTypes,
                          (r) => _roomTypes.contains(r),
                          (r) => tS(_roomTypes, r, (v) => _roomTypes = v),
                        ),
                        div(),
                        sLbl("Sharing / Occupancy", icon: Icons.group_outlined),
                        cRow(
                          kOccupancy,
                          (o) => _occupancy.contains(o),
                          (o) => tS(_occupancy, o, (v) => _occupancy = v),
                        ),
                        div(),
                        sLbl("Bathroom", icon: Icons.bathtub_outlined),
                        cRow(
                          kBathroomTypes,
                          (b) => _bathroomType.contains(b),
                          (b) => tS(_bathroomType, b, (v) => _bathroomType = v),
                        ),
                        div(),
                        sLbl("Furnishing", icon: Icons.chair_outlined),
                        cRow(
                          kFurnishTypes,
                          (f) => _furnishing.contains(f),
                          (f) => tS(_furnishing, f, (v) => _furnishing = v),
                        ),
                        div(),
                        sLbl("Meals", icon: Icons.restaurant_outlined),
                        cRow(
                          kMealsTypes,
                          (m) => _meals.contains(m),
                          (m) => tS(_meals, m, (v) => _meals = v),
                        ),
                        div(),
                        sLbl(
                          "Gate Closing Time",
                          icon: Icons.lock_clock_outlined,
                        ),
                        cRow(
                          kGateTimings,
                          (g) => _gateTimings.contains(g),
                          (g) => tS(_gateTimings, g, (v) => _gateTimings = v),
                        ),
                        div(),
                        sLbl("Notice Period", icon: Icons.event_note_outlined),
                        cRow(
                          kNoticePeriod,
                          (n) => _noticePeriod.contains(n),
                          (n) => tS(_noticePeriod, n, (v) => _noticePeriod = v),
                        ),
                        div(),
                        sLbl(
                          "Availability",
                          icon: Icons.calendar_today_outlined,
                        ),
                        cRow(
                          kAvailTypes,
                          (a) => _avail.contains(a),
                          (a) => tS(_avail, a, (v) => _avail = v),
                        ),
                        div(),
                        sLbl("Must-Have Amenities", icon: Icons.star_outline),
                        tRow("WiFi", _wifiRequired, (v) {
                          setState(() {
                            _wifiRequired = v;
                            _page = 1;
                          });
                          setSheet(() {});
                        }),
                        tRow("AC", _acRequired, (v) {
                          setState(() {
                            _acRequired = v;
                            _page = 1;
                          });
                          setSheet(() {});
                        }),
                        tRow("Power Backup", _powerBackup, (v) {
                          setState(() {
                            _powerBackup = v;
                            _page = 1;
                          });
                          setSheet(() {});
                        }),
                        div(),
                        sLbl("Preferences", icon: Icons.favorite_border),
                        tRow("Pet Allowed", _petAllowed, (v) {
                          setState(() {
                            _petAllowed = v;
                            _page = 1;
                          });
                          setSheet(() {});
                        }),
                        tRow("Female Caretaker", _femaleCaretaker, (v) {
                          setState(() {
                            _femaleCaretaker = v;
                            _page = 1;
                          });
                          setSheet(() {});
                        }),
                        if (_cities.length > 2) ...[
                          div(),
                          sLbl("City", icon: Icons.location_city_outlined),
                          cRow(_cities, (c) => _filterCity == c, (c) {
                            setState(() {
                              _filterCity = c;
                              _page = 1;
                            });
                            setSheet(() {});
                          }, single: true),
                        ],
                        div(),
                        sLbl("Nearby", icon: Icons.near_me_outlined),
                        cRow(
                          kNearbyOpts,
                          (n) => _nearby.contains(n),
                          (n) => tS(_nearby, n, (v) => _nearby = v),
                        ),
                        const SizedBox(height: 24),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: () => Navigator.pop(context),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: kGreen,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              padding: const EdgeInsets.symmetric(vertical: 15),
                              elevation: 0,
                            ),
                            child: Text(
                              "Show ${_filtered.length} PG${_filtered.length == 1 ? '' : 's'}",
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 15,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
