// CommercialPropertyDetails.dart
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:rentit/main/PropertyVideoPlayer.dart';
import 'package:rentit/main/chatscreen.dart';
import 'package:rentit/screen/visit_scheduler_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:rentit/feature/like/provider/like_provider.dart';
import 'dart:math' as math;

// ─── Palette ──────────────────────────────────────────────────────────────────

class _C {
  static const primary       = Color(0xFF0D1F2D);
  static const primaryLight  = Color(0xFFEFF6FF);
  static const accent        = Color(0xFF2E4A63);
  static const bg            = Color(0xFFF2F3F5);
  static const card          = Color(0xFFFFFFFF);
  static const text1         = Color(0xFF0D1F2D);
  static const text2         = Color(0xFF4B5563);
  static const text3         = Color(0xFF9CA3AF);
  static const border        = Color(0xFFE5E7EB);
  static const gold          = Color(0xFFF59E0B);
  static const red           = Color(0xFFEF4444);
  static const blue          = Color(0xFF3B82F6);
  static const green         = Color(0xFF10B981);
  static const orange        = Color(0xFFF97316);
  static const ownerGreen    = Color(0xFF2E5D4B);
  static const chipBg        = Color(0xFFF3F4F6);
  static const noticeBadge   = Color(0xFF0D1F2D);
}

// ─── Models ───────────────────────────────────────────────────────────────────

class _NearbyPlace {
  final String  name;
  final String  type;
  final String  distance;
  final String? photoRef;
  const _NearbyPlace({
    required this.name,
    required this.type,
    required this.distance,
    this.photoRef,
  });
}

class _AmenItem {
  final IconData icon;
  final String   label;
  const _AmenItem(this.icon, this.label);
}

class _OvRow {
  final IconData icon;
  final String   label;
  final String   value;
  const _OvRow(this.icon, this.label, this.value);
}

// ═════════════════════════════════════════════════════════════════════════════
//  SCREEN
// ═════════════════════════════════════════════════════════════════════════════

class CommercialPropertyDetailScreen extends ConsumerStatefulWidget {
  final int propertyId;
  const CommercialPropertyDetailScreen({super.key, required this.propertyId});

  @override
  ConsumerState<CommercialPropertyDetailScreen> createState() =>
      _CommercialPropertyDetailScreenState();
}

class _CommercialPropertyDetailScreenState
    extends ConsumerState<CommercialPropertyDetailScreen>
    with TickerProviderStateMixin {

  // ── State ──────────────────────────────────────────────────────────────────
  Map<String, dynamic>? _prop;
  bool    _loading  = true;
  String? _error;

  int  _activeImg    = 0;
  bool _descExpanded = false;
  bool _amenExpanded = false;
  bool _isLiked      = false;
  bool _likeLoading  = false;

  List<_NearbyPlace> _nearby        = [];
  bool               _nearbyLoading = false;

  late PageController      _imgCtrl;
  late AnimationController _fadeCtrl;
  late Animation<double>   _fadeAnim;

  static const _googleApiKey = '';
  static const _base         = 'https://rentit-18-05.onrender.com';

  // ── Lifecycle ──────────────────────────────────────────────────────────────

  @override
  void initState() {
    super.initState();
    _imgCtrl  = PageController();
    _fadeCtrl = AnimationController(
      vsync:    this,
      duration: const Duration(milliseconds: 500),
    );
    _fadeAnim = CurvedAnimation(parent: _fadeCtrl, curve: Curves.easeOut);

    ref.listenManual<AsyncValue<List<dynamic>>>(
      likeProvider,
      (_, next) {
        next.whenData((likes) {
          final liked = likes.any((l) {
            if (l is! Map) return false;
            final property   = l['property'];
            final int? propId = property is Map
                ? int.tryParse(property['id']?.toString() ?? '')
                : int.tryParse(l['propertyId']?.toString() ?? '');
            return propId == widget.propertyId;
          });
          if (mounted && !_likeLoading) setState(() => _isLiked = liked);
        });
      },
    );

    _load();
  }

  @override
  void dispose() {
    _imgCtrl.dispose();
    _fadeCtrl.dispose();
    super.dispose();
  }

  // ── Like ───────────────────────────────────────────────────────────────────

  void _syncLike() {
    if (!mounted) return;
    ref.read(likeProvider).whenData((likes) {
      final liked = likes.any((l) {
        final propId = l['property']?['id'] ?? l['propertyId'];
        return propId == widget.propertyId;
      });
      if (mounted && liked != _isLiked) setState(() => _isLiked = liked);
    });
  }

  Future<void> _toggleLike() async {
    if (_likeLoading) return;
    HapticFeedback.lightImpact();
    setState(() { _likeLoading = true; _isLiked = !_isLiked; });
    try {
      await ref.read(likeProvider.notifier).toggle(widget.propertyId);
      if (!mounted) return;
      ref.read(likeProvider).whenData((likes) {
        final liked = likes.any((l) {
          final propId = l['property']?['id'] ?? l['propertyId'];
          return propId == widget.propertyId;
        });
        if (mounted) setState(() => _isLiked = liked);
      });
    } catch (e) {
      if (mounted) setState(() => _isLiked = !_isLiked);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Like failed: $e')),
      );
    } finally {
      if (mounted) setState(() => _likeLoading = false);
    }
  }

  // ── Data loading ───────────────────────────────────────────────────────────

  Future<void> _load() async {
    if (widget.propertyId <= 0) return;
    setState(() { _loading = true; _error = null; });
    try {
      final prefs   = await SharedPreferences.getInstance();
      final token   = prefs.getString('token');
      final headers = {'Authorization': 'Bearer $token'};

    await http.post(
  Uri.parse('$_base/commercial/${widget.propertyId}/view'),
  headers: headers,
);

final res = await http.get(
  Uri.parse('$_base/commercial/${widget.propertyId}'),
  headers: headers,
);

      if (!mounted) return;
      if (res.statusCode == 200) {
        final prop = jsonDecode(res.body) as Map<String, dynamic>;
        setState(() { _prop = prop; _loading = false; });
        _fadeCtrl.forward();
        _syncLike();
        _loadNearby(prop);
      } else {
        setState(() { _error = 'Server error ${res.statusCode}'; _loading = false; });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() { _error = e.toString(); _loading = false; });
    }
  }

  // ── Nearby ─────────────────────────────────────────────────────────────────

  Future<void> _loadNearby(Map<String, dynamic> prop) async {
    final lat = prop['street'];
    final lng = prop['landmark'];
    if (lat == null || lng == null) return;
    if (!mounted) return;
    setState(() => _nearbyLoading = true);
    try {
      List<_NearbyPlace> places = [];
      if (_googleApiKey.isNotEmpty) {
        places = await _fetchGoogleNearby(
          double.parse(lat.toString()),
          double.parse(lng.toString()),
        );
      } else {
        places = await _fetchNominatimNearby(
          double.parse(lat.toString()),
          double.parse(lng.toString()),
        );
      }
      if (mounted) setState(() => _nearby = places);
    } catch (_) {
      // non-critical
    } finally {
      if (mounted) setState(() => _nearbyLoading = false);
    }
  }

  Future<List<_NearbyPlace>> _fetchGoogleNearby(double lat, double lng) async {
    final types  = ['restaurant', 'bus_stop', 'hospital', 'school', 'supermarket'];
    final places = <_NearbyPlace>[];
    for (final type in types.take(4)) {
      final url = Uri.parse(
        'https://maps.googleapis.com/maps/api/place/nearbysearch/json'
        '?location=$lat,$lng&radius=1500&type=$type&key=$_googleApiKey',
      );
      final res = await http.get(url);
      if (res.statusCode != 200) continue;
      final data    = jsonDecode(res.body);
      final results = (data['results'] as List<dynamic>? ?? []);
      if (results.isEmpty) continue;
      final r        = results.first as Map<String, dynamic>;
      final name     = r['name']?.toString() ?? '';
      final photoRef = (r['photos'] as List<dynamic>?)
              ?.firstOrNull
              ?['photo_reference']
              ?.toString();
      final loc = r['geometry']?['location'];
      String dist = '—';
      if (loc != null) {
        final dlat = (loc['lat'] as num).toDouble() - lat;
        final dlng = (loc['lng'] as num).toDouble() - lng;
        final km   = ((dlat * dlat + dlng * dlng) * 12321).clamp(0, 99999);
        dist = '${(math.sqrt(km) * 111).toStringAsFixed(1)} km away';
      }
      final label = type == 'bus_stop'     ? 'Bus Stop'
                  : type == 'restaurant'   ? 'Restaurant'
                  : type == 'hospital'     ? 'Hospital'
                  : type == 'school'       ? 'School'
                  : 'Supermarket';
      places.add(_NearbyPlace(name: name, type: label, distance: dist, photoRef: photoRef));
    }
    return places;
  }

  Future<List<_NearbyPlace>> _fetchNominatimNearby(double lat, double lng) async {
    final queries = [
      {'amenity': 'restaurant', 'label': 'Restaurant'},
      {'amenity': 'bus_stop',   'label': 'Bus Stop'},
      {'amenity': 'hospital',   'label': 'Hospital'},
      {'amenity': 'school',     'label': 'School'},
    ];
    final places = <_NearbyPlace>[];
    for (final q in queries) {
      try {
        final url = Uri.parse(
          'https://nominatim.openstreetmap.org/search'
          '?format=json&limit=1&amenity=${q['amenity']}'
          '&lat=$lat&lon=$lng&radius=1500',
        );
        final res = await http.get(url, headers: {'User-Agent': 'RentIt/1.0'});
        if (res.statusCode != 200) continue;
        final data = jsonDecode(res.body) as List<dynamic>;
        if (data.isEmpty) continue;
        final r    = data.first as Map<String, dynamic>;
        final name = r['display_name']?.toString().split(',').first ?? '';
        final rlat  = double.tryParse(r['lat']?.toString() ?? '') ?? lat;
        final rlng  = double.tryParse(r['lon']?.toString() ?? '') ?? lng;
        final dlat  = rlat - lat;
        final dlng  = rlng - lng;
        final rawKm = (dlat * dlat + dlng * dlng);
        final km    = (rawKm < 0 ? 0.0 : rawKm) * 12321.0;
        final dist  = '${(km < 0 ? 0.0 : (km * 111.0)).toStringAsFixed(1)} km away';
        places.add(_NearbyPlace(name: name, type: q['label']!, distance: dist));
      } catch (_) { continue; }
    }
    return places;
  }

  // ── Helpers ────────────────────────────────────────────────────────────────

  String _fmt(dynamic n) {
    if (n == null) return '—';
    final num = double.tryParse(n.toString());
    if (num == null) return n.toString();
    final str = num.toStringAsFixed(0);
    if (str.length <= 3) return '₹$str';
    final last3 = str.substring(str.length - 3);
    String rest  = str.substring(0, str.length - 3);
    final buf    = StringBuffer();
    int count    = 0;
    for (int i = rest.length - 1; i >= 0; i--) {
      buf.write(rest[i]);
      count++;
      if (count == 2 && i != 0) { buf.write(','); count = 0; }
    }
    return '₹${buf.toString().split('').reversed.join()},$last3';
  }

  List<dynamic> _list(dynamic v) {
    if (v == null) return [];
    if (v is List) return v;
    if (v is String) {
      try {
        final p = jsonDecode(v);
        return p is List ? p : [];
      } catch (_) { return [v]; }
    }
    if (v is Map) return v.values.toList();
    return [];
  }

  String _text(dynamic v) {
    if (v == null) return '';
    if (v is String) {
      try {
        final p = jsonDecode(v);
        if (p is List) return p.join(', ');
        return p.toString();
      } catch (_) { return v; }
    }
    if (v is List) return v.join(', ');
    return v.toString();
  }

  String _fmtDate(dynamic v) {
    try {
      final d = DateTime.parse(v.toString());
      return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
    } catch (_) { return v?.toString() ?? ''; }
  }

  Future<void> _launch(String url) async {
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) await launchUrl(uri);
  }

  // ── Amenity builder ────────────────────────────────────────────────────────

  List<_AmenItem> _buildAmenities(List<String> raw) {
    final items = <_AmenItem>[];
    final added = <String>{};

    void tryAdd(String kw, IconData icon, String label) {
      if (added.contains(label)) return;
      if (!raw.any((a) => a.toLowerCase().contains(kw.toLowerCase()))) return;
      added.add(label);
      items.add(_AmenItem(icon, label));
    }

    tryAdd('wifi',        Icons.wifi_rounded,                  'WiFi');
    tryAdd('power',       Icons.bolt_rounded,                  'Power Backup');
    tryAdd('lift',        Icons.elevator_rounded,              'Lift');
    tryAdd('elevator',    Icons.elevator_rounded,              'Lift');
    tryAdd('gym',         Icons.fitness_center_rounded,        'Gym');
    tryAdd('pool',        Icons.pool_rounded,                  'Swimming Pool');
    tryAdd('parking',     Icons.local_parking_rounded,         'Parking');
    tryAdd('security',    Icons.security_rounded,              'Security');
    tryAdd('cctv',        Icons.videocam_rounded,              'CCTV');
    tryAdd('ac',          Icons.ac_unit_rounded,               'AC');
    tryAdd('air condi',   Icons.ac_unit_rounded,               'AC');
    tryAdd('garden',      Icons.park_rounded,                  'Garden');
    tryAdd('park',        Icons.park_rounded,                  'Park');
    tryAdd('gas',         Icons.local_fire_department_rounded, 'Gas');
    tryAdd('pet',         Icons.pets_rounded,                  'Pets OK');
    tryAdd('non-veg',     Icons.restaurant_rounded,            'Non-Veg OK');
    tryAdd('nonveg',      Icons.restaurant_rounded,            'Non-Veg OK');
    tryAdd('water',       Icons.water_drop_rounded,            'Water Supply');
    tryAdd('laundry',     Icons.local_laundry_service_rounded, 'Laundry');
    tryAdd('clean',       Icons.cleaning_services_rounded,     'House-Keeper');
    tryAdd('housekeeper', Icons.cleaning_services_rounded,     'House-Keeper');
    tryAdd('tv',          Icons.tv_rounded,                    'TV');
    tryAdd('fridge',      Icons.kitchen_rounded,               'Refrigerator');
    tryAdd('mess',        Icons.restaurant_rounded,            'Mess');
    tryAdd('shop',        Icons.shopping_cart_rounded,         'Shopping Center');

    for (final a in raw) {
      if (!added.contains(a)) {
        items.add(_AmenItem(Icons.check_circle_outline_rounded, a));
      }
    }
    return items;
  }

  // ── Overview rows ──────────────────────────────────────────────────────────

  List<_OvRow> _buildOverviewRows(Map<String, dynamic> p) {
    final rows = <_OvRow>[];

    void tryAdd(IconData icon, String label, dynamic raw, {String suffix = ''}) {
      if (raw == null) return;
      final v = raw.toString().trim();
      if (v.isEmpty || v.toLowerCase() == 'null') return;
      rows.add(_OvRow(icon, label, '$v$suffix'));
    }

    final tenants = _list(p['preferredTenant']).map((e) => e.toString()).join(', ');
    if (tenants.isNotEmpty) rows.add(_OvRow(Icons.people_alt_outlined, 'Preferred Tenant', tenants));

    final floor = p['floor'] != null
        ? '${p['floor']}${p['totalFloor'] != null ? ' / ${p['totalFloor']}' : ''}'
        : null;
    tryAdd(Icons.stairs_outlined, 'No. of Floor', floor);

    if (p['builtUpArea'] != null) rows.add(_OvRow(Icons.square_foot_rounded, 'Built-up Area', '${p['builtUpArea']} sq.ft'));
    tryAdd(Icons.hourglass_empty_rounded, 'Property Age', p['propertyAge']);
    tryAdd(Icons.explore_outlined,        'Facing',       p['facing']);
    tryAdd(Icons.king_bed_outlined,       'BHK Type',     p['bhkType']);
    tryAdd(Icons.chair_rounded,           'Furnishing',   p['furnishing']);
    tryAdd(Icons.local_parking_rounded,   'Parking',      p['parking']);
    if (p['bathroom'] != null)    rows.add(_OvRow(Icons.bathtub_outlined,      'No. of Bathroom', p['bathroom'].toString()));
    if (p['noOfBalcony'] != null) rows.add(_OvRow(Icons.balcony_rounded,       'Balcony',         '${p['noOfBalcony']} balcony'));
    if (p['waterSupply'] != null) rows.add(_OvRow(Icons.water_drop_outlined,   'Water Supply',    _text(p['waterSupply'])));
    if (p['petAllowed'] == true)  rows.add(const _OvRow(Icons.pets_rounded,    'Pet Allowed',     'Yes'));
    if (p['createdAt'] != null)   rows.add(_OvRow(Icons.flag_outlined,         'Posted on',       _fmtDate(p['createdAt'])));
    if (p['availableFrom'] != null) rows.add(_OvRow(Icons.calendar_today_outlined, 'Available From', _fmtDate(p['availableFrom'])));

    return rows;
  }

  // ══════════════════════════════════════════════════════════════════════════
  //  BUILD
  // ══════════════════════════════════════════════════════════════════════════

  @override
  Widget build(BuildContext context) {
    ref.listen(likeProvider, (_, next) {
      next.whenData((likes) {
        final liked = likes.any((l) {
          final propId = l['property']?['id'] ?? l['propertyId'];
          return propId == widget.propertyId;
        });
        if (mounted && liked != _isLiked && !_likeLoading) {
          setState(() => _isLiked = liked);
        }
      });
    });

    if (_loading) return _buildSkeleton();
    if (_error != null) return _buildError();

 final p = _prop!;
final images = _list(p['images']);
final amenList = (p['amenities'] as List<dynamic>? ?? [])
    .map((e) => e.toString())
    .toList();
final amenItems = _buildAmenities(amenList);
final ovRows = _buildOverviewRows(p);

// LOCATION (Privacy Safe)
final street =
    p['street']?.toString().trim() ?? '';

final landmark =
    p['landmark']?.toString().trim() ?? '';

final city =
    p['city']?.toString().trim() ?? '';

final floor =
    p['floor'] != null
        ? '${p['floor']}th Floor'
        : null;

// VIDEO
final video = p['video']?.toString();

final hasVideo =
    video != null &&
    video.isNotEmpty &&
    video.toLowerCase() != 'null';

final totalItems =
    images.length + (hasVideo ? 1 : 0);

// ADDRESS
final addressParts = [
  if (street.isNotEmpty) street,
  if (landmark.isNotEmpty) landmark,
  if (city.isNotEmpty) city,
];

final address = addressParts.join(', ');

final fullAddress = [
  address,
  if (floor != null) floor,
]
    .where((e) => e.isNotEmpty)
    .join(' · ');

// TITLE
final titleParts = <String>[
  if (p['bhkType'] != null)
    p['bhkType'].toString(),
  if (p['apartmentType'] != null)
    p['apartmentType'].toString(),
];

final name = titleParts.isNotEmpty
    ? titleParts.join(' ')
    : (p['buildingType']?.toString() ??
        'Apartment');

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: _C.bg,
        extendBodyBehindAppBar: true,
        body: FadeTransition(
          opacity: _fadeAnim,
          child: CustomScrollView(
            physics: const BouncingScrollPhysics(),
            slivers: [
              // ── App Bar + Image Gallery ────────────────────────────────────
              SliverAppBar(
                expandedHeight: 300,
                pinned: true,
                stretch: true,
                backgroundColor: _C.primary,
                systemOverlayStyle: SystemUiOverlayStyle.light,
                automaticallyImplyLeading: false,
                elevation: 0,
                leading: Padding(
                  padding: const EdgeInsets.all(10),
                  child: _circleBtn(
                    Icons.arrow_back_ios_new_rounded,
                    () => Navigator.pop(context),
                  ),
                ),
                actions: [
                  Padding(
                    padding: const EdgeInsets.all(10),
                    child: _circleBtn(
                      _isLiked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                      _likeLoading ? () {} : _toggleLike,
                      iconColor: _isLiked ? _C.red : Colors.white,
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(right: 14, top: 10, bottom: 10),
                    child: _circleBtn(Icons.swap_horiz_rounded, () {}),
                  ),
                ],
                flexibleSpace: FlexibleSpaceBar(
                  stretchModes: const [StretchMode.zoomBackground],
                  background: _buildImageGallery(images, p),
                ),
              ),

              // ── Body ────────────────────────────────────────────────────────
              SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Title + Price
                    _buildTitleSection(p, name, fullAddress),
                    _gap(),

                    // About Property
                    if (p['description'] != null && p['description'].toString().trim().isNotEmpty) ...[
                      _buildAboutSection(p),
                      _gap(),
                    ],

                    // Overview
                    if (ovRows.isNotEmpty) ...[
                      _buildOverviewSection(p, ovRows),
                      _gap(),
                    ],

                    // Amenities
                    if (amenItems.isNotEmpty) ...[
                      _buildAmenitiesSection(amenItems),
                      _gap(),
                    ],

                    // Owner / Chat
                    _buildOwnerSection(p),
                    _gap(),

                    // Nearby
                    _buildNearbySection(),

                    const SizedBox(height: 110),
                  ],
                ),
              ),
            ],
          ),
        ),
        bottomNavigationBar: _buildBottomBar(p),
      ),
    );
  }

  // ══════════════════════════════ SECTIONS ═══════════════════════════════════

Widget _buildImageGallery(List images, Map<String, dynamic> p) {
  final video = p['video']?.toString();

  final hasVideo =
      video != null &&
      video.isNotEmpty &&
      video.toLowerCase() != 'null';

  final totalItems =
      images.length + (hasVideo ? 1 : 0);

  return Stack(
    fit: StackFit.expand,
    children: [
      PageView.builder(
        controller: _imgCtrl,
        itemCount: totalItems == 0 ? 1 : totalItems,
        onPageChanged: (i) {
          setState(() => _activeImg = i);
        },
        itemBuilder: (_, i) {
          if (totalItems == 0) {
            return _noImgPlaceholder();
          }

          // First item = Video
          if (hasVideo && i == 0) {
            return PropertyVideoPlayer(
              videoUrl: video,
            );
          }

          // Remaining items = Images
          final imageIndex = hasVideo ? i - 1 : i;

          return Image.network(
            images[imageIndex].toString(),
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) =>
                _noImgPlaceholder(),
          );
        },
      ),

      // Bottom gradient
      Positioned(
        bottom: 0,
        left: 0,
        right: 0,
        child: Container(
          height: 100,
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.bottomCenter,
              end: Alignment.topCenter,
              colors: [
                Colors.black54,
                Colors.transparent,
              ],
            ),
          ),
        ),
      ),

      // Dots
      if (totalItems > 1)
        Positioned(
          bottom: 16,
          left: 0,
          right: 0,
          child: Row(
            mainAxisAlignment:
                MainAxisAlignment.center,
            children: List.generate(
              totalItems.clamp(0, 8),
              (i) => AnimatedContainer(
                duration:
                    const Duration(milliseconds: 220),
                width: _activeImg == i ? 22 : 6,
                height: 6,
                margin:
                    const EdgeInsets.only(right: 5),
                decoration: BoxDecoration(
                  color: _activeImg == i
                      ? Colors.white
                      : Colors.white.withOpacity(0.45),
                  borderRadius:
                      BorderRadius.circular(3),
                ),
              ),
            ),
          ),
        ),

      // Counter
      Positioned(
        bottom: 16,
        right: 16,
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: 11,
            vertical: 5,
          ),
          decoration: BoxDecoration(
            color: Colors.black.withOpacity(0.45),
            borderRadius:
                BorderRadius.circular(20),
          ),
          child: Text(
            '${_activeImg + 1} / $totalItems',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    ],
  );
}
  // ── Title + Price ──────────────────────────────────────────────────────────

  Widget _buildTitleSection(
      Map<String, dynamic> p, String name, String address) {
    final chips = <String>[
      if (p['bhkType'] != null)     p['bhkType'].toString(),
      if (p['builtUpArea'] != null) '${p['builtUpArea']} sq.ft',
      if (p['petAllowed'] == true)  'Pet Friendly',
      if (p['furnishing'] != null)  p['furnishing'].toString(),
    ];

    return Container(
      color:   _C.card,
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Property name
          Text(
            name,
            style: const TextStyle(
              fontSize:      22,
              fontWeight:    FontWeight.w800,
              color:         _C.text1,
              letterSpacing: -0.4,
              height:        1.2,
            ),
          ),
          const SizedBox(height: 6),

          // Address row
          Row(
            children: [
              const Icon(Icons.location_on_outlined, size: 14, color: _C.text3),
              const SizedBox(width: 3),
              Expanded(
                child: Text(
                  address,
                  style: const TextStyle(
                    fontSize: 13,
                    color:    _C.text2,
                    height:   1.4,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              if (p['landmark'] != null && p['longitude'] != null)
              const SizedBox(width: 8),

GestureDetector(
  onTap: () {
    final mapLocation = [
      p['street'],
      p['landmark'],
      p['city'],
    ]
        .where(
          (e) =>
              e != null &&
              e.toString().trim().isNotEmpty,
        )
        .join(', ');

    if (mapLocation.isNotEmpty) {
      _launch(
        'https://www.google.com/maps/search/?api=1&query=$mapLocation',
      );
    }
  },
  child: Container(
    padding: const EdgeInsets.symmetric(
      horizontal: 9,
      vertical: 4,
    ),
    decoration: BoxDecoration(
      color: const Color(0xFFEFF6FF),
      borderRadius: BorderRadius.circular(6),
    ),
    child: const Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(
          Icons.map_outlined,
          size: 12,
          color: _C.blue,
        ),
        SizedBox(width: 3),
        Text(
          'Map',
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: _C.blue,
          ),
        ),
      ],
    ),
  ),
),
            ],
          ),

          const SizedBox(height: 16),

          // Price row
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              // Rent
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    RichText(
                      text: TextSpan(
                        children: [
                          TextSpan(
                            text: p['expectedRent'] != null
                                ? _fmt(p['expectedRent'])
                                : 'Price on request',
                            style: TextStyle(
                              fontSize:      p['expectedRent'] != null ? 28 : 18,
                              fontWeight:    FontWeight.w900,
                              color:         _C.text1,
                              letterSpacing: -0.5,
                            ),
                          ),
                          if (p['expectedRent'] != null)
                            const TextSpan(
                              text: '  /month',
                              style: TextStyle(
                                fontSize:   14,
                                fontWeight: FontWeight.w400,
                                color:      _C.text3,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              // Deposit
              if (p['deposit'] != null)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    const Text('Deposit',
                        style: TextStyle(
                          fontSize: 11,
                          color:    _C.text3,
                          height:   1.3,
                        )),
                    const SizedBox(height: 2),
                    Text(
                      _fmt(p['deposit']),
                      style: const TextStyle(
                        fontSize:   15,
                        fontWeight: FontWeight.w700,
                        color:      _C.text2,
                      ),
                    ),
                  ],
                ),
            ],
          ),

          // Chips
          if (chips.isNotEmpty) ...[
            const SizedBox(height: 14),
            Wrap(
              spacing: 8, runSpacing: 8,
              children: chips.map(_featureChip).toList(),
            ),
          ],
        ],
      ),
    );
  }

  // ── About Property ─────────────────────────────────────────────────────────

  Widget _buildAboutSection(Map<String, dynamic> p) {
    final desc = (p['description'] ?? '').toString().trim();
    final long = desc.length > 160;

    return Container(
      color:   _C.card,
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle('About Property'),
          const SizedBox(height: 10),
          Text(
            desc,
            style: const TextStyle(
              fontSize: 14,
              color:    _C.text2,
              height:   1.65,
            ),
            maxLines: _descExpanded ? null : 4,
            overflow: _descExpanded ? TextOverflow.visible : TextOverflow.ellipsis,
          ),
          if (long) ...[
            const SizedBox(height: 8),
            GestureDetector(
              onTap: () => setState(() => _descExpanded = !_descExpanded),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _descExpanded ? 'Read less' : 'Read more',
                    style: const TextStyle(
                      fontSize:   13,
                      fontWeight: FontWeight.w600,
                      color:      _C.primary,
                    ),
                  ),
                  const SizedBox(width: 2),
                  Icon(
                    _descExpanded
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_right_rounded,
                    size:  16,
                    color: _C.primary,
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ── Overview ───────────────────────────────────────────────────────────────
Widget _buildOverviewSection(
    Map<String, dynamic> p,
    List<_OvRow> rows,
) {
  final notice = p['noticePeriod']?.toString().trim();

  return Container(
    color: _C.card,
    padding: const EdgeInsets.all(16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            _sectionTitle('Overview'),
            const Spacer(),
            if (notice != null && notice.isNotEmpty)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: _C.primary,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  'Notice : $notice',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
          ],
        ),

        const SizedBox(height: 14),

        Container(
          decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(color: _C.border),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            children: List.generate(
              (rows.length / 2).ceil(),
              (rowIndex) {
                final left = rows[rowIndex * 2];

                final right =
                    rowIndex * 2 + 1 < rows.length
                        ? rows[rowIndex * 2 + 1]
                        : null;

                final isLast =
                    rowIndex ==
                    ((rows.length / 2).ceil() - 1);

                return IntrinsicHeight(
                  child: Row(
                    children: [
                      Expanded(
                        child: _ovCell(
                          left,
                          showBottom: !isLast,
                        ),
                      ),

                      Container(
                        width: 1,
                        color: _C.border,
                      ),

                      Expanded(
                        child: right != null
                            ? _ovCell(
                                right,
                                showBottom: !isLast,
                              )
                            : Container(),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ],
    ),
  );
}
Widget _ovCell(
  _OvRow row, {
  bool showBottom = true,
}) {
  return Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      border: showBottom
          ? const Border(
              bottom: BorderSide(
                color: _C.border,
              ),
            )
          : null,
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          row.icon,
          size: 18,
          color: _C.text2,
        ),

        const SizedBox(width: 10),

        Expanded(
          child: Column(
            crossAxisAlignment:
                CrossAxisAlignment.start,
            children: [
              Text(
                row.value,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: _C.text1,
                ),
              ),

              const SizedBox(height: 4),

              Text(
                row.label,
                style: const TextStyle(
                  fontSize: 12,
                  color: _C.text3,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
  // ── Amenities ──────────────────────────────────────────────────────────────

  Widget _buildAmenitiesSection(List<_AmenItem> items) {
    final show = _amenExpanded ? items : items.take(6).toList();

    return Container(
      color:   _C.card,
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle('Amenities'),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8, runSpacing: 10,
            children: [
              ...show.map(_amenityChip),
              if (!_amenExpanded && items.length > 6)
                GestureDetector(
                  onTap: () => setState(() => _amenExpanded = true),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 7),
                    decoration: BoxDecoration(
                      color:        _C.chipBg,
                      borderRadius: BorderRadius.circular(20),
                      border:       Border.all(color: _C.border),
                    ),
                    child: Text(
                      '+${items.length - 6}',
                      style: const TextStyle(
                        fontSize:   12,
                        fontWeight: FontWeight.w700,
                        color:      _C.text2,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _amenityChip(_AmenItem a) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
        decoration: BoxDecoration(
          color:        _C.chipBg,
          borderRadius: BorderRadius.circular(20),
          border:       Border.all(color: _C.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(a.icon, size: 14, color: _C.text2),
            const SizedBox(width: 6),
            Text(
              a.label,
              style: const TextStyle(
                fontSize:   12,
                fontWeight: FontWeight.w500,
                color:      _C.text1,
              ),
            ),
          ],
        ),
      );

  // ── Owner / Chat ───────────────────────────────────────────────────────────

  Widget _buildOwnerSection(Map<String, dynamic> p) {
    final userObj    = p['user'] as Map<String, dynamic>?;
    final name       = (userObj?['name'] ?? userObj?['username'] ?? 'Owner').toString();
    final initial    = name.trim().isNotEmpty ? name.trim()[0].toUpperCase() : 'O';
    final ownerId    = p['userId'] is int
        ? p['userId'] as int
        : int.tryParse(p['userId']?.toString() ?? '');
    final propertyId = p['id'] is int
        ? p['id'] as int
        : int.tryParse(p['id']?.toString() ?? '');

    return Container(
      color:   _C.card,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      child: Row(
        children: [
          // Avatar
          Container(
            width:  48,
            height: 48,
            decoration: const BoxDecoration(
              color: _C.ownerGreen,
              shape: BoxShape.circle,
            ),
            child: Center(
              child: Text(
                initial,
                style: const TextStyle(
                  color:      Colors.white,
                  fontSize:   19,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
          const SizedBox(width: 13),

          // Name
          Expanded(
            child: Text(
              name,
              style: const TextStyle(
                fontSize:   15,
                fontWeight: FontWeight.w700,
                color:      _C.text1,
              ),
            ),
          ),

          // Chat now button
          GestureDetector(
            onTap: () {
              if (propertyId == null || ownerId == null) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                      content: Text('Chat unavailable for this property')),
                );
                return;
              }
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => ChatScreen(
                    propertyId: propertyId,
                    ownerName:  name,
                    ownerId:    ownerId,
                  ),
                ),
              );
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 13),
              decoration: BoxDecoration(
                color:        _C.primary,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Text(
                'Chat now',
                style: TextStyle(
                  color:      Colors.white,
                  fontSize:   13,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.1,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Nearby ─────────────────────────────────────────────────────────────────

  Widget _buildNearbySection() {
    return Container(
      color:   _C.card,
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle('Nearby'),
          const SizedBox(height: 14),
          if (_nearbyLoading)
            const Center(
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: 28),
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  color:       _C.primary,
                ),
              ),
            )
          else if (_nearby.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Text(
                'No nearby places found.',
                style: TextStyle(color: _C.text3, fontSize: 13),
              ),
            )
          else
            GridView.builder(
              shrinkWrap:    true,
              physics:       const NeverScrollableScrollPhysics(),
              gridDelegate:  const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount:   2,
                crossAxisSpacing: 12,
                mainAxisSpacing:  12,
                childAspectRatio: 2.2,
              ),
              itemCount:   _nearby.length,
              itemBuilder: (_, i) => _nearbyCard(_nearby[i]),
            ),
        ],
      ),
    );
  }

  Widget _nearbyCard(_NearbyPlace place) {
    final IconData icon;
    switch (place.type) {
      case 'Restaurant':  icon = Icons.restaurant_rounded;      break;
      case 'Bus Stop':    icon = Icons.directions_bus_rounded;  break;
      case 'Hospital':    icon = Icons.local_hospital_rounded;  break;
      case 'School':      icon = Icons.school_rounded;          break;
      case 'Supermarket': icon = Icons.shopping_cart_rounded;   break;
      default:            icon = Icons.place_rounded;
    }

    final bool hasPhoto = place.photoRef != null;

    return Container(
      decoration: BoxDecoration(
        color:        Colors.white,
        borderRadius: BorderRadius.circular(14),
        border:       Border.all(color: _C.border),
        boxShadow: [
          BoxShadow(
            color:      Colors.black.withOpacity(0.04),
            blurRadius: 6,
            offset:     const Offset(0, 2),
          ),
        ],
      ),
      clipBehavior: Clip.hardEdge,
      child: Row(
        children: [
          // Thumbnail / icon area
          SizedBox(
            width: 70,
            child: hasPhoto
                ? Image.network(
                    'https://maps.googleapis.com/maps/api/place/photo'
                    '?maxwidth=140&photo_reference=${place.photoRef}&key=$_googleApiKey',
                    fit: BoxFit.cover,
                    height: double.infinity,
                    errorBuilder: (_, __, ___) => _nearbyIconBox(icon),
                  )
                : _nearbyIconBox(icon),
          ),

          // Info
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment:  MainAxisAlignment.center,
                children: [
                  Text(
                    place.name,
                    style: const TextStyle(
                      fontSize:   12,
                      fontWeight: FontWeight.w700,
                      color:      _C.text1,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    place.type,
                    style: const TextStyle(fontSize: 10, color: _C.text3),
                  ),
                  const SizedBox(height: 5),
                  Row(
                    children: [
                      const Icon(Icons.location_on_outlined,
                          size: 11, color: _C.green),
                      const SizedBox(width: 2),
                      Expanded(
                        child: Text(
                          place.distance,
                          style: const TextStyle(
                            fontSize:   10,
                            fontWeight: FontWeight.w600,
                            color:      _C.green,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _nearbyIconBox(IconData icon) => Container(
        height: double.infinity,
        color:  const Color(0xFFF3F4F6),
        child: Center(child: Icon(icon, size: 28, color: _C.text3)),
      );

  // ── Bottom bar ─────────────────────────────────────────────────────────────

  Widget _buildBottomBar(Map<String, dynamic> p) {
    final phone = p['secondaryNumber']?.toString() ??
        (p['user'] as Map<String, dynamic>?)?['phone']?.toString();

    return Container(
      decoration: BoxDecoration(
        color: _C.card,
        boxShadow: [
          BoxShadow(
            color:      Colors.black.withOpacity(0.09),
            blurRadius: 16,
            offset:     const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              // Chat icon button
              GestureDetector(
                onTap: () {
                  final userObj    = p['user'] as Map<String, dynamic>?;
                  final name       = (userObj?['name'] ?? 'Owner').toString();
                  final ownerId    = p['userId'] is int
                      ? p['userId'] as int
                      : int.tryParse(p['userId']?.toString() ?? '');
                  final propertyId = p['id'] is int
                      ? p['id'] as int
                      : int.tryParse(p['id']?.toString() ?? '');
                  if (ownerId == null || propertyId == null) return;
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => ChatScreen(
                        propertyId: propertyId,
                        ownerName:  name,
                        ownerId:    ownerId,
                      ),
                    ),
                  );
                },
                child: Container(
                  width:  50,
                  height: 50,
                  margin: const EdgeInsets.only(right: 10),
                  decoration: BoxDecoration(
                    color:        Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border:       Border.all(color: _C.border, width: 1.5),
                  ),
                  child: const Icon(
                    Icons.chat_bubble_outline_rounded,
                    size:  20,
                    color: _C.primary,
                  ),
                ),
              ),

              // Contact button
              Expanded(
                child: SizedBox(
                  height: 50,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      padding: EdgeInsets.zero,
                      side:    const BorderSide(color: _C.primary, width: 1.5),
                      shape:   RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: phone != null
                        ? () => _launch('tel:$phone')
                        : null,
                    icon: const Icon(
                        Icons.phone_outlined, size: 17, color: _C.primary),
                    label: const Text(
                      'Contact',
                      style: TextStyle(
                        color:      _C.primary,
                        fontSize:   14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),

              // Schedule Visit button
              Expanded(
                flex: 2,
                child: SizedBox(
                  height: 50,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _C.primary,
                      padding:         EdgeInsets.zero,
                      elevation:       0,
                      shape:           RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: () {
                      final aptId = int.tryParse(p['id']?.toString() ?? '');
                      if (aptId == null) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                              content: Text('Invalid property ID')),
                        );
                        return;
                      }
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => VisitSchedulerScreen(
                            propertyId:   aptId,
                            propertyType: 'Apartment',
                          ),
                        ),
                      );
                    },
                    icon: const Icon(
                        Icons.calendar_month_rounded,
                        size:  18,
                        color: Colors.white),
                    label: const Text(
                      'Schedule Visit',
                      style: TextStyle(
                        color:      Colors.white,
                        fontSize:   13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ══════════════════════════════ SHARED WIDGETS ════════════════════════════

  Widget _gap() => Container(height: 8, color: _C.bg);

  Widget _sectionTitle(String title) => Text(
        title,
        style: const TextStyle(
          fontSize:      17,
          fontWeight:    FontWeight.w800,
          color:         _C.text1,
          letterSpacing: -0.2,
        ),
      );

  Widget _featureChip(String label) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
        decoration: BoxDecoration(
          color:        _C.chipBg,
          borderRadius: BorderRadius.circular(8),
          border:       Border.all(color: _C.border),
        ),
        child: Text(
          label,
          style: const TextStyle(
            fontSize:   12,
            fontWeight: FontWeight.w600,
            color:      _C.text2,
          ),
        ),
      );

  Widget _circleBtn(
    IconData icon,
    VoidCallback onTap, {
    Color iconColor = Colors.white,
  }) =>
      GestureDetector(
        onTap: onTap,
        child: Container(
          width:  38,
          height: 38,
          decoration: BoxDecoration(
            color: Colors.black.withOpacity(0.30),
            shape: BoxShape.circle,
          ),
          child: Center(
            child: Icon(icon, color: iconColor, size: 17),
          ),
        ),
      );

  Widget _noImgPlaceholder() => Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF0D1F2D), Color(0xFF2E4A63)],
            begin:  Alignment.topLeft,
            end:    Alignment.bottomRight,
          ),
        ),
        child: const Center(
          child: Icon(Icons.apartment_rounded, size: 68, color: Colors.white24),
        ),
      );

  // ── Skeleton loading ───────────────────────────────────────────────────────

  Widget _buildSkeleton() => Scaffold(
        backgroundColor: _C.bg,
        body: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _shimmer(double.infinity, 300, radius: BorderRadius.zero),
              const SizedBox(height: 8),
              Container(
                color:   _C.card,
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _shimmer(200, 24),
                    const SizedBox(height: 8),
                    _shimmer(150, 14),
                    const SizedBox(height: 18),
                    _shimmer(170, 34),
                    const SizedBox(height: 14),
                    Row(children: [
                      _shimmer(72, 30),
                      const SizedBox(width: 8),
                      _shimmer(82, 30),
                      const SizedBox(width: 8),
                      _shimmer(96, 30),
                      const SizedBox(width: 8),
                      _shimmer(82, 30),
                    ]),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Container(
                color:   _C.card,
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _shimmer(120, 18),
                    const SizedBox(height: 12),
                    _shimmer(double.infinity, 14),
                    const SizedBox(height: 6),
                    _shimmer(double.infinity, 14),
                    const SizedBox(height: 6),
                    _shimmer(240, 14),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Container(
                color:   _C.card,
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    _shimmer(120, 18),
                    const SizedBox(height: 14),
                    Row(children: [
                      Expanded(child: _shimmer(double.infinity, 56)),
                      const SizedBox(width: 1),
                      Expanded(child: _shimmer(double.infinity, 56)),
                    ]),
                    const SizedBox(height: 1),
                    Row(children: [
                      Expanded(child: _shimmer(double.infinity, 56)),
                      const SizedBox(width: 1),
                      Expanded(child: _shimmer(double.infinity, 56)),
                    ]),
                  ],
                ),
              ),
            ],
          ),
        ),
      );

  Widget _shimmer(double w, double h, {BorderRadius? radius}) => Container(
        width:  w,
        height: h,
        decoration: BoxDecoration(
          color:        const Color(0xFFE9EAEC),
          borderRadius: radius ?? BorderRadius.circular(7),
        ),
      );

  // ── Error ──────────────────────────────────────────────────────────────────

  Widget _buildError() => Scaffold(
        backgroundColor: _C.bg,
        appBar: AppBar(
          backgroundColor:           _C.primary,
          automaticallyImplyLeading: false,
          elevation: 0,
          leading: IconButton(
            icon:      const Icon(Icons.arrow_back, color: Colors.white),
            onPressed: () => Navigator.pop(context),
          ),
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width:  80, height: 80,
                  decoration: const BoxDecoration(
                    color: Color(0xFFEFF6FF),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.error_outline_rounded,
                      color: _C.primary, size: 40),
                ),
                const SizedBox(height: 18),
                const Text(
                  'Something went wrong',
                  style: TextStyle(
                    fontSize:   18,
                    fontWeight: FontWeight.w700,
                    color:      _C.text1,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  _error!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 13, color: _C.text2),
                ),
                const SizedBox(height: 26),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    OutlinedButton(
                      onPressed: () => Navigator.pop(context),
                      style: OutlinedButton.styleFrom(
                        side:    const BorderSide(color: _C.primary),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 22, vertical: 12),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10)),
                      ),
                      child: const Text('Go Back',
                          style: TextStyle(color: _C.primary)),
                    ),
                    const SizedBox(width: 14),
                    ElevatedButton(
                      onPressed: _load,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _C.primary,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 28, vertical: 12),
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10)),
                      ),
                      child: const Text('Retry',
                          style: TextStyle(color: Colors.white)),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
}