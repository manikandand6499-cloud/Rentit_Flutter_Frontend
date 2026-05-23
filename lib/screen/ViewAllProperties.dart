// // view_all_properties.dart
// // Converted from ViewAllProperties.jsx — Full properties listing screen

// import 'dart:convert';
// import 'package:flutter/material.dart';
// import 'package:flutter/services.dart';
// import 'package:http/http.dart' as http;
// import 'filter_sidebar.dart';

// const String _kBaseUrl = "http://10.128.3.103:5000";
// const String _kBaseUrl = "https://10.119.213.103.com";

// const int _kItemsPerPage = 8;

// // ─── TYPE MAP ─────────────────────────────────────────────────────────────────
// const Map<String, String> _kTypeMap = {
//   'fullhouse': 'Apartment',
//   'pg': 'PG',
//   'commercial': 'Commercial',
//   'apartment': 'Apartment',
//   'independent house/villa': 'Apartment',
//   'gated societies': 'Apartment',
//   'gated community villa': 'Apartment',
//   'office space': 'Commercial',
//   'co-working': 'Commercial',
//   'shop': 'Commercial',
//   'showroom': 'Commercial',
//   'godown/warehouse': 'Commercial',
//   'industrial shed': 'Commercial',
//   'industrial building': 'Commercial',
//   'restaurant/cafe': 'Commercial',
//   'other business': 'Commercial',
// };

// // ─── HELPERS ─────────────────────────────────────────────────────────────────
// String _norm(dynamic s) => (s ?? '')
//     .toString()
//     .toLowerCase()
//     .replaceAll(RegExp(r'[,\-\/\\]+'), ' ')
//     .replaceAll(RegExp(r'\s+'), ' ')
//     .trim();

// String _resolveType(String raw) =>
//     _kTypeMap[_norm(raw)] ?? raw;

// List<String> _tokenize(String s) => _norm(s)
//     .split(RegExp(r'\s+'))
//     .where((t) => t.length > 0)
//     .toList();

// List<dynamic> _parseJson(dynamic val) {
//   if (val == null) return [];
//   if (val is List) return val;
//   if (val is Map) return val.values.toList();
//   try {
//     final p = jsonDecode(val.toString());
//     if (p is List) return p;
//     if (p is Map) return p.values.toList();
//     return [];
//   } catch (_) {
//     return [];
//   }
// }

// String? _jsonText(dynamic val) {
//   if (val == null) return null;
//   if (val is String) return val.isEmpty ? null : val;
//   final arr = _parseJson(val);
//   return arr.isNotEmpty ? arr.join(', ') : null;
// }

// String? _fmtIndian(dynamic rent) {
//   final n = int.tryParse(rent?.toString() ?? '');
//   if (n == null || n <= 0) return null;
//   // Format with Indian locale style
//   final s = n.toString();
//   if (s.length <= 3) return '₹$s';
//   final last3 = s.substring(s.length - 3);
//   final rest = s.substring(0, s.length - 3);
//   final formatted = rest.replaceAllMapped(
//       RegExp(r'(\d{1,2})(?=(\d{2})+(?!\d))'), (m) => '${m[1]},');
//   return '₹$formatted,$last3';
// }

// String _timeAgo(dynamic d) {
//   if (d == null) return '';
//   try {
//     final date = DateTime.tryParse(d.toString());
//     if (date == null) return '';
//     final days =
//         DateTime.now().difference(date).inDays;
//     if (days == 0) return 'Today';
//     if (days == 1) return '1 day ago';
//     if (days < 7) return '$days days ago';
//     if (days < 30) {
//       final w = (days / 7).floor();
//       return '$w week${w > 1 ? "s" : ""} ago';
//     }
//     final m = (days / 30).floor();
//     return '$m month${m > 1 ? "s" : ""} ago';
//   } catch (_) {
//     return '';
//   }
// }

// String _getTitle(Map p) =>
//     p['propertyName'] ?? p['propertyType2'] ?? p['propertyType'] ?? 'Property';

// String _getAddress(Map p) {
//   final parts = [p['locality'], p['city']].where((x) => x != null).join(', ');
//   return parts.isNotEmpty ? parts : (p['city'] ?? '');
// }

// String _getLocality(Map p) => p['locality'] ?? '';

// String _locBlob(Map p) {
//   return [
//     p['city'], p['locality'], p['street'], p['location'],
//     p['landmark'], p['pincode'], p['area'], p['address'],
//     p['propertyName'], p['description'],
//   ].where((v) => v != null).map((v) => _norm(v.toString())).join(' ');
// }

// // ─── ACTIVE CHIP MODEL ────────────────────────────────────────────────────────
// class _ActiveChip {
//   final String label;
//   final VoidCallback clear;
//   const _ActiveChip({required this.label, required this.clear});
// }

// // ─── MAIN SCREEN ─────────────────────────────────────────────────────────────
// class ViewAllPropertiesScreen extends StatefulWidget {
//   // Pass URL query params equivalent as a map
//   final Map<String, String> queryParams;

//   const ViewAllPropertiesScreen({
//     super.key,
//     this.queryParams = const {},
//   });

//   @override
//   State<ViewAllPropertiesScreen> createState() =>
//       _ViewAllPropertiesScreenState();
// }

// class _ViewAllPropertiesScreenState extends State<ViewAllPropertiesScreen> {
//   final _scrollController = ScrollController();

//   // ── Data ──────────────────────────────────────────────────────────────────
//   List<Map<String, dynamic>> _properties = [];
//   bool _loading = true;
//   String? _error;
//   Map<String, bool> _saved = {};
//   int _page = 1;
//   bool _sidebarOpen = false;

//   // ── Location / Search ─────────────────────────────────────────────────────
//   late String _filterCity;
//   late String _filterLocality;
//   late String _filterStreet;
//   late String _filterPincode;
//   late String _search;
//   late String _lookingFor;
//   late PropertyFilters _filters;
//   String _sortBy = 'price-low';

//   // ── Search controller ─────────────────────────────────────────────────────
//   late TextEditingController _searchCtrl;

//   @override
//   void initState() {
//     super.initState();
//     final qp = widget.queryParams;
//     final rawType = qp['type'] ?? '';
//     final lf = _resolveType(rawType).isNotEmpty ? _resolveType(rawType) : 'All';

//     _filterCity = qp['city'] ?? 'All';
//     _filterLocality = qp['locality'] ?? '';
//     _filterStreet = qp['street'] ?? '';
//     _filterPincode = qp['pincode'] ?? '';
//     _search = qp['search'] ?? '';
//     _lookingFor = lf;
//     _filters = PropertyFilters.init(lf);
//     if (qp['bhk'] != null) {
//       _filters = _filters.copyWith(bhk: [qp['bhk']!]);
//     }
//     _searchCtrl = TextEditingController(text: _search);
//     _fetchProperties();
//   }

//   @override
//   void dispose() {
//     _scrollController.dispose();
//     _searchCtrl.dispose();
//     super.dispose();
//   }

//   // ── Fetch ─────────────────────────────────────────────────────────────────
//   Future<void> _fetchProperties() async {
//     setState(() { _loading = true; _error = null; });
//     try {
//       final token = ''; // Replace with your token storage logic
//       final uri = Uri.parse('$_kBaseUrl/property/getallpropertys');
//       final headers = <String, String>{};
//       if (token.isNotEmpty) headers['Authorization'] = 'Bearer $token';

//       final res = await http.get(uri, headers: headers);
//       final contentType = res.headers['content-type'] ?? '';

//       if (!contentType.contains('application/json')) {
//         throw Exception('Server error (${res.statusCode})');
//       }
//       if (res.statusCode != 200) {
//         final b = jsonDecode(res.body);
//         throw Exception(b['message'] ?? 'Error ${res.statusCode}');
//       }

//       final data = jsonDecode(res.body);
//       setState(() {
//         _properties = data is List
//             ? List<Map<String, dynamic>>.from(data)
//             : [];
//         _loading = false;
//       });
//     } catch (e) {
//       setState(() { _error = e.toString(); _loading = false; });
//     }
//   }

//   // ── Toggle Like ───────────────────────────────────────────────────────────
//   Future<void> _toggleLike(String id) async {
//     setState(() => _saved[id] = !(_saved[id] ?? false));
//     try {
//       final token = '';
//       final headers = <String, String>{};
//       if (token.isNotEmpty) headers['Authorization'] = 'Bearer $token';
//       final res = await http.post(
//         Uri.parse('$_kBaseUrl/like/$id'),
//         headers: headers,
//       );
//       if (res.statusCode == 200) {
//         final data = jsonDecode(res.body);
//         setState(() => _saved[id] = data['liked'] == true);
//       }
//     } catch (_) { /* optimistic */ }
//   }

//   // ── Reset ─────────────────────────────────────────────────────────────────
//   void _resetAll() {
//     setState(() {
//       _search = '';
//       _lookingFor = 'All';
//       _filterCity = 'All';
//       _filterLocality = '';
//       _filterStreet = '';
//       _filterPincode = '';
//       _filters = PropertyFilters.init('All');
//       _sortBy = 'price-low';
//       _page = 1;
//       _searchCtrl.text = '';
//     });
//   }

//   // ── Filter logic ──────────────────────────────────────────────────────────
//   List<Map<String, dynamic>> get _filtered {
//     var list = List<Map<String, dynamic>>.from(_properties);

//     // 1. City
//     if (_filterCity.isNotEmpty && _filterCity != 'All') {
//       list = list.where((p) =>
//           _norm(p['city']).contains(_norm(_filterCity))).toList();
//     }

//     // 2. Locality / street / search
//     final locationQuery = [_filterLocality, _filterStreet, _search.trim()]
//         .where((s) => s.isNotEmpty)
//         .join(' ');
//     if (locationQuery.isNotEmpty) {
//       final toks = _tokenize(locationQuery)
//           .where((t) => t.length > 2)
//           .toList();
//       if (toks.isNotEmpty) {
//         list = list.where((p) {
//           final blob = _locBlob(p);
//           return toks.every((tok) => blob.contains(tok));
//         }).toList();
//       }
//     }

//     // 3. Pincode
//     if (_filterPincode.trim().isNotEmpty) {
//       list = list.where((p) =>
//           _norm(p['pincode'] ?? '').contains(_norm(_filterPincode))).toList();
//     }

//     // 4. Property type
//     if (_lookingFor.isNotEmpty && _lookingFor != 'All') {
//       list = list.where((p) {
//         final resolved = [
//           _resolveType(p['propertyType'] ?? ''),
//           _resolveType(p['category'] ?? ''),
//           _resolveType(p['propertyType2'] ?? ''),
//           _resolveType(p['listingType'] ?? ''),
//         ];
//         return resolved.contains(_lookingFor);
//       }).toList();
//     }

//     // 5. Rent range
//     list = list.where((p) {
//       final rent = double.tryParse(p['rent']?.toString() ?? '') ?? 0;
//       return rent == 0 ||
//           (rent >= _filters.rentMin && rent <= _filters.rentMax);
//     }).toList();

//     // 6. PG-specific
//     if (_lookingFor == 'PG') {
//       if (_filters.pgFor.isNotEmpty) {
//         final pf = _norm(_filters.pgFor);
//         list = list.where((p) =>
//             _norm('${p['pgFor'] ?? ''}${p['gender'] ?? ''}${p['preferredFor'] ?? ''}')
//                 .contains(pf)).toList();
//       }
//       if (_filters.roomTypes.isNotEmpty) {
//         list = list.where((p) {
//           final rt = _norm('${p['roomType'] ?? ''}${p['bhkType'] ?? ''}${p['roomSharing'] ?? ''}');
//           return _filters.roomTypes.any((r) => rt.contains(_norm(r)));
//         }).toList();
//       }
//       if (_filters.preferredFor.isNotEmpty) {
//         list = list.where((p) {
//           final pf = _norm('${p['preferredFor'] ?? ''}${p['suitableFor'] ?? ''}');
//           return _filters.preferredFor.any((r) => pf.contains(_norm(r)));
//         }).toList();
//       }
//       if (_filters.foodIncluded.isNotEmpty) {
//         list = list.where((p) {
//           final fi = _parseJson(p['foodIncluded'])
//               .map((v) => _norm(v.toString())).join(' ');
//           return _filters.foodIncluded.any((r) => fi.contains(_norm(r)));
//         }).toList();
//       }
//       if (_filters.showOnlyPG.contains('With Photos')) {
//         list = list.where((p) {
//           final imgs = p['images'];
//           return imgs is List && imgs.isNotEmpty;
//         }).toList();
//       }
//       if (_filters.showOnlyPG.contains('Attached Bathroom')) {
//         list = list.where((p) =>
//             p['attachedBathroom'] == true ||
//             _norm('${p['bathroom'] ?? ''}${p['bathroomType'] ?? ''}')
//                 .contains('attached')).toList();
//       }
//     }

//     // 7. Apartment-specific
//     if (_lookingFor == 'Apartment') {
//       if (_filters.bhk.isNotEmpty) {
//         list = list.where((p) =>
//             _filters.bhk.any((b) =>
//                 _norm('${p['bhkType'] ?? ''}${p['bhk'] ?? ''}').contains(_norm(b)))).toList();
//       }
//       if (_filters.tenants.isNotEmpty) {
//         list = list.where((p) {
//           final pt = _parseJson(p['preferredTenant'])
//               .map((v) => _norm(v.toString())).join(' ');
//           return _filters.tenants.any((t) => pt.contains(_norm(t)));
//         }).toList();
//       }
//       if (_filters.aptTypes.isNotEmpty) {
//         list = list.where((p) {
//           final types = [
//             _resolveType(p['propertyType'] ?? ''),
//             _resolveType(p['category'] ?? ''),
//             _resolveType(p['propertyType2'] ?? ''),
//             _norm(p['propertyType'] ?? ''),
//             _norm(p['category'] ?? ''),
//             _norm(p['propertyType2'] ?? ''),
//           ];
//           return _filters.aptTypes.any((t) => types.contains(_norm(t)));
//         }).toList();
//       }
//       if (_filters.aptFurnishing.isNotEmpty) {
//         list = list.where((p) {
//           final f = _norm(_jsonText(p['furnishing']) ?? p['furnishing'] ?? '');
//           return _filters.aptFurnishing.any((fn) => f.contains(_norm(fn)));
//         }).toList();
//       }
//       if (_filters.aptParking.isNotEmpty) {
//         list = list.where((p) {
//           final pk = _norm(_jsonText(p['parking']) ?? p['parking'] ?? '');
//           return _filters.aptParking.any((pk2) => pk.contains(_norm(pk2)));
//         }).toList();
//       }
//       if (_filters.availability.isNotEmpty) {
//         list = list.where((p) {
//           final a = _norm('${p['availability'] ?? ''}${p['availabilityDay'] ?? ''}${p['availableFrom'] ?? ''}');
//           return _filters.availability.any((av) => a.contains(_norm(av)));
//         }).toList();
//       }
//       if (_filters.showLeaseOnly) {
//         list = list.where((p) =>
//             p['isLease'] == true ||
//             _norm(p['listingType'] ?? '').contains('lease')).toList();
//       }
//     }

//     // 8. Commercial-specific
//     if (_lookingFor == 'Commercial') {
//       if (_filters.commTypes.isNotEmpty) {
//         list = list.where((p) {
//           final rawType = _norm('${p['propertyType'] ?? ''}${p['category'] ?? ''}');
//           return _filters.commTypes.any((t) => rawType.contains(_norm(t)));
//         }).toList();
//       }
//       if (_filters.commFurnishing.isNotEmpty) {
//         list = list.where((p) {
//           final f = _norm(_jsonText(p['furnishing']) ?? p['furnishing'] ?? '');
//           return _filters.commFurnishing.any((fn) => f.contains(_norm(fn)));
//         }).toList();
//       }
//       if (_filters.commParking.isNotEmpty) {
//         list = list.where((p) {
//           final pk = _norm(_jsonText(p['parking']) ?? p['parking'] ?? '');
//           return _filters.commParking.any((pk2) => pk.contains(_norm(pk2)));
//         }).toList();
//       }
//       if (_filters.buildingType.isNotEmpty) {
//         list = list.where((p) {
//           final bt = _norm('${p['buildingType'] ?? ''}${p['propertyType'] ?? ''}');
//           return _filters.buildingType.any((b) => bt.contains(_norm(b)));
//         }).toList();
//       }
//       if (_filters.availability.isNotEmpty) {
//         list = list.where((p) {
//           final a = _norm('${p['availability'] ?? ''}${p['availabilityDay'] ?? ''}${p['availableFrom'] ?? ''}');
//           return _filters.availability.any((av) => a.contains(_norm(av)));
//         }).toList();
//       }
//       if (_filters.builtAreaMin > 0 || _filters.builtAreaMax < 100000) {
//         list = list.where((p) {
//           final area = double.tryParse(
//                   '${p['builtUpArea'] ?? p['builtupArea'] ?? p['area'] ?? ''}')
//               ?? 0;
//           return area == 0 ||
//               (area >= _filters.builtAreaMin &&
//                   area <= _filters.builtAreaMax);
//         }).toList();
//       }
//     }

//     // 9. Sort
//     if (_sortBy == 'newest') {
//       list.sort((a, b) =>
//           DateTime.tryParse(b['createdAt']?.toString() ?? '')
//               ?.compareTo(DateTime.tryParse(a['createdAt']?.toString() ?? '') ?? DateTime(0)) ?? 0);
//     } else if (_sortBy == 'oldest') {
//       list.sort((a, b) =>
//           DateTime.tryParse(a['createdAt']?.toString() ?? '')
//               ?.compareTo(DateTime.tryParse(b['createdAt']?.toString() ?? '') ?? DateTime(0)) ?? 0);
//     } else if (_sortBy == 'price-low') {
//       list.sort((a, b) =>
//           (double.tryParse(a['rent']?.toString() ?? '') ?? 0)
//               .compareTo(double.tryParse(b['rent']?.toString() ?? '') ?? 0));
//     } else if (_sortBy == 'price-high') {
//       list.sort((a, b) =>
//           (double.tryParse(b['rent']?.toString() ?? '') ?? 0)
//               .compareTo(double.tryParse(a['rent']?.toString() ?? '') ?? 0));
//     }

//     return list;
//   }

//   // ── Filter count ─────────────────────────────────────────────────────────
//   int get _filterCount {
//     int n = 0;
//     final f = _filters;
//     if (_filterCity != 'All') n++;
//     if (_filterLocality.isNotEmpty) n++;
//     if (_filterStreet.isNotEmpty) n++;
//     if (_filterPincode.isNotEmpty) n++;
//     if (f.pgFor.isNotEmpty) n++;
//     n += f.roomTypes.length +
//         f.preferredFor.length +
//         f.foodIncluded.length +
//         f.showOnlyPG.length;
//     if (f.removeSeenPG) n++;
//     n += f.bhk.length +
//         f.tenants.length +
//         f.aptTypes.length +
//         f.aptFurnishing.length +
//         f.aptParking.length;
//     if (f.visitNext2Days) n++;
//     if (f.ownerHostingVisit) n++;
//     if (f.showLeaseOnly) n++;
//     n += f.commTypes.length +
//         f.commFurnishing.length +
//         f.commParking.length +
//         f.buildingType.length;
//     n += f.availability.length;
//     final defaultMax = _lookingFor == 'Commercial'
//         ? 10000000.0
//         : _lookingFor == 'Apartment'
//             ? 500000.0
//             : 100000.0;
//     if (f.rentMin > 0 || f.rentMax < defaultMax) n++;
//     if (_lookingFor == 'Commercial' &&
//         (f.builtAreaMin > 0 || f.builtAreaMax < 100000)) n++;
//     return n;
//   }

//   // ── Active chips ──────────────────────────────────────────────────────────
//   List<_ActiveChip> get _activeChips {
//     final chips = <_ActiveChip>[];
//     final f = _filters;

//     if (_filterCity != 'All') chips.add(_ActiveChip(label: '📍 $_filterCity', clear: () => setState(() { _filterCity = 'All'; _page = 1; })));
//     if (_filterLocality.isNotEmpty) chips.add(_ActiveChip(label: _filterLocality, clear: () => setState(() { _filterLocality = ''; _page = 1; })));
//     if (_filterStreet.isNotEmpty) chips.add(_ActiveChip(label: _filterStreet, clear: () => setState(() { _filterStreet = ''; _page = 1; })));
//     if (_filterPincode.isNotEmpty) chips.add(_ActiveChip(label: '📮 $_filterPincode', clear: () => setState(() { _filterPincode = ''; _page = 1; })));
//     if (f.pgFor.isNotEmpty) chips.add(_ActiveChip(label: 'PG: ${f.pgFor}', clear: () => setState(() { _filters = _filters.copyWith(pgFor: ''); _page = 1; })));

//     for (final v in f.roomTypes) chips.add(_ActiveChip(label: v, clear: () => setState(() { _filters = _filters.copyWith(roomTypes: f.roomTypes.where((x) => x != v).toList()); _page = 1; })));
//     for (final v in f.bhk) chips.add(_ActiveChip(label: v, clear: () => setState(() { _filters = _filters.copyWith(bhk: f.bhk.where((x) => x != v).toList()); _page = 1; })));
//     for (final v in f.tenants) chips.add(_ActiveChip(label: v, clear: () => setState(() { _filters = _filters.copyWith(tenants: f.tenants.where((x) => x != v).toList()); _page = 1; })));
//     for (final v in f.aptTypes) chips.add(_ActiveChip(label: v, clear: () => setState(() { _filters = _filters.copyWith(aptTypes: f.aptTypes.where((x) => x != v).toList()); _page = 1; })));
//     for (final v in f.aptFurnishing) chips.add(_ActiveChip(label: v, clear: () => setState(() { _filters = _filters.copyWith(aptFurnishing: f.aptFurnishing.where((x) => x != v).toList()); _page = 1; })));
//     for (final v in f.aptParking) chips.add(_ActiveChip(label: '🅿 $v', clear: () => setState(() { _filters = _filters.copyWith(aptParking: f.aptParking.where((x) => x != v).toList()); _page = 1; })));
//     for (final v in f.commTypes) chips.add(_ActiveChip(label: v, clear: () => setState(() { _filters = _filters.copyWith(commTypes: f.commTypes.where((x) => x != v).toList()); _page = 1; })));
//     for (final v in f.commFurnishing) chips.add(_ActiveChip(label: v, clear: () => setState(() { _filters = _filters.copyWith(commFurnishing: f.commFurnishing.where((x) => x != v).toList()); _page = 1; })));
//     for (final v in f.commParking) chips.add(_ActiveChip(label: v, clear: () => setState(() { _filters = _filters.copyWith(commParking: f.commParking.where((x) => x != v).toList()); _page = 1; })));
//     for (final v in f.buildingType) chips.add(_ActiveChip(label: v, clear: () => setState(() { _filters = _filters.copyWith(buildingType: f.buildingType.where((x) => x != v).toList()); _page = 1; })));
//     for (final v in f.availability) chips.add(_ActiveChip(label: v, clear: () => setState(() { _filters = _filters.copyWith(availability: f.availability.where((x) => x != v).toList()); _page = 1; })));

//     if (f.visitNext2Days) chips.add(_ActiveChip(label: 'Visit: 2 days', clear: () => setState(() { _filters = _filters.copyWith(visitNext2Days: false); _page = 1; })));
//     if (f.ownerHostingVisit) chips.add(_ActiveChip(label: 'Owner hosting', clear: () => setState(() { _filters = _filters.copyWith(ownerHostingVisit: false); _page = 1; })));
//     if (f.showLeaseOnly) chips.add(_ActiveChip(label: 'Lease only', clear: () => setState(() { _filters = _filters.copyWith(showLeaseOnly: false); _page = 1; })));

//     return chips;
//   }

//   String get _locationLabel {
//     return [_filterLocality, _filterStreet, _filterCity != 'All' ? _filterCity : '']
//         .where((s) => s.isNotEmpty)
//         .join(', ')
//         .takeIfNotEmpty() ?? 'All Cities';
//   }

//   // ─── BUILD ────────────────────────────────────────────────────────────────
//   @override
//   Widget build(BuildContext context) {
//     final filtered = _filtered;
//     final totalPages = (filtered.length / _kItemsPerPage).ceil().clamp(1, 9999);
//     final paginated = filtered
//         .skip((_page - 1) * _kItemsPerPage)
//         .take(_kItemsPerPage)
//         .toList();
//     final isMobile = MediaQuery.of(context).size.width < 900;
//     final chips = _activeChips;

//     return Scaffold(
//       backgroundColor: kBg,
//       body: Stack(
//         children: [
//           Column(
//             children: [
//               _buildNavBar(),
//               Expanded(
//                 child: Row(
//                   crossAxisAlignment: CrossAxisAlignment.start,
//                   children: [
//                     // Sidebar (desktop)
//                     if (!isMobile)
//                       Padding(
//                         padding: const EdgeInsets.only(
//                             left: 16, top: 16, bottom: 40),
//                         child: FilterSidebar(
//                           filters: _filters,
//                           onFiltersChanged: (f) =>
//                               setState(() => _filters = f),
//                           lookingFor: _lookingFor,
//                           onLookingForChanged: (v) =>
//                               setState(() => _lookingFor = v),
//                           filterCount: _filterCount,
//                           isOpen: false,
//                           onClose: () {},
//                           onReset: _resetAll,
//                           onPageReset: () =>
//                               setState(() => _page = 1),
//                         ),
//                       ),

//                     // Main content
//                     Expanded(
//                       child: SingleChildScrollView(
//                         controller: _scrollController,
//                         padding: EdgeInsets.only(
//                           left: 16,
//                           right: 16,
//                           top: 16,
//                           bottom: isMobile ? 100 : 40,
//                         ),
//                         child: Column(
//                           crossAxisAlignment:
//                               CrossAxisAlignment.start,
//                           children: [
//                             _buildMainHeader(filtered.length),
//                             if (chips.isNotEmpty) _buildChipsBar(chips),
//                             const SizedBox(height: 4),
//                             if (_loading) _buildSkeletons(),
//                             if (_error != null) _buildError(),
//                             if (!_loading && _error == null && paginated.isEmpty) _buildEmpty(),
//                             if (!_loading && _error == null && paginated.isNotEmpty)
//                               _buildGrid(paginated),
//                             if (!_loading && _error == null && totalPages > 1)
//                               _buildPagination(totalPages),
//                           ],
//                         ),
//                       ),
//                     ),
//                   ],
//                 ),
//               ),
//             ],
//           ),

//           // Mobile sidebar overlay
//           if (isMobile)
//             FilterSidebar(
//               filters: _filters,
//               onFiltersChanged: (f) => setState(() => _filters = f),
//               lookingFor: _lookingFor,
//               onLookingForChanged: (v) =>
//                   setState(() => _lookingFor = v),
//               filterCount: _filterCount,
//               isOpen: _sidebarOpen,
//               onClose: () =>
//                   setState(() => _sidebarOpen = false),
//               onReset: _resetAll,
//               onPageReset: () => setState(() => _page = 1),
//             ),
//         ],
//       ),
//       bottomNavigationBar: isMobile ? _buildBottomBar() : null,
//     );
//   }

//   // ── NavBar ────────────────────────────────────────────────────────────────
//   Widget _buildNavBar() {
//     return Container(
//       height: 58,
//       color: kCard,
//       padding: const EdgeInsets.symmetric(horizontal: 18),
//       decoration: const BoxDecoration(
//         border: Border(bottom: BorderSide(color: kBorder)),
//         boxShadow: [
//           BoxShadow(
//               color: Color(0x10000000),
//               blurRadius: 4,
//               offset: Offset(0, 1))
//         ],
//       ),
//       child: Row(
//         children: [
//           // Brand
//           GestureDetector(
//             onTap: () =>
//                 Navigator.of(context).pushNamed('/home'),
//             child: Row(
//               children: [
//                 const Text('🏠', style: TextStyle(fontSize: 18)),
//                 const SizedBox(width: 6),
//                 const Text(
//                   'Rentit',
//                   style: TextStyle(
//                     fontSize: 19,
//                     color: kGreen,
//                     fontStyle: FontStyle.italic,
//                     fontWeight: FontWeight.w400,
//                   ),
//                 ),
//               ],
//             ),
//           ),
//           const SizedBox(width: 12),

//           // Category links (desktop)
//           if (MediaQuery.of(context).size.width >= 900)
//             ...kCategories.where((t) => t != 'All').map((t) {
//               final on = _lookingFor == t;
//               return GestureDetector(
//                 onTap: () =>
//                     setState(() { _lookingFor = t; _page = 1; }),
//                 child: Container(
//                   margin: const EdgeInsets.symmetric(horizontal: 2),
//                   padding: const EdgeInsets.symmetric(
//                       horizontal: 9, vertical: 5),
//                   decoration: BoxDecoration(
//                     color: on ? kGreenLight : Colors.transparent,
//                     borderRadius: BorderRadius.circular(6),
//                   ),
//                   child: Text(
//                     t,
//                     style: TextStyle(
//                       fontSize: 13,
//                       fontWeight: FontWeight.w500,
//                       color: on ? kGreen : kText2,
//                     ),
//                   ),
//                 ),
//               );
//             }),

//           // Search bar
//           Expanded(
//             child: Padding(
//               padding:
//                   const EdgeInsets.symmetric(horizontal: 12),
//               child: Container(
//                 height: 36,
//                 padding:
//                     const EdgeInsets.symmetric(horizontal: 13),
//                 decoration: BoxDecoration(
//                   color: kBg,
//                   border: Border.all(color: kBorder, width: 1.5),
//                   borderRadius: BorderRadius.circular(24),
//                 ),
//                 child: Row(
//                   children: [
//                     const Icon(Icons.search,
//                         size: 14, color: kText3),
//                     const SizedBox(width: 8),
//                     Expanded(
//                       child: TextField(
//                         controller: _searchCtrl,
//                         style: const TextStyle(
//                             fontSize: 13.5, color: kText1),
//                         decoration: const InputDecoration(
//                           border: InputBorder.none,
//                           hintText:
//                               'Search city, locality, type…',
//                           hintStyle: TextStyle(
//                               fontSize: 13.5, color: kText3),
//                           isDense: true,
//                           contentPadding: EdgeInsets.zero,
//                         ),
//                         onChanged: (v) => setState(() {
//                           _search = v;
//                           _page = 1;
//                         }),
//                       ),
//                     ),
//                     if (_search.isNotEmpty)
//                       GestureDetector(
//                         onTap: () => setState(() {
//                           _search = '';
//                           _searchCtrl.clear();
//                           _page = 1;
//                         }),
//                         child: const Icon(Icons.close,
//                             size: 13, color: kText3),
//                       ),
//                   ],
//                 ),
//               ),
//             ),
//           ),

//           // Right actions
//           GestureDetector(
//             onTap: () =>
//                 Navigator.of(context).pushNamed('/PostProperty'),
//             child: Container(
//               padding: const EdgeInsets.symmetric(
//                   horizontal: 15, vertical: 7),
//               decoration: BoxDecoration(
//                 color: kGreen,
//                 borderRadius: BorderRadius.circular(10),
//               ),
//               child: const Text(
//                 '+ List Property',
//                 style: TextStyle(
//                   color: Colors.white,
//                   fontSize: 13,
//                   fontWeight: FontWeight.w700,
//                 ),
//               ),
//             ),
//           ),
//           const SizedBox(width: 8),
//           GestureDetector(
//             onTap: () =>
//                 Navigator.of(context).pushNamed('/account'),
//             child: Container(
//               width: 34,
//               height: 34,
//               decoration: BoxDecoration(
//                 color: kGreenLight,
//                 border: Border.all(color: kGreenMid, width: 1.5),
//                 borderRadius: BorderRadius.circular(17),
//               ),
//               child: const Icon(Icons.home,
//                   size: 16, color: kGreen),
//             ),
//           ),
//         ],
//       ),
//     );
//   }

//   // ── Main header ───────────────────────────────────────────────────────────
//   Widget _buildMainHeader(int count) {
//     return Padding(
//       padding: const EdgeInsets.only(bottom: 13),
//       child: Row(
//         crossAxisAlignment: CrossAxisAlignment.start,
//         children: [
//           Expanded(
//             child: Column(
//               crossAxisAlignment: CrossAxisAlignment.start,
//               children: [
//                 Text.rich(
//                   TextSpan(
//                     text: '${_lookingFor != "All" ? _lookingFor : "All"} Properties in ',
//                     style: const TextStyle(
//                       fontSize: 21,
//                       fontStyle: FontStyle.italic,
//                       color: kText1,
//                     ),
//                     children: [
//                       TextSpan(
//                         text: _locationLabel,
//                         style: const TextStyle(color: kGreen),
//                       ),
//                     ],
//                   ),
//                 ),
//                 const SizedBox(height: 3),
//                 Text(
//                   _loading
//                       ? 'Loading…'
//                       : '$count propert${count == 1 ? "y" : "ies"} found',
//                   style: const TextStyle(
//                       fontSize: 12.5, color: kText3),
//                 ),
//               ],
//             ),
//           ),
//           const SizedBox(width: 10),
//           Row(
//             children: [
//               // Filters button (visible on mobile via CSS, always show here)
//               if (MediaQuery.of(context).size.width < 900)
//                 GestureDetector(
//                   onTap: () =>
//                       setState(() => _sidebarOpen = !_sidebarOpen),
//                   child: Container(
//                     padding: const EdgeInsets.symmetric(
//                         horizontal: 12, vertical: 7),
//                     decoration: BoxDecoration(
//                       color: kCard,
//                       border: Border.all(color: kBorder, width: 1.5),
//                       borderRadius: BorderRadius.circular(8),
//                     ),
//                     child: Row(
//                       children: [
//                         const Icon(Icons.tune,
//                             size: 14, color: kText2),
//                         const SizedBox(width: 6),
//                         const Text('Filters',
//                             style: TextStyle(
//                                 fontSize: 13,
//                                 fontWeight: FontWeight.w600,
//                                 color: kText2)),
//                         if (_filterCount > 0) ...[
//                           const SizedBox(width: 5),
//                           Container(
//                             padding: const EdgeInsets.symmetric(
//                                 horizontal: 6),
//                             decoration: BoxDecoration(
//                               color: kGreen,
//                               borderRadius:
//                                   BorderRadius.circular(20),
//                             ),
//                             child: Text(
//                               '$_filterCount',
//                               style: const TextStyle(
//                                   color: Colors.white,
//                                   fontSize: 11),
//                             ),
//                           ),
//                         ],
//                       ],
//                     ),
//                   ),
//                 ),
//               const SizedBox(width: 7),
//               // Sort dropdown
//               Container(
//                 padding: const EdgeInsets.symmetric(
//                     horizontal: 10, vertical: 5),
//                 decoration: BoxDecoration(
//                   color: kCard,
//                   border: Border.all(color: kBorder, width: 1.5),
//                   borderRadius: BorderRadius.circular(8),
//                 ),
//                 child: DropdownButtonHideUnderline(
//                   child: DropdownButton<String>(
//                     value: _sortBy,
//                     icon: const Icon(Icons.grid_view,
//                         size: 13, color: kText3),
//                     style: const TextStyle(
//                         fontSize: 13,
//                         fontWeight: FontWeight.w500,
//                         color: kText1),
//                     isDense: true,
//                     onChanged: (v) =>
//                         setState(() => _sortBy = v!),
//                     items: const [
//                       DropdownMenuItem(
//                           value: 'price-low',
//                           child: Text('Price ↑')),
//                       DropdownMenuItem(
//                           value: 'price-high',
//                           child: Text('Price ↓')),
//                       DropdownMenuItem(
//                           value: 'newest',
//                           child: Text('Newest')),
//                       DropdownMenuItem(
//                           value: 'oldest',
//                           child: Text('Oldest')),
//                     ],
//                   ),
//                 ),
//               ),
//             ],
//           ),
//         ],
//       ),
//     );
//   }

//   // ── Active chips bar ──────────────────────────────────────────────────────
//   Widget _buildChipsBar(List<_ActiveChip> chips) {
//     return Container(
//       margin: const EdgeInsets.only(bottom: 13),
//       padding: const EdgeInsets.symmetric(
//           horizontal: 13, vertical: 9),
//       decoration: BoxDecoration(
//         color: kCard,
//         border: Border.all(color: kBorder),
//         borderRadius: BorderRadius.circular(12),
//       ),
//       child: Wrap(
//         spacing: 5,
//         runSpacing: 5,
//         crossAxisAlignment: WrapCrossAlignment.center,
//         children: [
//           ...chips.map((c) => _FilterChip(
//               label: c.label,
//               onRemove: () { c.clear(); setState(() {}); })),
//           GestureDetector(
//             onTap: _resetAll,
//             child: const Text(
//               'Clear all',
//               style: TextStyle(
//                   fontSize: 12,
//                   color: Color(0xFFE74C3C),
//                   fontWeight: FontWeight.w600,
//                   decoration: TextDecoration.underline),
//             ),
//           ),
//         ],
//       ),
//     );
//   }

//   // ── Grid ──────────────────────────────────────────────────────────────────
//   Widget _buildGrid(List<Map<String, dynamic>> paginated) {
//     final width = MediaQuery.of(context).size.width;
//     final cols = width < 560
//         ? 1
//         : width < 900
//             ? 2
//             : 3;
//     return GridView.builder(
//       shrinkWrap: true,
//       physics: const NeverScrollableScrollPhysics(),
//       gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
//         crossAxisCount: cols,
//         crossAxisSpacing: 14,
//         mainAxisSpacing: 14,
//         childAspectRatio: 0.72,
//       ),
//       itemCount: paginated.length,
//       itemBuilder: (ctx, i) =>
//           _PropertyCard(
//             property: paginated[i],
//             isSaved: _saved[paginated[i]['id']?.toString()] ?? false,
//             onTap: () => Navigator.of(context).pushNamed(
//               '/property/${paginated[i]['id']}',
//               arguments: paginated[i]['id'],
//             ),
//             onLike: () =>
//                 _toggleLike(paginated[i]['id']?.toString() ?? ''),
//             onShare: () {
//               Clipboard.setData(ClipboardData(
//                 text:
//                     'https://rentit.app/property/${paginated[i]['id']}',
//               ));
//               ScaffoldMessenger.of(context).showSnackBar(
//                 const SnackBar(
//                     content: Text('Link copied!'),
//                     duration: Duration(seconds: 2)),
//               );
//             },
//           ),
//     );
//   }

//   // ── Skeletons ─────────────────────────────────────────────────────────────
//   Widget _buildSkeletons() {
//     final width = MediaQuery.of(context).size.width;
//     final cols = width < 560 ? 1 : width < 900 ? 2 : 3;
//     return GridView.builder(
//       shrinkWrap: true,
//       physics: const NeverScrollableScrollPhysics(),
//       gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
//         crossAxisCount: cols,
//         crossAxisSpacing: 14,
//         mainAxisSpacing: 14,
//         childAspectRatio: 0.72,
//       ),
//       itemCount: 8,
//       itemBuilder: (_, __) => const _SkeletonCard(),
//     );
//   }

//   // ── Error ─────────────────────────────────────────────────────────────────
//   Widget _buildError() {
//     return Container(
//       margin: const EdgeInsets.only(bottom: 13),
//       padding: const EdgeInsets.all(14),
//       decoration: BoxDecoration(
//         color: const Color(0xFFFFF0F0),
//         border: Border.all(color: const Color(0xFFFFB3B3)),
//         borderRadius: BorderRadius.circular(12),
//       ),
//       child: Row(
//         children: [
//           const Text('⚠️', style: TextStyle(fontSize: 20)),
//           const SizedBox(width: 12),
//           Expanded(
//             child: Column(
//               crossAxisAlignment: CrossAxisAlignment.start,
//               children: [
//                 const Text('Failed to load properties',
//                     style: TextStyle(
//                         fontWeight: FontWeight.w700,
//                         color: Color(0xFFC0392B))),
//                 const SizedBox(height: 3),
//                 Text(_error ?? '',
//                     style: const TextStyle(
//                         fontSize: 13,
//                         color: Color(0xFFC0392B))),
//                 const SizedBox(height: 7),
//                 GestureDetector(
//                   onTap: _fetchProperties,
//                   child: Container(
//                     padding: const EdgeInsets.symmetric(
//                         horizontal: 13, vertical: 5),
//                     decoration: BoxDecoration(
//                       color: const Color(0xFFC0392B),
//                       borderRadius: BorderRadius.circular(6),
//                     ),
//                     child: const Text('Retry',
//                         style: TextStyle(
//                             color: Colors.white,
//                             fontSize: 12,
//                             fontWeight: FontWeight.w600)),
//                   ),
//                 ),
//               ],
//             ),
//           ),
//         ],
//       ),
//     );
//   }

//   // ── Empty state ───────────────────────────────────────────────────────────
//   Widget _buildEmpty() {
//     return Center(
//       child: Padding(
//         padding: const EdgeInsets.symmetric(vertical: 70),
//         child: Column(
//           children: [
//             const Text('🏚', style: TextStyle(fontSize: 50)),
//             const SizedBox(height: 9),
//             const Text('No properties found',
//                 style: TextStyle(
//                     fontSize: 17,
//                     fontWeight: FontWeight.w700,
//                     color: kText2)),
//             const SizedBox(height: 5),
//             const Text(
//                 'Try adjusting your filters or search in a different area.',
//                 style: TextStyle(fontSize: 13, color: kText3)),
//             const SizedBox(height: 16),
//             GestureDetector(
//               onTap: _resetAll,
//               child: Container(
//                 padding: const EdgeInsets.symmetric(
//                     horizontal: 22, vertical: 10),
//                 decoration: BoxDecoration(
//                   color: kGreen,
//                   borderRadius: BorderRadius.circular(10),
//                 ),
//                 child: const Text('Clear Filters',
//                     style: TextStyle(
//                         color: Colors.white,
//                         fontWeight: FontWeight.w700,
//                         fontSize: 13)),
//               ),
//             ),
//           ],
//         ),
//       ),
//     );
//   }

//   // ── Pagination ────────────────────────────────────────────────────────────
//   Widget _buildPagination(int totalPages) {
//     int start = (_page - 2).clamp(1, totalPages);
//     int end = (start + 4).clamp(1, totalPages);
//     if (end - start < 4) start = (end - 4).clamp(1, totalPages);

//     return Padding(
//       padding: const EdgeInsets.only(top: 32),
//       child: Row(
//         mainAxisAlignment: MainAxisAlignment.center,
//         children: [
//           _PgBtn(
//               label: '‹ Prev',
//               disabled: _page == 1,
//               onTap: () => _goPage(_page - 1)),
//           const SizedBox(width: 5),
//           if (start > 1)
//             const Text('…', style: TextStyle(color: kText3)),
//           for (int n = start; n <= end; n++)
//             Padding(
//               padding: const EdgeInsets.symmetric(horizontal: 2),
//               child: _PgNumBtn(
//                   n: n,
//                   active: _page == n,
//                   onTap: () => _goPage(n)),
//             ),
//           if (end < totalPages)
//             const Text('…', style: TextStyle(color: kText3)),
//           const SizedBox(width: 5),
//           _PgBtn(
//               label: 'Next ›',
//               disabled: _page == totalPages,
//               onTap: () => _goPage(_page + 1)),
//         ],
//       ),
//     );
//   }

//   void _goPage(int n) {
//     setState(() => _page = n);
//     _scrollController.animateTo(0,
//         duration: const Duration(milliseconds: 300),
//         curve: Curves.easeOut);
//   }

//   // ── Bottom bar (mobile) ───────────────────────────────────────────────────
//   Widget _buildBottomBar() {
//     return Container(
//       padding:
//           const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
//       decoration: const BoxDecoration(
//         color: kCard,
//         border: Border(top: BorderSide(color: kBorder)),
//         boxShadow: [
//           BoxShadow(
//               color: Color(0x14000000),
//               blurRadius: 12,
//               offset: Offset(0, -2))
//         ],
//       ),
//       child: Row(
//         children: [
//           Expanded(
//             child: SingleChildScrollView(
//               scrollDirection: Axis.horizontal,
//               child: Row(
//                 children: kCategories.map((t) {
//                   final on = _lookingFor == t;
//                   return GestureDetector(
//                     onTap: () =>
//                         setState(() { _lookingFor = t; _page = 1; }),
//                     child: AnimatedContainer(
//                       duration:
//                           const Duration(milliseconds: 150),
//                       margin: const EdgeInsets.only(right: 5),
//                       padding: const EdgeInsets.symmetric(
//                           horizontal: 13, vertical: 6),
//                       decoration: BoxDecoration(
//                         color: on ? kGreen : kBg,
//                         border: Border.all(
//                             color: on ? kGreen : kBorder,
//                             width: 1.5),
//                         borderRadius: BorderRadius.circular(20),
//                       ),
//                       child: Text(
//                         t,
//                         style: TextStyle(
//                           fontSize: 12,
//                           fontWeight: FontWeight.w600,
//                           color: on ? Colors.white : kText2,
//                         ),
//                       ),
//                     ),
//                   );
//                 }).toList(),
//               ),
//             ),
//           ),
//           GestureDetector(
//             onTap: () =>
//                 setState(() => _sidebarOpen = !_sidebarOpen),
//             child: AnimatedContainer(
//               duration: const Duration(milliseconds: 150),
//               padding: const EdgeInsets.symmetric(
//                   horizontal: 13, vertical: 6),
//               decoration: BoxDecoration(
//                 color: _filterCount > 0 ? kGreen : kCard,
//                 border: Border.all(
//                     color: _filterCount > 0 ? kGreen : kBorder,
//                     width: 1.5),
//                 borderRadius: BorderRadius.circular(20),
//               ),
//               child: Row(
//                 children: [
//                   Icon(Icons.tune,
//                       size: 14,
//                       color: _filterCount > 0
//                           ? Colors.white
//                           : kText2),
//                   const SizedBox(width: 5),
//                   Text(
//                     _filterCount > 0
//                         ? 'Filters ($_filterCount)'
//                         : 'Filters',
//                     style: TextStyle(
//                       fontSize: 12,
//                       fontWeight: FontWeight.w600,
//                       color: _filterCount > 0
//                           ? Colors.white
//                           : kText2,
//                     ),
//                   ),
//                 ],
//               ),
//             ),
//           ),
//         ],
//       ),
//     );
//   }
// }

// // ─── PROPERTY CARD ────────────────────────────────────────────────────────────
// class _PropertyCard extends StatelessWidget {
//   final Map<String, dynamic> property;
//   final bool isSaved;
//   final VoidCallback onTap;
//   final VoidCallback onLike;
//   final VoidCallback onShare;

//   const _PropertyCard({
//     required this.property,
//     required this.isSaved,
//     required this.onTap,
//     required this.onLike,
//     required this.onShare,
//   });

//   @override
//   Widget build(BuildContext context) {
//     final p = property;
//     final images = p['images'] is List ? List<String>.from(p['images']) : <String>[];
//     final amenities = _parseJson(p['societyAmenities']).map((e) => e.toString()).toList();
//     final furnLabel = _jsonText(p['furnishing']);
//     final tenantList = _parseJson(p['preferredTenant']);
//     final tenantLbl = tenantList.isNotEmpty ? tenantList.first.toString() : null;
//     final price = _fmtIndian(p['rent']);
//     final locality = _getLocality(p);

//     return GestureDetector(
//       onTap: onTap,
//       child: Container(
//         decoration: BoxDecoration(
//           color: kCard,
//           borderRadius: BorderRadius.circular(12),
//           border: Border.all(color: kBorder),
//           boxShadow: const [
//             BoxShadow(
//                 color: Color(0x0F000000),
//                 blurRadius: 16,
//                 offset: Offset(0, 4)),
//           ],
//         ),
//         clipBehavior: Clip.hardEdge,
//         child: Column(
//           crossAxisAlignment: CrossAxisAlignment.start,
//           children: [
//             // Image
//             SizedBox(
//               height: 185,
//               child: Stack(
//                 fit: StackFit.expand,
//                 children: [
//                   if (images.isNotEmpty)
//                     Image.network(
//                       images.first,
//                       fit: BoxFit.cover,
//                       errorBuilder: (_, __, ___) =>
//                           _noImage(),
//                     )
//                   else
//                     _noImage(),

//                   // Verified badge
//                   if (p['isDraft'] != true)
//                     Positioned(
//                       top: 8, left: 8,
//                       child: _Badge(
//                           label: '✔ Verified', green: true),
//                     ),

//                   // Time ago
//                   Positioned(
//                     bottom: 8, left: 8,
//                     child: _Badge(
//                         label: _timeAgo(p['createdAt']),
//                         dark: true),
//                   ),

//                   // Image count
//                   if (images.length > 1)
//                     Positioned(
//                       bottom: 8, right: 8,
//                       child: _Badge(
//                           label: '🖼 ${images.length}',
//                           dark: true),
//                     ),

//                   // Category
//                   if (p['category'] != null)
//                     Positioned(
//                       top: 8, right: 45,
//                       child: _Badge(
//                           label: p['category'].toString(),
//                           blue: true),
//                     ),

//                   // Like / Share actions
//                   Positioned(
//                     top: 8, right: 8,
//                     child: Column(
//                       children: [
//                         _ActionBtn(
//                           icon: isSaved
//                               ? Icons.favorite
//                               : Icons.favorite_border,
//                           color: isSaved
//                               ? const Color(0xFFE74C3C)
//                               : kText2,
//                           onTap: onLike,
//                         ),
//                         const SizedBox(height: 5),
//                         _ActionBtn(
//                           icon: Icons.share_outlined,
//                           color: kText2,
//                           onTap: onShare,
//                         ),
//                       ],
//                     ),
//                   ),
//                 ],
//               ),
//             ),

//             // Body
//             Expanded(
//               child: Padding(
//                 padding: const EdgeInsets.all(11),
//                 child: Column(
//                   crossAxisAlignment: CrossAxisAlignment.start,
//                   children: [
//                     // Title + price
//                     Row(
//                       crossAxisAlignment:
//                           CrossAxisAlignment.start,
//                       children: [
//                         Expanded(
//                           child: Text(
//                             _getTitle(p),
//                             style: const TextStyle(
//                               fontSize: 14,
//                               fontWeight: FontWeight.w700,
//                               color: kText1,
//                               height: 1.3,
//                             ),
//                             maxLines: 2,
//                             overflow: TextOverflow.ellipsis,
//                           ),
//                         ),
//                         const SizedBox(width: 7),
//                         Column(
//                           crossAxisAlignment:
//                               CrossAxisAlignment.end,
//                           children: [
//                             if (price != null)
//                               Text(price,
//                                   style: const TextStyle(
//                                     fontSize: 14,
//                                     fontWeight: FontWeight.w700,
//                                     color: kText1,
//                                   ))
//                             else
//                               const Text('Price N/A',
//                                   style: TextStyle(
//                                       fontSize: 12,
//                                       color: kText3)),
//                             if (price != null)
//                               const Text('/mo',
//                                   style: TextStyle(
//                                       fontSize: 10,
//                                       color: kText3)),
//                           ],
//                         ),
//                       ],
//                     ),
//                     const SizedBox(height: 4),

//                     // Address
//                     Row(
//                       children: [
//                         const Icon(Icons.location_on_outlined,
//                             size: 11, color: kText3),
//                         const SizedBox(width: 4),
//                         Expanded(
//                           child: Text(
//                             locality.isNotEmpty
//                                 ? locality
//                                 : _getAddress(p),
//                             style: const TextStyle(
//                                 fontSize: 11.5, color: kText3),
//                             maxLines: 1,
//                             overflow: TextOverflow.ellipsis,
//                           ),
//                         ),
//                       ],
//                     ),
//                     const SizedBox(height: 5),

//                     // Meta chips
//                     if (p['bhkType'] != null ||
//                         p['builtUpArea'] != null ||
//                         tenantLbl != null)
//                       Wrap(
//                         spacing: 5,
//                         runSpacing: 4,
//                         children: [
//                           if (p['bhkType'] != null)
//                             _MetaChip(label: p['bhkType'].toString()),
//                           if (p['builtUpArea'] != null)
//                             _MetaChip(
//                                 label:
//                                     '📐 ${p['builtUpArea']} sq.ft'),
//                           if (tenantLbl != null)
//                             _MetaChip(label: '👤 $tenantLbl'),
//                         ],
//                       ),
//                     const SizedBox(height: 7),

//                     // Tags
//                     Wrap(
//                       spacing: 4,
//                       runSpacing: 4,
//                       children: [
//                         if (furnLabel != null)
//                           _Tag(label: furnLabel.split(',').first.trim()),
//                         if (p['parking'] != null &&
//                             _jsonText(p['parking']) != null)
//                           _Tag(
//                               label:
//                                   '🅿 ${_jsonText(p['parking'])}'),
//                         if (p['petAllowed'] == true)
//                           _Tag(label: '🐾 Pet OK', green: true),
//                         ...amenities
//                             .take(2)
//                             .map((a) => _Tag(label: a)),
//                       ],
//                     ),

//                     const Spacer(),
//                     const Divider(color: kBorder, height: 18),

//                     // Footer buttons
//                     Row(
//                       children: [
//                         Expanded(
//                           child: GestureDetector(
//                             onTap: onTap,
//                             child: Container(
//                               padding: const EdgeInsets.symmetric(
//                                   vertical: 8),
//                               decoration: BoxDecoration(
//                                 color: kCard,
//                                 border: Border.all(
//                                     color: kBorder, width: 1.5),
//                                 borderRadius:
//                                     BorderRadius.circular(8),
//                               ),
//                               alignment: Alignment.center,
//                               child: const Text('View details',
//                                   style: TextStyle(
//                                     fontSize: 12,
//                                     fontWeight: FontWeight.w600,
//                                     color: kText1,
//                                   )),
//                             ),
//                           ),
//                         ),
//                         const SizedBox(width: 7),
//                         Expanded(
//                           child: p['mobileNo'] != null
//                               ? GestureDetector(
//                                   onTap: () {
//                                     // Launch phone dialer
//                                     // Use url_launcher: launchUrl(Uri.parse('tel:${p['mobileNo']}'))
//                                   },
//                                   child: Container(
//                                     padding:
//                                         const EdgeInsets.symmetric(
//                                             vertical: 8),
//                                     decoration: BoxDecoration(
//                                       color: kGreen,
//                                       borderRadius:
//                                           BorderRadius.circular(8),
//                                     ),
//                                     alignment: Alignment.center,
//                                     child: const Row(
//                                       mainAxisAlignment:
//                                           MainAxisAlignment.center,
//                                       children: [
//                                         Icon(Icons.phone,
//                                             size: 12,
//                                             color: Colors.white),
//                                         SizedBox(width: 4),
//                                         Text('Contact',
//                                             style: TextStyle(
//                                               fontSize: 12,
//                                               fontWeight:
//                                                   FontWeight.w700,
//                                               color: Colors.white,
//                                             )),
//                                       ],
//                                     ),
//                                   ),
//                                 )
//                               : Container(
//                                   padding:
//                                       const EdgeInsets.symmetric(
//                                           vertical: 8),
//                                   decoration: BoxDecoration(
//                                     color: kGreen.withOpacity(0.45),
//                                     borderRadius:
//                                         BorderRadius.circular(8),
//                                   ),
//                                   alignment: Alignment.center,
//                                   child: const Text('Contact',
//                                       style: TextStyle(
//                                         fontSize: 12,
//                                         fontWeight: FontWeight.w700,
//                                         color: Colors.white,
//                                       )),
//                                 ),
//                         ),
//                       ],
//                     ),
//                   ],
//                 ),
//               ),
//             ),
//           ],
//         ),
//       ),
//     );
//   }

//   Widget _noImage() => Container(
//         color: kBg,
//         child: const Center(
//           child: Text('🏠', style: TextStyle(fontSize: 40)),
//         ),
//       );
// }

// // ─── SKELETON CARD ────────────────────────────────────────────────────────────
// class _SkeletonCard extends StatefulWidget {
//   const _SkeletonCard();

//   @override
//   State<_SkeletonCard> createState() => _SkeletonCardState();
// }

// class _SkeletonCardState extends State<_SkeletonCard>
//     with SingleTickerProviderStateMixin {
//   late AnimationController _ctrl;
//   late Animation<double> _anim;

//   @override
//   void initState() {
//     super.initState();
//     _ctrl = AnimationController(
//       vsync: this,
//       duration: const Duration(milliseconds: 1500),
//     )..repeat();
//     _anim = Tween<double>(begin: -1, end: 2).animate(
//       CurvedAnimation(parent: _ctrl, curve: Curves.linear),
//     );
//   }

//   @override
//   void dispose() {
//     _ctrl.dispose();
//     super.dispose();
//   }

//   @override
//   Widget build(BuildContext context) {
//     return Container(
//       decoration: BoxDecoration(
//         color: kCard,
//         borderRadius: BorderRadius.circular(12),
//         border: Border.all(color: kBorder),
//       ),
//       clipBehavior: Clip.hardEdge,
//       child: Column(
//         children: [
//           AnimatedBuilder(
//             animation: _anim,
//             builder: (_, __) => Container(
//               height: 185,
//               decoration: BoxDecoration(
//                 gradient: LinearGradient(
//                   begin: Alignment(_anim.value - 1, 0),
//                   end: Alignment(_anim.value, 0),
//                   colors: const [
//                     Color(0xFFECEEF0),
//                     Color(0xFFE2E4E6),
//                     Color(0xFFECEEF0),
//                   ],
//                 ),
//               ),
//             ),
//           ),
//           Padding(
//             padding: const EdgeInsets.all(11),
//             child: Column(
//               children: [0.7, 0.5, 0.85].map((w) {
//                 return AnimatedBuilder(
//                   animation: _anim,
//                   builder: (_, __) => Container(
//                     margin: const EdgeInsets.only(bottom: 9),
//                     height: 12,
//                     width: double.infinity,
//                     decoration: BoxDecoration(
//                       gradient: LinearGradient(
//                         begin: Alignment(_anim.value - 1, 0),
//                         end: Alignment(_anim.value, 0),
//                         colors: const [
//                           Color(0xFFECEEF0),
//                           Color(0xFFE2E4E6),
//                           Color(0xFFECEEF0),
//                         ],
//                       ),
//                       borderRadius: BorderRadius.circular(6),
//                     ),
//                   ),
//                 );
//               }).toList(),
//             ),
//           ),
//         ],
//       ),
//     );
//   }
// }

// // ─── SMALL REUSABLE WIDGETS ───────────────────────────────────────────────────
// class _Badge extends StatelessWidget {
//   final String label;
//   final bool green;
//   final bool dark;
//   final bool blue;

//   const _Badge({
//     required this.label,
//     this.green = false,
//     this.dark = false,
//     this.blue = false,
//   });

//   @override
//   Widget build(BuildContext context) {
//     Color bg;
//     Color fg;
//     if (green) { bg = const Color(0xD90A7C66); fg = Colors.white; }
//     else if (dark) { bg = const Color(0x85000000); fg = Colors.white; }
//     else if (blue) { bg = const Color(0xBF0A3264); fg = Colors.white; }
//     else { bg = Colors.grey; fg = Colors.white; }

//     return Container(
//       padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
//       decoration: BoxDecoration(
//         color: bg,
//         borderRadius: BorderRadius.circular(20),
//       ),
//       child: Text(label,
//           style: TextStyle(
//               fontSize: 10, fontWeight: FontWeight.w600, color: fg)),
//     );
//   }
// }

// class _ActionBtn extends StatelessWidget {
//   final IconData icon;
//   final Color color;
//   final VoidCallback onTap;

//   const _ActionBtn(
//       {required this.icon, required this.color, required this.onTap});

//   @override
//   Widget build(BuildContext context) {
//     return GestureDetector(
//       onTap: onTap,
//       child: Container(
//         width: 30,
//         height: 30,
//         decoration: BoxDecoration(
//           color: Colors.white.withOpacity(0.9),
//           shape: BoxShape.circle,
//           boxShadow: const [
//             BoxShadow(
//                 color: Color(0x1A000000),
//                 blurRadius: 4,
//                 offset: Offset(0, 1))
//           ],
//         ),
//         child: Icon(icon, size: 14, color: color),
//       ),
//     );
//   }
// }

// class _MetaChip extends StatelessWidget {
//   final String label;

//   const _MetaChip({required this.label});

//   @override
//   Widget build(BuildContext context) {
//     return Container(
//       padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
//       decoration: BoxDecoration(
//         color: kBg,
//         border: Border.all(color: kBorder),
//         borderRadius: BorderRadius.circular(6),
//       ),
//       child: Text(label,
//           style: const TextStyle(fontSize: 11, color: kText2)),
//     );
//   }
// }

// class _Tag extends StatelessWidget {
//   final String label;
//   final bool green;

//   const _Tag({required this.label, this.green = false});

//   @override
//   Widget build(BuildContext context) {
//     return Container(
//       padding:
//           const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
//       decoration: BoxDecoration(
//         color: green ? kGreenLight : kBg,
//         border: Border.all(color: green ? kGreenMid : kBorder),
//         borderRadius: BorderRadius.circular(20),
//       ),
//       child: Text(label,
//           style: TextStyle(
//               fontSize: 10.5,
//               color: green ? kGreenDark : kText2)),
//     );
//   }
// }

// class _FilterChip extends StatelessWidget {
//   final String label;
//   final VoidCallback onRemove;

//   const _FilterChip({required this.label, required this.onRemove});

//   @override
//   Widget build(BuildContext context) {
//     return Container(
//       padding:
//           const EdgeInsets.only(left: 9, right: 4, top: 3, bottom: 3),
//       decoration: BoxDecoration(
//         color: kGreenLight,
//         border: Border.all(color: kGreenMid),
//         borderRadius: BorderRadius.circular(20),
//       ),
//       child: Row(
//         mainAxisSize: MainAxisSize.min,
//         children: [
//           Text(label,
//               style: const TextStyle(
//                   fontSize: 12,
//                   fontWeight: FontWeight.w600,
//                   color: kGreenDark)),
//           const SizedBox(width: 4),
//           GestureDetector(
//             onTap: onRemove,
//             child: const Icon(Icons.close,
//                 size: 11, color: kGreenDark),
//           ),
//         ],
//       ),
//     );
//   }
// }

// class _PgBtn extends StatelessWidget {
//   final String label;
//   final bool disabled;
//   final VoidCallback onTap;

//   const _PgBtn(
//       {required this.label,
//       required this.disabled,
//       required this.onTap});

//   @override
//   Widget build(BuildContext context) {
//     return GestureDetector(
//       onTap: disabled ? null : onTap,
//       child: Container(
//         padding:
//             const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
//         decoration: BoxDecoration(
//           color: kCard,
//           border: Border.all(color: kBorder, width: 1.5),
//           borderRadius: BorderRadius.circular(8),
//         ),
//         child: Text(
//           label,
//           style: TextStyle(
//             fontSize: 13,
//             fontWeight: FontWeight.w600,
//             color: disabled ? kText3 : kText1,
//           ),
//         ),
//       ),
//     );
//   }
// }

// class _PgNumBtn extends StatelessWidget {
//   final int n;
//   final bool active;
//   final VoidCallback onTap;

//   const _PgNumBtn(
//       {required this.n, required this.active, required this.onTap});

//   @override
//   Widget build(BuildContext context) {
//     return GestureDetector(
//       onTap: onTap,
//       child: AnimatedContainer(
//         duration: const Duration(milliseconds: 150),
//         width: 35,
//         height: 35,
//         decoration: BoxDecoration(
//           color: active ? kGreen : kCard,
//           border: Border.all(
//               color: active ? kGreen : kBorder, width: 1.5),
//           borderRadius: BorderRadius.circular(8),
//         ),
//         alignment: Alignment.center,
//         child: Text(
//           '$n',
//           style: TextStyle(
//             fontSize: 13,
//             fontWeight: FontWeight.w500,
//             color: active ? Colors.white : kText1,
//           ),
//         ),
//       ),
//     );
//   }
// }

// // ─── STRING EXTENSION ─────────────────────────────────────────────────────────
// extension _StrExt on String {
//   String? takeIfNotEmpty() => isEmpty ? null : this;
// }
