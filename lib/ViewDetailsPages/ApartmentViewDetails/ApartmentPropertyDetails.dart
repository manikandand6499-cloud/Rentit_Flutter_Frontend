// ApartmentPropertyDetails.dart
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:rentit/main/chatscreen.dart';
import 'package:rentit/screen/visit_scheduler_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:rentit/feature/like/provider/like_provider.dart';

// ─── Theme ────────────────────────────────────────────────────────────────────

class _C {
  static const primary      = Color(0xFF2f4253);
  static const primaryDark  = Color(0xFF2f4253);
  static const primaryLight = Color.fromARGB(255, 217, 234, 250);
  static const accent       = Color.fromARGB(255, 82, 105, 125);
  static const bg           = Color(0xFFffffff);
  static const card         = Color(0xFFFFFFFF);
  static const text1        = Color(0xFF0D1B2A);
  static const text2        = Color(0xFF4A5568);
  static const text3        = Color(0xFF9AA5B4);
  static const border       = Color(0xFFEDF0F4);
  static const gold         = Color(0xFFF59E0B);
  static const red          = Color(0xFFEF4444);
  static const blue         = Color(0xFF3B82F6);
  static const orange       = Color(0xFFF97316);
}

// ─── Main Screen ──────────────────────────────────────────────────────────────

class ApartmentPropertyDetailScreen extends ConsumerStatefulWidget {
  final int propertyId;
  const ApartmentPropertyDetailScreen({super.key, required this.propertyId});

  @override
  ConsumerState<ApartmentPropertyDetailScreen> createState() =>
      _ApartmentPropertyDetailScreenState();
}

class _ApartmentPropertyDetailScreenState
    extends ConsumerState<ApartmentPropertyDetailScreen>
    with TickerProviderStateMixin {

  Map<String, dynamic>? _prop;
  bool   _loading  = true;
  String? _error;

  int  _activeImg      = 0;
  bool _descExpanded   = false;
  bool _amenExpanded   = false;
  bool _isLiked        = false;
  bool _likeLoading    = false;

  List<Map<String, dynamic>> _similarProps = [];
  bool _similarLoading = false;

  late PageController      _imgCtrl;
  late AnimationController _fadeCtrl;
  late Animation<double>   _fadeAnim;

  static const _base = 'http://10.128.3.103:5000';

  // ── Lifecycle ──────────────────────────────────────────────────────────────

  @override
  void initState() {
    super.initState();
    _imgCtrl  = PageController();
    _fadeCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _fadeAnim = CurvedAnimation(parent: _fadeCtrl, curve: Curves.easeOut);
    _load();
  }

  @override
  void dispose() {
    _imgCtrl.dispose();
    _fadeCtrl.dispose();
    super.dispose();
  }

  // ── Like helpers ───────────────────────────────────────────────────────────

void _syncLike() {
  if (!mounted) return;

  ref.read(likeProvider).whenData((likes) {
    final liked = likes.any((l) {
      final propertyId = l['property']?['id'] ?? l['propertyId'];
      return propertyId == widget.propertyId;
    });

    if (mounted && liked != _isLiked) {
      setState(() => _isLiked = liked);
    }
  });
}

Future<void> _toggleLike() async {
  if (_likeLoading) return;

  HapticFeedback.lightImpact();

  setState(() {
    _likeLoading = true;
    _isLiked = !_isLiked; // optimistic update
  });

  try {
    await ref.read(likeProvider.notifier).toggle(widget.propertyId);

    if (!mounted) return;

    ref.read(likeProvider).whenData((likes) {
      final liked = likes.any((l) {
        final propertyId = l['property']?['id'] ?? l['propertyId'];
        return propertyId == widget.propertyId;
      });

      if (mounted) {
        setState(() => _isLiked = liked);
      }
    });
  } catch (e) {
    if (mounted) {
      setState(() => _isLiked = !_isLiked); // revert
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Like failed: $e')),
    );
  } finally {
    if (mounted) {
      setState(() => _likeLoading = false);
    }
  }
}

  // ── Data loading ───────────────────────────────────────────────────────────

  Future<void> _load() async {
    // propertyId is non-nullable int — just guard against 0
    if (widget.propertyId <= 0) return;

    setState(() { _loading = true; _error = null; });

    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('token');
      final headers = {'Authorization': 'Bearer $token'};

      // Record view
      await http.post(
  Uri.parse('$_base/apartment/${widget.propertyId}/view'),
  headers: headers,
);

      final res = await http.get(
        Uri.parse('$_base/apartment/${widget.propertyId}'),
        headers: headers,
      );

      if (!mounted) return;

      if (res.statusCode == 200) {
        final prop = jsonDecode(res.body) as Map<String, dynamic>;
        setState(() { _prop = prop; _loading = false; });
        _fadeCtrl.forward();
        _syncLike();
        _loadSimilar(prop, headers);
      } else {
        setState(() { _error = 'Server error ${res.statusCode}'; _loading = false; });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() { _error = e.toString(); _loading = false; });
    }
  }

  Future<void> _loadSimilar(
    Map<String, dynamic> prop,
    Map<String, String> headers,
  ) async {
    if (!mounted) return;
    setState(() => _similarLoading = true);
    try {
      final city = prop['city'] ?? '';
      final res = await http.get(
        Uri.parse('$_base/apartment?city=${Uri.encodeComponent(city)}&limit=6'),
        headers: headers,
      );
      if (!mounted) return;
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        final List<dynamic> list =
            data is List ? data : (data['data'] ?? []);
        final filtered = list
            .whereType<Map<String, dynamic>>()
            .where((p) => p['id']?.toString() != widget.propertyId.toString())
            .take(6)
            .toList();
        if (mounted) setState(() => _similarProps = filtered);
      }
    } catch (_) {
      // non-critical
    } finally {
      if (mounted) setState(() => _similarLoading = false);
    }
  }

  // ── Format helpers ─────────────────────────────────────────────────────────

  /// Formats a number as Indian-style currency string e.g. ₹12,34,567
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

  /// Parses a JSON value (list, JSON string, or map) into a flat List.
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

  /// Converts a JSON value to a human-readable string.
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

  String _ago(dynamic v) {
    try {
      final d    = DateTime.parse(v.toString());
      final diff = DateTime.now().difference(d);
      if (diff.inDays > 30) return '${(diff.inDays / 30).floor()}mo ago';
      if (diff.inDays > 0)  return '${diff.inDays}d ago';
      if (diff.inHours > 0) return '${diff.inHours}h ago';
      return 'Just now';
    } catch (_) { return 'Recently'; }
  }

  String _fmtDate(dynamic v) {
    try {
      final d = DateTime.parse(v.toString());
      const m = ['Jan','Feb','Mar','Apr','May','Jun',
                  'Jul','Aug','Sep','Oct','Nov','Dec'];
      return '${d.day} ${m[d.month - 1]} ${d.year}';
    } catch (_) { return v.toString(); }
  }

  Future<void> _launch(String url) async {
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) await launchUrl(uri);
  }

  // ── Amenities from String[] ────────────────────────────────────────────────
  //
  // Apartment model stores amenities as String[] (e.g. ["WiFi","Lift","AC"]).
  // We match lowercase keywords to assign icons.

  bool _hasAmenity(List<String> amenities, String keyword) {
    final kw = keyword.toLowerCase();
    return amenities.any((a) => a.toLowerCase().contains(kw));
  }

  List<_AmenItem> _buildAmenItems(List<String> amenities) {
    final items    = <_AmenItem>[];
    final added    = <String>{};

    void tryAdd(String kw, IconData icon, String label, {Color? color}) {
      if (!_hasAmenity(amenities, kw)) return;
      if (added.contains(label)) return;
      added.add(label);
      items.add(_AmenItem(icon, label, color ?? _C.primary));
    }

    tryAdd('wifi',         Icons.wifi_rounded,                   'WiFi');
    tryAdd('power',        Icons.bolt_rounded,                   'Power Backup',  color: _C.gold);
    tryAdd('lift',         Icons.elevator_rounded,               'Lift');
    tryAdd('elevator',     Icons.elevator_rounded,               'Lift');
    tryAdd('gym',          Icons.fitness_center_rounded,         'Gym');
    tryAdd('pool',         Icons.pool_rounded,                   'Pool',          color: _C.blue);
    tryAdd('parking',      Icons.local_parking_rounded,          'Parking');
    tryAdd('security',     Icons.security_rounded,               'Security',      color: _C.blue);
    tryAdd('cctv',         Icons.videocam_rounded,               'CCTV');
    tryAdd('ac',           Icons.ac_unit_rounded,                'AC',            color: _C.blue);
    tryAdd('air condi',    Icons.ac_unit_rounded,                'AC',            color: _C.blue);
    tryAdd('garden',       Icons.park_rounded,                   'Garden',        color: Colors.green);
    tryAdd('park',         Icons.park_rounded,                   'Park',          color: Colors.green);
    tryAdd('pet',          Icons.pets_rounded,                   'Pets OK',       color: _C.orange);
    tryAdd('non-veg',      Icons.restaurant_menu_rounded,        'Non-Veg OK');
    tryAdd('nonveg',       Icons.restaurant_menu_rounded,        'Non-Veg OK');
    tryAdd('water',        Icons.water_drop_rounded,             'Water Supply',  color: _C.blue);
    tryAdd('laundry',      Icons.local_laundry_service_rounded,  'Laundry');
    tryAdd('cleaning',     Icons.cleaning_services_rounded,      'Housekeeping');
    tryAdd('tv',           Icons.tv_rounded,                     'TV');
    tryAdd('fridge',       Icons.kitchen_rounded,                'Refrigerator');
    tryAdd('refrigerator', Icons.kitchen_rounded,                'Refrigerator');
    tryAdd('mess',         Icons.restaurant_rounded,             'Mess',          color: _C.orange);
    tryAdd('gate',         Icons.home_work_rounded,              'Gated',         color: _C.blue);

    // Anything left that wasn't matched
    for (final a in amenities) {
      if (added.contains(a)) continue;
      items.add(_AmenItem(Icons.check_circle_outline_rounded, a, _C.primary));
    }

    return items;
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
 ref.listen(likeProvider, (_, next) {
  next.whenData((likes) {
    final liked = likes.any((l) {
      final propertyId = l['property']?['id'] ?? l['propertyId'];
      return propertyId == widget.propertyId;
    });

    if (mounted && liked != _isLiked && !_likeLoading) {
      setState(() => _isLiked = liked);
    }
  });
});

    if (_loading) return _buildSkeleton();
    if (_error != null) return _buildError();

    final p        = _prop!;
    final images   = _list(p['images']);
    // Apartment model: amenities is String[]
    final amenList = (p['amenities'] as List<dynamic>? ?? [])
        .map((e) => e.toString())
        .toList();
    final amenItems = _buildAmenItems(amenList);
    final address   = [
      p['street'], p['locality'], p['landmark'], p['city'],
    ].where((e) => e != null && e.toString().trim().isNotEmpty).join(', ');

    return Scaffold(
      backgroundColor: _C.bg,
      extendBodyBehindAppBar: true,
      body: FadeTransition(
        opacity: _fadeAnim,
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            // ── Sliver AppBar ───────────────────────────────────────────────
            SliverAppBar(
              expandedHeight: 300,
              pinned: true,
              stretch: true,
              backgroundColor: _C.primaryDark,
              systemOverlayStyle: SystemUiOverlayStyle.light,
              automaticallyImplyLeading: false,
              leading: Padding(
                padding: const EdgeInsets.all(8),
                child: _circleBtn(Icons.arrow_back, () => Navigator.pop(context)),
              ),
              actions: [
                Padding(
                  padding: const EdgeInsets.all(8),
                  child: _circleBtn(
                    _isLiked ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                    _likeLoading ? () {} : _toggleLike,
                    color: _isLiked ? _C.red : Colors.white,
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(right: 8, top: 8, bottom: 8),
                  child: _circleBtn(Icons.share_rounded, () {
                    // TODO: implement share
                  }),
                ),
              ],
              flexibleSpace: FlexibleSpaceBar(
                stretchModes: const [StretchMode.zoomBackground],
                background: _buildImageGallery(images, p),
              ),
            ),

            SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildTitleCard(p, address),
                  _gap(),
                  if ((p['description']) != null) _buildDescCard(p),
                  if ((p['description']) != null) _gap(),
                  _buildOverviewCard(p),
                  _gap(),
                  if (amenItems.isNotEmpty) _buildAmenitiesCard(amenItems),
                  if (amenItems.isNotEmpty) _gap(),
                  if (_list(p['preferredTenant']).isNotEmpty) _buildPreferredCard(p),
                  if (_list(p['preferredTenant']).isNotEmpty) _gap(),
                  _buildContactCard(p),
                  _gap(),
                  const SizedBox(height: 110),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: _buildBottomBar(p),
    );
  }

  // ══════════════════════════════ SECTIONS ═════════════════════════════════

  // ── Image gallery ──────────────────────────────────────────────────────────

  Widget _buildImageGallery(List images, Map<String, dynamic> p) {
    return Stack(
      fit: StackFit.expand,
      children: [
        PageView.builder(
          controller: _imgCtrl,
          itemCount: images.isEmpty ? 1 : images.length,
          onPageChanged: (i) => setState(() => _activeImg = i),
          itemBuilder: (_, i) {
            if (images.isEmpty) return _noImg(double.infinity);
            return Image.network(
              images[i].toString(),
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => _noImg(double.infinity),
            );
          },
        ),
        // Top gradient
        Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.center,
              colors: [Colors.black54, Colors.transparent],
            ),
          ),
        ),
        // Bottom gradient
        Positioned(
          bottom: 0, left: 0, right: 0,
          child: Container(
            height: 80,
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.bottomCenter,
                end: Alignment.topCenter,
                colors: [Colors.black45, Colors.transparent],
              ),
            ),
          ),
        ),
        // Bottom info row
        Positioned(
          bottom: 14, left: 14, right: 14,
          child: Row(
            children: [
              _imgBadge(_ago(p['createdAt']), Icons.access_time_rounded),
              const Spacer(),
              if (images.length > 1) ...[
                Row(
                  children: List.generate(
                    images.length.clamp(0, 6),
                    (i) => AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      width: _activeImg == i ? 18 : 6,
                      height: 6,
                      margin: const EdgeInsets.only(right: 4),
                      decoration: BoxDecoration(
                        color: _activeImg == i ? Colors.white : Colors.white38,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                _imgBadge(
                  '${_activeImg + 1}/${images.length}',
                  Icons.photo_library_rounded,
                ),
              ],
            ],
          ),
        ),
        // Tap-zone navigation
        if (images.length > 1) ...[
          Positioned(
            left: 0, top: 60, bottom: 60, width: 55,
            child: GestureDetector(
              onTap: () => _imgCtrl.animateToPage(
                (_activeImg - 1 + images.length) % images.length,
                duration: const Duration(milliseconds: 280),
                curve: Curves.easeInOut,
              ),
              child: Container(color: Colors.transparent),
            ),
          ),
          Positioned(
            right: 0, top: 60, bottom: 60, width: 55,
            child: GestureDetector(
              onTap: () => _imgCtrl.animateToPage(
                (_activeImg + 1) % images.length,
                duration: const Duration(milliseconds: 280),
                curve: Curves.easeInOut,
              ),
              child: Container(color: Colors.transparent),
            ),
          ),
        ],
      ],
    );
  }

  // ── Title card ─────────────────────────────────────────────────────────────
  // Apartment model fields used: bhkType, apartmentType, buildingType,
  // city, locality, expectedRent, deposit, latitude, longitude, createdAt.

  Widget _buildTitleCard(Map<String, dynamic> p, String address) {
    // Build a descriptive title from available model fields
    final titleParts = <String>[
      if (p['bhkType'] != null) p['bhkType'].toString(),
      if (p['apartmentType'] != null) p['apartmentType'].toString(),
      if (p['buildingType'] != null) p['buildingType'].toString(),
    ];
    final name = titleParts.isNotEmpty
        ? titleParts.join(' ')
        : 'Apartment';

    // preferredTenant is String[] — derive gender-like label
    final tenants = _list(p['preferredTenant'])
        .map((e) => e.toString().toLowerCase())
        .toList();
    final tenantLabel = tenants.isNotEmpty ? tenants.first : '';

    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Badges
          Wrap(
            spacing: 6, runSpacing: 6,
            children: [
              if (p['furnishing'] != null)
                _badge(p['furnishing'].toString(), _C.primaryLight, _C.primary),
              if (tenantLabel.isNotEmpty)
                _badge(
                  tenantLabel == 'boys' || tenantLabel == 'male'
                      ? '♂ Boys Only'
                      : tenantLabel == 'girls' || tenantLabel == 'female'
                          ? '♀ Girls Only'
                          : '⚥ Co-ed',
                  tenantLabel == 'girls' || tenantLabel == 'female'
                      ? const Color(0xFFFCE7F3)
                      : const Color(0xFFEFF6FF),
                  tenantLabel == 'girls' || tenantLabel == 'female'
                      ? const Color(0xFFEC4899)
                      : _C.blue,
                ),
              if (p['petAllowed'] == true)
                _badge('🐾 Pets OK', const Color(0xFFFFF7ED), _C.orange),
              if (p['nonVegAllowed'] == true)
                _badge('🍽 Non-Veg OK', const Color(0xFFFFF7ED), _C.orange),
            ],
          ),
          const SizedBox(height: 10),

          Text(
            name,
            style: const TextStyle(
              fontSize: 20, fontWeight: FontWeight.w800,
              color: _C.text1, letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 6),

          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.location_on_rounded, size: 14, color: _C.primary),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  address.isNotEmpty ? address : (p['city']?.toString() ?? ''),
                  style: const TextStyle(fontSize: 12, color: _C.text2, height: 1.4),
                ),
              ),
              if (p['latitude'] != null && p['longitude'] != null)
                GestureDetector(
                  onTap: () => _launch(
                    'https://maps.google.com/?q=${p['latitude']},${p['longitude']}',
                  ),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: _C.primaryLight,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.map_rounded, size: 11, color: _C.primary),
                        SizedBox(width: 3),
                        Text('Map', style: TextStyle(
                          fontSize: 11, fontWeight: FontWeight.w600, color: _C.primary,
                        )),
                      ],
                    ),
                  ),
                ),
            ],
          ),

          const SizedBox(height: 14),
          const Divider(color: _C.border, height: 1),
          const SizedBox(height: 14),

          // Price — model uses expectedRent & deposit
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    p['expectedRent'] != null
                        ? _fmt(p['expectedRent'])
                        : 'Price on request',
                    style: TextStyle(
                      fontSize: p['expectedRent'] != null ? 26 : 16,
                      fontWeight: FontWeight.w800,
                      color: _C.primary,
                    ),
                  ),
                  if (p['expectedRent'] != null)
                    const Text('/month',
                        style: TextStyle(fontSize: 12, color: _C.text3)),
                ],
              ),
              const Spacer(),
              if (p['deposit'] != null)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    const Text('Deposit',
                        style: TextStyle(fontSize: 10, color: _C.text3)),
                    Text(
                      _fmt(p['deposit']),
                      style: const TextStyle(
                        fontSize: 14, fontWeight: FontWeight.w700, color: _C.text2,
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ],
      ),
    );
  }

  // ── Description card ────────────────────────────────────────────────────────

  Widget _buildDescCard(Map<String, dynamic> p) {
    final desc  = (p['description'] ?? '').toString();
    final long  = desc.length > 150;
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle('Description', Icons.description_rounded),
          const SizedBox(height: 10),
          Text(
            desc.isEmpty ? 'No description provided.' : desc,
            style: const TextStyle(fontSize: 13.5, color: _C.text2, height: 1.65),
            maxLines: _descExpanded ? null : 3,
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
                    _descExpanded ? 'Show less' : 'Read more',
                    style: const TextStyle(
                      fontSize: 13, fontWeight: FontWeight.w600, color: _C.primary,
                    ),
                  ),
                  const SizedBox(width: 3),
                  Icon(
                    _descExpanded
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    size: 16, color: _C.primary,
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ── Overview card ──────────────────────────────────────────────────────────
  // Only uses fields present in the Apartment Prisma model.
Widget _buildOverviewCard(Map<String, dynamic> p) {
  _OverviewItem? tryAdd(IconData icon, dynamic raw, String label) {
    if (raw == null) return null;

    final value = raw.toString().trim();
    if (value.isEmpty || value.toLowerCase() == 'null') {
      return null;
    }

    return _OverviewItem(icon, value, label);
  }

  // Convert JSON / dynamic values to readable text
  final String? waterSupplyText =
      p['waterSupply'] != null ? _text(p['waterSupply']) : null;

  final String? parkingText =
      p['parking'] != null ? p['parking'].toString() : null;

  final String? conditionText =
      p['propertyCondition'] != null
          ? _text(p['propertyCondition'])
          : null;

  final String? floorText = p['floor'] != null
      ? '${p['floor']}'
        '${p['totalFloor'] != null ? ' / ${p['totalFloor']}' : ''}'
      : null;

  final String? builtUpAreaText = p['builtUpArea'] != null
      ? '${p['builtUpArea']} sq.ft'
      : null;

  final String? bathroomText = p['bathroom'] != null
      ? '${p['bathroom']} bath'
      : null;

  final String? balconyText = p['noOfBalcony'] != null
      ? '${p['noOfBalcony']} balcony'
      : null;

  final String? maintenanceText = p['maintenanceAmount'] != null
      ? '${_fmt(p['maintenanceAmount'])}'
        '${p['maintenance'] != null && p['maintenance'].toString().trim().isNotEmpty ? ' (${p['maintenance']})' : ''}'
      : null;

  final String? unitsAvailableText =
      p['unitsPropertiesAvailable'] == true ? 'Available' : null;

  final List<_OverviewItem> items = [
    tryAdd(
      Icons.event_rounded,
      p['availableFrom'],
      'Available From',
    ),
    tryAdd(
      Icons.layers_rounded,
      floorText,
      'Floor',
    ),
    tryAdd(
      Icons.square_foot_rounded,
      builtUpAreaText,
      'Built-up Area',
    ),
    tryAdd(
      Icons.home_rounded,
      p['propertyAge'],
      'Property Age',
    ),
    tryAdd(
      Icons.explore_rounded,
      p['facing'],
      'Facing',
    ),
    tryAdd(
      Icons.king_bed_rounded,
      p['bhkType'],
      'BHK Type',
    ),
    tryAdd(
      Icons.apartment_rounded,
      p['apartmentType'],
      'Apartment Type',
    ),
    tryAdd(
      Icons.business_rounded,
      p['buildingType'],
      'Building Type',
    ),
    tryAdd(
      Icons.chair_rounded,
      p['furnishing'],
      'Furnishing',
    ),
    tryAdd(
      Icons.local_parking_rounded,
      parkingText,
      'Parking',
    ),
    tryAdd(
      Icons.bathtub_rounded,
      bathroomText,
      'Bathroom',
    ),
    tryAdd(
      Icons.balcony_rounded,
      balconyText,
      'Balcony',
    ),
    tryAdd(
      Icons.water_drop_rounded,
      waterSupplyText,
      'Water Supply',
    ),
    tryAdd(
      Icons.monetization_on_rounded,
      maintenanceText,
      'Maintenance',
    ),
    tryAdd(
      Icons.star_outline_rounded,
      conditionText,
      'Condition',
    ),
    tryAdd(
      Icons.inventory_2_rounded,
      unitsAvailableText,
      'Units Available',
    ),
  ].whereType<_OverviewItem>().toList();

  if (items.isEmpty) {
    return const SizedBox.shrink();
  }

  return _card(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle(
          'Overview',
          Icons.grid_view_rounded,
        ),
        const SizedBox(height: 12),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate:
              const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            childAspectRatio: 3.0,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
          ),
          itemCount: items.length,
          itemBuilder: (_, i) {
            final item = items[i];

            return Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 10,
                vertical: 8,
              ),
              decoration: BoxDecoration(
                color: _C.bg,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: _C.border,
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    item.icon,
                    size: 16,
                    color: _C.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment:
                          CrossAxisAlignment.start,
                      mainAxisAlignment:
                          MainAxisAlignment.center,
                      children: [
                        Text(
                          item.value,
                          maxLines: 1,
                          overflow:
                              TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight:
                                FontWeight.w700,
                            color: _C.text1,
                          ),
                        ),
                        Text(
                          item.label,
                          style: const TextStyle(
                            fontSize: 10,
                            color: _C.text3,
                          ),
                        ),
                      ],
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
  // ── Amenities card ─────────────────────────────────────────────────────────

  Widget _buildAmenitiesCard(List<_AmenItem> items) {
    final show = _amenExpanded ? items : items.take(8).toList();
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle('Amenities', Icons.star_rounded),
          const SizedBox(height: 12),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 4,
              childAspectRatio: 0.85,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
            ),
            itemCount: show.length,
            itemBuilder: (_, i) {
              final a = show[i];
              return Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 48, height: 48,
                    decoration: BoxDecoration(
                      color: a.color.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: a.color.withOpacity(0.2)),
                    ),
                    child: Icon(a.icon, size: 22, color: a.color),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    a.label,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 10, color: _C.text2, fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              );
            },
          ),
          if (items.length > 8) ...[
            const SizedBox(height: 10),
            GestureDetector(
              onTap: () => setState(() => _amenExpanded = !_amenExpanded),
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
                  decoration: BoxDecoration(
                    color: _C.primaryLight,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    _amenExpanded
                        ? 'Show less'
                        : '+ ${items.length - 8} more amenities',
                    style: const TextStyle(
                      fontSize: 12, fontWeight: FontWeight.w600, color: _C.primary,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ── Preferred tenants card ─────────────────────────────────────────────────

  Widget _buildPreferredCard(Map<String, dynamic> p) {
    // Model field: preferredTenant String[]
    final tenants = _list(p['preferredTenant']);
    if (tenants.isEmpty) return const SizedBox.shrink();
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle('Preferred Tenants', Icons.people_alt_rounded),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8, runSpacing: 8,
            children: tenants
                .map((g) => Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: _C.primaryLight,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: _C.primary.withOpacity(0.2)),
                      ),
                      child: Text(
                        g.toString(),
                        style: const TextStyle(
                          fontSize: 12, fontWeight: FontWeight.w600, color: _C.primary,
                        ),
                      ),
                    ))
                .toList(),
          ),
        ],
      ),
    );
  }

  // ── Contact card ───────────────────────────────────────────────────────────
  // Model: userId Int (FK to User). We display a generic "Owner" label.
  // The User relation can provide a name but is not included in the API response
  // by default. If your backend includes the user object, adapt accordingly.

  Widget _buildContactCard(Map<String, dynamic> p) {
    // Try to get owner name from included user relation or fallback
    final userObj  = p['user'] as Map<String, dynamic>?;
    final name     = (userObj?['name']     ??
                      userObj?['username'] ??
                      'Owner').toString();
    final initial  = name.trim().isNotEmpty
        ? name.trim()[0].toUpperCase()
        : 'O';

    // userId is Int in model
    final ownerId = p['userId'] is int
        ? p['userId'] as int
        : int.tryParse(p['userId']?.toString() ?? '');

    final propertyId = p['id'] is int
        ? p['id'] as int
        : int.tryParse(p['id']?.toString() ?? '');

    return _card(
      child: Row(
        children: [
          Container(
            width: 50, height: 50,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [_C.primary, _C.accent],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Center(
              child: Text(
                initial,
                style: const TextStyle(
                  color: Colors.white, fontWeight: FontWeight.w800, fontSize: 20,
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: const TextStyle(
                    fontSize: 15, fontWeight: FontWeight.w700, color: _C.text1,
                  ),
                ),
                const Row(
                  children: [
                    Text('Verified Owner',
                        style: TextStyle(fontSize: 11, color: _C.text3)),
                    SizedBox(width: 4),
                    Icon(Icons.verified_rounded, color: _C.blue, size: 13),
                  ],
                ),
              ],
            ),
          ),
          GestureDetector(
            onTap: () {
              if (propertyId == null || ownerId == null) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Chat unavailable for this property')),
                );
                return;
              }
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => ChatScreen(
                    propertyId: propertyId,
                    ownerName: name,
                    ownerId: ownerId,
                  ),
                ),
              );
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [_C.primary, _C.accent],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(10),
                boxShadow: [
                  BoxShadow(
                    color: _C.primary.withOpacity(0.3),
                    blurRadius: 8, offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.chat_bubble_rounded, size: 14, color: Colors.white),
                  SizedBox(width: 5),
                  Text('Chat', style: TextStyle(
                    color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600,
                  )),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Bottom bar ─────────────────────────────────────────────────────────────
  // Model: secondaryNumber String? (there is no mobileNo field).

  Widget _buildBottomBar(Map<String, dynamic> p) {
    // Use secondaryNumber for contact; backend may also include a user phone.
    final phone = p['secondaryNumber']?.toString() ??
                  (p['user'] as Map<String, dynamic>?)?['phone']?.toString();

    return Container(
      decoration: BoxDecoration(
        color: _C.card,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.10),
            blurRadius: 16, offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              // WhatsApp button
              if (phone != null)
                Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: GestureDetector(
                    onTap: () => _launch('https://wa.me/$phone'),
                    child: Container(
                      width: 48, height: 48,
                      decoration: BoxDecoration(
                        color: _C.primary,
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: [
                          BoxShadow(
                            color: _C.primary.withOpacity(0.3),
                            blurRadius: 8, offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: const Icon(Icons.chat_rounded, color: Colors.white, size: 22),
                    ),
                  ),
                ),
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    side: const BorderSide(color: _C.primary, width: 1.5),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: phone != null ? () => _launch('tel:$phone') : null,
                  icon: const Icon(Icons.phone_rounded, color: _C.primary, size: 18),
                  label: const Text('Contact', style: TextStyle(
                    color: _C.primary, fontSize: 14, fontWeight: FontWeight.w700,
                  )),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _C.primary,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    elevation: 0,
                  ),
   onPressed: () {
  final apartmentId = int.tryParse(p['id']?.toString() ?? '');

  if (apartmentId == null) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Invalid Apartment Property ID'),
      ),
    );
    return;
  }

  // ✅ Open VisitSchedulerScreen directly
  Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => VisitSchedulerScreen(
        propertyId: apartmentId,
        propertyType: "Apartment",
      ),
    ),
  );
},
                  icon: const Icon(Icons.calendar_month_rounded, size: 18, color: Colors.white),
                  label: const Text('Schedule Visit', style: TextStyle(
                    color: Colors.white, fontSize: 13, fontWeight: FontWeight.w700,
                  )),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ══════════════════════════════ SMALL WIDGETS ════════════════════════════

  Widget _card({required Widget child}) => Container(
        color: _C.card,
        padding: const EdgeInsets.all(16),
        child: child,
      );

  Widget _gap() => Container(height: 8, color: _C.bg);

  Widget _sectionTitle(String title, IconData icon) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: _C.primaryLight,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, size: 14, color: _C.primary),
          ),
          const SizedBox(width: 8),
          Text(title, style: const TextStyle(
            fontSize: 15, fontWeight: FontWeight.w800, color: _C.text1,
          )),
        ],
      );

  Widget _badge(String label, Color bg, Color fg) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)),
        child: Text(label, style: TextStyle(
          fontSize: 11, fontWeight: FontWeight.w600, color: fg,
        )),
      );

  Widget _circleBtn(IconData icon, VoidCallback onTap, {Color color = Colors.white}) =>
      GestureDetector(
        onTap: onTap,
        child: Container(
          width: 36, height: 36,
          decoration: BoxDecoration(
            color: Colors.black.withOpacity(0.35),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: color, size: 18),
        ),
      );

  Widget _imgBadge(String label, IconData icon) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: Colors.black54,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: Colors.white, size: 11),
            const SizedBox(width: 4),
            Text(label, style: const TextStyle(
              color: Colors.white, fontSize: 10, fontWeight: FontWeight.w500,
            )),
          ],
        ),
      );

  Widget _noImg(double h) => Container(
        height: h,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [_C.primaryDark, _C.primary],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: const Center(
          child: Icon(Icons.apartment_rounded, size: 60, color: Colors.white30),
        ),
      );

  Widget _buildSkeleton() => Scaffold(
        backgroundColor: _C.bg,
        body: SingleChildScrollView(
          child: Column(
            children: [
              _shimmer(double.infinity, 300),
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _shimmer(220, 20),
                    const SizedBox(height: 10),
                    _shimmer(160, 14),
                    const SizedBox(height: 20),
                    _shimmer(double.infinity, 60),
                    const SizedBox(height: 16),
                    _shimmer(double.infinity, 100),
                  ],
                ),
              ),
            ],
          ),
        ),
      );

  Widget _shimmer(double w, double h) => Container(
        width: w, height: h,
        decoration: BoxDecoration(
          color: const Color(0xFFE8ECF0),
          borderRadius: BorderRadius.circular(8),
        ),
      );

  Widget _buildError() => Scaffold(
        backgroundColor: _C.bg,
        appBar: AppBar(
          backgroundColor: _C.primary,
          automaticallyImplyLeading: false,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back, color: Colors.white, size: 24),
            onPressed: () => Navigator.pop(context),
          ),
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 80, height: 80,
                  decoration: const BoxDecoration(
                    color: _C.primaryLight, shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.error_outline_rounded,
                      color: _C.primary, size: 40),
                ),
                const SizedBox(height: 16),
                const Text('Something went wrong', style: TextStyle(
                  fontSize: 18, fontWeight: FontWeight.w700, color: _C.text1,
                )),
                const SizedBox(height: 8),
                Text(_error!, textAlign: TextAlign.center,
                    style: const TextStyle(fontSize: 13, color: _C.text2)),
                const SizedBox(height: 24),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    OutlinedButton(
                      onPressed: () => Navigator.pop(context),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: _C.primary),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: const Text('Go Back',
                          style: TextStyle(color: _C.primary)),
                    ),
                    const SizedBox(width: 12),
                    ElevatedButton(
                      onPressed: _load,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _C.primary,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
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

// ─── Data models ──────────────────────────────────────────────────────────────

class _AmenItem {
  final IconData icon;
  final String   label;
  final Color    color;
  const _AmenItem(this.icon, this.label, this.color);
}

class _OverviewItem {
  final IconData icon;
  final String   value;
  final String   label;
  const _OverviewItem(this.icon, this.value, this.label);
}