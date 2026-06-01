
// PropertyDetails.dart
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
  static const primary      = Color(0xFF1B2D3E);
  static const primaryDark  = Color(0xFF1B2D3E);
  static const primaryLight = Color(0xFFEEF3F8);
  static const accent       = Color(0xFF2F4253);
  static const bg           = Color(0xFFF5F6FA);
  static const card         = Color(0xFFFFFFFF);
  static const text1        = Color(0xFF0D1B2A);
  static const text2        = Color(0xFF4A5568);
  static const text3        = Color(0xFF9AA5B4);
  static const border       = Color(0xFFE8ECF2);
  static const gold         = Color(0xFFF59E0B);
  static const red          = Color(0xFFEF4444);
  static const blue         = Color(0xFF3B82F6);
  static const orange       = Color(0xFFF97316);
  static const green        = Color(0xFF10B981);
  static const tagBg        = Color(0xFFFFF4E0);
  static const tagFg        = Color(0xFFB45309);
}

// ─── Main Screen ──────────────────────────────────────────────────────────────

class PropertyDetailScreen extends ConsumerStatefulWidget {
  final int propertyId;
  const PropertyDetailScreen({super.key, required this.propertyId});

  @override
  ConsumerState<PropertyDetailScreen> createState() =>
      _PropertyDetailScreenState();
}

class _PropertyDetailScreenState extends ConsumerState<PropertyDetailScreen>
    with TickerProviderStateMixin {
  Map<String, dynamic>? _prop;
  bool _loading = true;
  String? _error;

  int _activeImg = 0;
  bool _descExpanded = false;
  bool _rulesExpanded = false;
  bool _isLiked = false;
  bool _likeLoading = false;

  late PageController _imgCtrl;
  late AnimationController _fadeCtrl;
  late Animation<double> _fadeAnim;

  static const _base = "https://rentit-18-05.onrender.com";

  @override
  void initState() {
    super.initState();
    _imgCtrl = PageController();
    _fadeCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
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

  void _syncLike() {
    if (!mounted) return;
    final likeState = ref.read(likeProvider);
    likeState.whenData((likes) {
      final liked = likes.any(
        (l) => (l["property"]?["id"] ?? l["id"]) == widget.propertyId,
      );
      if (mounted && liked != _isLiked) setState(() => _isLiked = liked);
    });
  }

  Future<void> _toggleLike() async {
    if (_likeLoading) return;
    HapticFeedback.lightImpact();
    setState(() {
      _likeLoading = true;
      _isLiked = !_isLiked;
    });
    try {
      await ref.read(likeProvider.notifier).toggle(widget.propertyId);
      if (!mounted) return;
      ref.read(likeProvider).whenData((likes) {
        final liked = likes.any(
          (l) => (l["property"]?["id"] ?? l["id"]) == widget.propertyId,
        );
        if (mounted) setState(() => _isLiked = liked);
      });
    } catch (_) {
      if (mounted) setState(() => _isLiked = !_isLiked);
    } finally {
      if (mounted) setState(() => _likeLoading = false);
    }
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() { _loading = true; _error = null; });
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString("token");
      final headers = {
        "Authorization": "Bearer $token",
        "Content-Type": "application/json",
      };
      try {
        await http.post(
          Uri.parse("$_base/property/${widget.propertyId}/view"),
          headers: headers,
        );
      } catch (_) {}
      final response = await http.get(
        Uri.parse("$_base/property/${widget.propertyId}"),
        headers: headers,
      );
      if (!mounted) return;
      if (response.statusCode == 200) {
        setState(() {
          _prop = jsonDecode(response.body);
          _loading = false;
        });
        _fadeCtrl.forward();
        _syncLike();
      } else {
        setState(() {
          _error = "Failed to load property (${response.statusCode})";
          _loading = false;
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() { _error = e.toString(); _loading = false; });
    }
  }

  // ── Helpers ────────────────────────────────────────────────────────────────

  String _fmt(dynamic n) {
    if (n == null) return "—";
    final num = double.tryParse(n.toString());
    if (num == null) return n.toString();
    final str = num.toStringAsFixed(0);
    if (str.length <= 3) return "₹$str";
    final last3 = str.substring(str.length - 3);
    String rest = str.substring(0, str.length - 3);
    final buf = StringBuffer();
    int count = 0;
    for (int i = rest.length - 1; i >= 0; i--) {
      buf.write(rest[i]);
      count++;
      if (count == 2 && i != 0) { buf.write(','); count = 0; }
    }
    return "₹${buf.toString().split('').reversed.join()},$last3";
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
    if (v == null) return "";
    if (v is String) {
      try {
        final p = jsonDecode(v);
        if (p is List) return p.join(", ");
        return p.toString();
      } catch (_) { return v; }
    }
    if (v is List) return v.join(", ");
    return v.toString();
  }

  String _ago(dynamic v) {
    try {
      final d = DateTime.parse(v.toString());
      final diff = DateTime.now().difference(d);
      if (diff.inDays > 30) return "${(diff.inDays / 30).floor()}mo ago";
      if (diff.inDays > 0) return "${diff.inDays}d ago";
      if (diff.inHours > 0) return "${diff.inHours}h ago";
      return "Just now";
    } catch (_) { return "Recently"; }
  }

  String _fmtDate(dynamic v) {
    try {
      final d = DateTime.parse(v.toString());
      const m = ['Jan','Feb','Mar','Apr','May','Jun','Jul','Aug','Sep','Oct','Nov','Dec'];
      return "${d.day} ${m[d.month - 1]} ${d.year}";
    } catch (_) { return v.toString(); }
  }

  Future<void> _launch(String url) async {
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) await launchUrl(uri);
  }

  bool get _isPG {
    final p = _prop!;
    final t  = (p['propertyType']  ?? '').toString().toLowerCase();
    final t2 = (p['propertyType2'] ?? '').toString().toLowerCase();
    return t.contains('pg') || t2.contains('pg') ||
           t.contains('hostel') || t2.contains('hostel');
  }

  List<Map<String, dynamic>> _rooms() {
    final p = _prop!;
    final rooms = <Map<String, dynamic>>[];
    final raw = p['roomType'];
    if (raw != null) {
      for (final item in _list(raw)) {
        if (item is Map) {
          rooms.add({
            'name': item['type']?.toString() ?? item['name']?.toString() ?? 'Room',
            'rent': item['rent'] ?? item['price'],
            'deposit': item['deposit'],
            'availability': item['availability'] ?? item['slots'],
            'amenities': _list(item['amenities']),
          });
        }
      }
    }
    if (rooms.isEmpty && p['rent'] != null) {
      rooms.add({
        'name': 'Single Room',
        'rent': p['rent'],
        'deposit': p['deposit'],
        'availability': p['noOfAvailableSlots'],
        'amenities': [],
      });
    }
    return rooms;
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    ref.listen(likeProvider, (_, next) {
      next.whenData((likes) {
        final liked = likes.any(
          (l) => (l["property"]?["id"] ?? l["id"]) == widget.propertyId,
        );
        if (mounted && liked != _isLiked && !_likeLoading) {
          setState(() => _isLiked = liked);
        }
      });
    });

    if (_loading) return _buildSkeleton();
    if (_error != null) return _buildError();

    final p = _prop!;
    final images = _list(p['images']);
    final address = [p['street'], p['locality'], p['landmark'], p['city'], p['pincode']]
        .where((e) => e != null && e.toString().trim().isNotEmpty)
        .join(", ");
    final rooms = _isPG ? _rooms() : <Map<String, dynamic>>[];

    return Scaffold(
      backgroundColor: _C.bg,
      extendBodyBehindAppBar: true,
      body: FadeTransition(
        opacity: _fadeAnim,
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            // ── SLIVER APP BAR ────────────────────────────────────────────
            SliverAppBar(
              expandedHeight: 280,
              pinned: true,
              stretch: true,
              backgroundColor: _C.primaryDark,
              systemOverlayStyle: SystemUiOverlayStyle.light,
              automaticallyImplyLeading: false,
              leading: Padding(
                padding: const EdgeInsets.all(10),
                child: _circleBtn(Icons.arrow_back_ios_new_rounded,
                    () => Navigator.pop(context)),
              ),
              actions: [
                Padding(
                  padding: const EdgeInsets.only(right: 10, top: 10, bottom: 10),
                  child: _circleBtn(Icons.swap_horiz_rounded, () {}),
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
                  // ── TITLE CARD ──────────────────────────────────────────
                  _buildTitleCard(p, address, rooms),

                  _sectionDivider(),

                  // ── ABOUT PROPERTY ─────────────────────────────────────
                  if ((p['propertyDescription'] ?? p['description']) != null)
                    _buildAboutCard(p),

                  if ((p['propertyDescription'] ?? p['description']) != null)
                    _sectionDivider(),

                  // ── OVERVIEW ───────────────────────────────────────────
                  _buildOverviewCard(p),

                  _sectionDivider(),

                  // ── ROOM TYPES (PG) ────────────────────────────────────
                  if (_isPG && rooms.isNotEmpty) ...[
                    _buildRoomsCard(rooms),
                    _sectionDivider(),
                  ],

                  // ── AMENITIES ──────────────────────────────────────────
                  _buildAmenitiesCard(p),

                  _sectionDivider(),

                  // ── CONTACT ────────────────────────────────────────────
                  _buildContactCard(p),

                  _sectionDivider(),

                  // ── NEARBY ─────────────────────────────────────────────
                  _buildNearbyCard(p),

                  _sectionDivider(),

                  // ── RULES & REGULATIONS ───────────────────────────────
                  if (p['rulesAndRegulation'] != null ||
                      _list(p['restrictions']).isNotEmpty) ...[
                    _buildRulesCard(p),
                    _sectionDivider(),
                  ],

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

  // ══════════════════════════════ SECTIONS ════════════════════════════════

  // ── Image gallery ──────────────────────────────────────────────────────

  Widget _buildImageGallery(List images, Map<String, dynamic> p) {
    return Stack(
      fit: StackFit.expand,
      children: [
        // Images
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
          height: 100,
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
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
                colors: [Colors.black54, Colors.transparent],
              ),
            ),
          ),
        ),

        // Counter badge bottom right
        Positioned(
          bottom: 14, right: 14,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: Colors.black.withOpacity(0.55),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              "${_activeImg + 1} / ${images.isEmpty ? 1 : images.length}",
              style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ),
        ),

        // Tap navigation zones
        if (images.length > 1) ...[
          Positioned(
            left: 0, top: 60, bottom: 60, width: 55,
            child: GestureDetector(
              onTap: () {
                final prev = (_activeImg - 1 + images.length) % images.length;
                _imgCtrl.animateToPage(prev,
                    duration: const Duration(milliseconds: 280),
                    curve: Curves.easeInOut);
              },
              child: Container(color: Colors.transparent),
            ),
          ),
          Positioned(
            right: 0, top: 60, bottom: 60, width: 55,
            child: GestureDetector(
              onTap: () {
                final next = (_activeImg + 1) % images.length;
                _imgCtrl.animateToPage(next,
                    duration: const Duration(milliseconds: 280),
                    curve: Curves.easeInOut);
              },
              child: Container(color: Colors.transparent),
            ),
          ),
        ],
      ],
    );
  }

  // ── Title card ─────────────────────────────────────────────────────────

  Widget _buildTitleCard(
    Map<String, dynamic> p,
    String address,
    List<Map<String, dynamic>> rooms,
  ) {
    final name = (p['propertyName'] ?? p['propertyType2'] ?? p['propertyType'] ?? "Property").toString();
    final type2 = (p['propertyType2'] ?? p['propertyType'] ?? '').toString();
    final postedAgo = _ago(p['createdAt']);

    return _card(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Property name
          Text(
            name,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: _C.text1,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 5),

          // Address row
          Row(
            children: [
              const Icon(Icons.location_on_rounded, size: 13, color: _C.text3),
              const SizedBox(width: 3),
              Expanded(
                child: Text(
                  address.isNotEmpty ? address : (p['city']?.toString() ?? ""),
                  style: const TextStyle(fontSize: 12, color: _C.text2),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),

          // Type + posted
          Row(
            children: [
              const Icon(Icons.person_outline_rounded, size: 13, color: _C.text3),
              const SizedBox(width: 3),
              Text(
                type2.isNotEmpty ? type2 : "Property",
                style: const TextStyle(fontSize: 12, color: _C.text2, fontWeight: FontWeight.w500),
              ),
              const SizedBox(width: 10),
              const Icon(Icons.access_time_rounded, size: 12, color: _C.text3),
              const SizedBox(width: 3),
              Text(
                "Posted $postedAgo",
                style: const TextStyle(fontSize: 12, color: _C.text3),
              ),
            ],
          ),

          if (_isPG && rooms.isNotEmpty) ...[
            const SizedBox(height: 14),
            _buildRoomPricePills(rooms),
          ] else ...[
            const SizedBox(height: 14),
            _buildSinglePrice(p),
          ],
        ],
      ),
    );
  }

  Widget _buildRoomPricePills(List<Map<String, dynamic>> rooms) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: rooms.map((room) {
          final isFirst = rooms.indexOf(room) == 0;
          return Container(
            margin: const EdgeInsets.only(right: 10),
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
            decoration: BoxDecoration(
              color: isFirst ? _C.tagBg : _C.primaryLight,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isFirst
                    ? _C.tagFg.withOpacity(0.35)
                    : _C.primary.withOpacity(0.18),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  room['name'].toString(),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: isFirst ? _C.tagFg : _C.text2,
                  ),
                ),
                const SizedBox(height: 3),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      room['rent'] != null ? _fmt(room['rent']) : "—",
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: isFirst ? _C.tagFg : _C.primary,
                      ),
                    ),
                    Text(
                      "/mo",
                      style: TextStyle(
                        fontSize: 11,
                        color: isFirst ? _C.tagFg.withOpacity(0.7) : _C.text3,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildSinglePrice(Map<String, dynamic> p) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              p['rent'] != null ? _fmt(p['rent']) : "Price on request",
              style: TextStyle(
                fontSize: p['rent'] != null ? 26 : 16,
                fontWeight: FontWeight.w800,
                color: _C.primary,
              ),
            ),
            if (p['rent'] != null)
              const Text("/month", style: TextStyle(fontSize: 12, color: _C.text3)),
          ],
        ),
        const Spacer(),
        if (p['deposit'] != null)
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              const Text("Deposit", style: TextStyle(fontSize: 10, color: _C.text3)),
              Text(
                _fmt(p['deposit']),
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700, color: _C.text2),
              ),
            ],
          ),
      ],
    );
  }

  // ── About card ─────────────────────────────────────────────────────────

  Widget _buildAboutCard(Map<String, dynamic> p) {
    final desc = (p['propertyDescription'] ?? p['description'] ?? "").toString();
    final long = desc.length > 150;
    return _card(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionHeader("About Property"),
          const SizedBox(height: 10),
          Text(
            desc.isEmpty ? "No description provided." : desc,
            style: const TextStyle(fontSize: 13.5, color: _C.text2, height: 1.65),
            maxLines: _descExpanded ? null : 4,
            overflow: _descExpanded ? TextOverflow.visible : TextOverflow.ellipsis,
          ),
          if (long) ...[
            const SizedBox(height: 6),
            GestureDetector(
              onTap: () => setState(() => _descExpanded = !_descExpanded),
              child: Text(
                _descExpanded ? "Show less ▲" : "Read more ›",
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: _C.primary,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ── Overview card (table layout as requested) ─────────────────────────

  Widget _buildOverviewCard(Map<String, dynamic> p) {
    // Notice period badge
    final noticePeriod = p['noticePeriod'];
    final foodVal = p['foodIncluded'] == true
        ? (_text(p['foodType']).isNotEmpty ? _text(p['foodType']) : "Included")
        : "No Food";
    final foodLabel = p['foodIncluded'] == true ? "Food Facility" : "Food Facility";

    // Build overview rows — each row has 2 items
    final overviewItems = <_OverviewItem>[];

    void tryAdd(IconData icon, dynamic rawVal, String label) {
      final val = rawVal?.toString() ?? '';
      if (val.trim().isNotEmpty) overviewItems.add(_OverviewItem(icon, val, label));
    }

    tryAdd(Icons.person_outline_rounded,
        p['gender'] != null ? _capitalize(p['gender'].toString()) : null, "PG for");
    tryAdd(Icons.school_outlined,
        p['preferredTenant'] != null ? _text(p['preferredTenant']) : null, "Preferred Tenant");
    tryAdd(Icons.local_parking_rounded, p['parking'], "Parking");
    // Food row
    overviewItems.add(_OverviewItem(Icons.restaurant_rounded, foodVal, foodLabel));

    if (p['availableFrom'] != null)
      tryAdd(Icons.calendar_today_rounded, _fmtDate(p['availableFrom']), "Posted On");
    if (p['gateClosingTime'] != null)
      tryAdd(Icons.access_time_rounded, _text(p['gateClosingTime']), "Gate closing Time");
    if (p['floor'] != null)
      tryAdd(Icons.layers_rounded,
          "${p['floor']}${p['totalFloor'] != null ? ' / ${p['totalFloor']}' : ''}", "Floor");
    if (p['builtUpArea'] != null)
      tryAdd(Icons.square_foot_rounded, "${p['builtUpArea']} sq.ft", "Built-up Area");
    if (p['facing'] != null) tryAdd(Icons.explore_rounded, p['facing'], "Facing");
    if (p['propertyAge'] != null) tryAdd(Icons.home_rounded, p['propertyAge'], "Property Age");
    if (p['occupancy'] != null) tryAdd(Icons.vpn_key_rounded, p['occupancy'], "Occupancy");

    if (overviewItems.isEmpty) return const SizedBox.shrink();

    // Pair items into rows of 2
    final rows = <List<_OverviewItem>>[];
    for (int i = 0; i < overviewItems.length; i += 2) {
      rows.add([
        overviewItems[i],
        if (i + 1 < overviewItems.length) overviewItems[i + 1],
      ]);
    }

    return _card(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _sectionHeader("Overview"),
              const Spacer(),
              if (noticePeriod != null)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color: _C.primaryDark,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    "Notice Period: $noticePeriod Days",
                    style: const TextStyle(
                      fontSize: 11,
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),

          // Table layout
          Table(
            border: TableBorder(
              horizontalInside: BorderSide(color: _C.border, width: 1),
              verticalInside: BorderSide(color: _C.border, width: 1),
            ),
            columnWidths: const {
              0: FlexColumnWidth(1),
              1: FlexColumnWidth(1),
            },
            children: rows.map((row) {
              return TableRow(
                children: [
                  _overviewCell(row[0]),
                  row.length > 1 ? _overviewCell(row[1]) : const SizedBox(),
                ],
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _overviewCell(_OverviewItem item) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Icon(item.icon, size: 18, color: _C.text3),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.value,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: _C.text1,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  item.label,
                  style: const TextStyle(fontSize: 11, color: _C.text3),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ── Rooms card ─────────────────────────────────────────────────────────

  Widget _buildRoomsCard(List<Map<String, dynamic>> rooms) {
    return _card(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: rooms.map((room) => _buildRoomTile(room)).toList(),
      ),
    );
  }

  Widget _buildRoomTile(Map<String, dynamic> room) {
    final amenities = _list(room['amenities']);
    final icons = _roomAmenIcons(amenities);

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _C.border),
      ),
      child: Column(
        children: [
          // Top row: name + price + book button
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        room['name'].toString(),
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: _C.text1,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Text(
                            room['rent'] != null ? _fmt(room['rent']) : "—",
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: _C.text1,
                            ),
                          ),
                          const Text(
                            " /month",
                            style: TextStyle(fontSize: 12, color: _C.text3),
                          ),
                        ],
                      ),
                      if (room['deposit'] != null)
                        Text(
                          "Deposit ${_fmt(room['deposit'])}",
                          style: const TextStyle(fontSize: 11, color: _C.text3),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                SizedBox(
                  height: 38,
                  child: ElevatedButton(
                    onPressed: () {},
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _C.primaryDark,
                      padding: const EdgeInsets.symmetric(horizontal: 22),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(22),
                      ),
                      elevation: 0,
                    ),
                    child: const Text(
                      "Book",
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          const Divider(color: _C.border, height: 1),

          // Amenity icons row
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: icons.map((a) => _amenIconCol(a)).toList(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _amenIconCol(_AmenItem a) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(a.icon, size: 22, color: _C.text2),
        const SizedBox(height: 5),
        Text(
          a.label,
          style: const TextStyle(fontSize: 10, color: _C.text3),
          textAlign: TextAlign.center,
        ),
      ],
    );
  }

  List<_AmenItem> _roomAmenIcons(List amenities) {
    if (amenities.isEmpty) {
      return [
        _AmenItem(Icons.checkroom_rounded,     "Cupboard", _C.text2),
        _AmenItem(Icons.ac_unit_rounded,        "AC",       _C.text2),
        _AmenItem(Icons.remove_red_eye_rounded, "Att. Bath",_C.text2),
        _AmenItem(Icons.tv_rounded,             "TV",       _C.text2),
        _AmenItem(Icons.wifi_rounded,           "Wifi",     _C.text2),
      ];
    }
    return amenities.take(5).map((a) {
      final name = a.toString().toLowerCase();
      IconData icon = Icons.check_circle_outline_rounded;
      if (name.contains('ac') || name.contains('air')) icon = Icons.ac_unit_rounded;
      if (name.contains('wifi'))    icon = Icons.wifi_rounded;
      if (name.contains('tv'))      icon = Icons.tv_rounded;
      if (name.contains('bed'))     icon = Icons.bed_rounded;
      if (name.contains('bath'))    icon = Icons.remove_red_eye_rounded;
      if (name.contains('wardrobe') || name.contains('cup')) icon = Icons.checkroom_rounded;
      if (name.contains('fridge')) icon = Icons.kitchen_rounded;
      return _AmenItem(icon, a.toString(), _C.text2);
    }).toList();
  }

  // ── Amenities card ─────────────────────────────────────────────────────

  Widget _buildAmenitiesCard(Map<String, dynamic> p) {
    final items = _extractAmenities(p);
    if (items.isEmpty) return const SizedBox.shrink();

    return _card(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionHeader("Amenities"),
          const SizedBox(height: 14),

          // Chip-style amenity tags in Wrap
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: items.map((a) {
              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                decoration: BoxDecoration(
                  color: _C.primaryLight,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: _C.border),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(a.icon, size: 14, color: _C.text2),
                    const SizedBox(width: 6),
                    Text(
                      a.label,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: _C.text1,
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  List<_AmenItem> _extractAmenities(Map<String, dynamic> p) {
    final items = <_AmenItem>[];
    void add(bool condition, IconData icon, String label) {
      if (condition) items.add(_AmenItem(icon, label, _C.text2));
    }

    final pgAmenText = _text(p['pgAmenities']).toLowerCase();
    add(p['wifi'] == true || pgAmenText.contains('wifi'),    Icons.wifi_rounded,            "WiFi");
    add(p['powerBackup'] == true || pgAmenText.contains('power'), Icons.bolt_rounded,       "Power Backup");
    add(pgAmenText.contains('ac') || pgAmenText.contains('air'), Icons.ac_unit_rounded,     "AC");
    add(pgAmenText.contains('gym'),                           Icons.fitness_center_rounded,  "Gym");
    add(pgAmenText.contains('cctv'),                          Icons.videocam_rounded,        "CCTV");
    add(p['mess'] == true,                                    Icons.restaurant_rounded,      "Mess");
    add(p['laundry'] != null,                                 Icons.local_laundry_service_rounded, "Laundry");
    add(p['parking'] != null,                                 Icons.local_parking_rounded,   "Parking");
    add(p['lift'] != null,                                    Icons.elevator_rounded,        "Lift");

    final existingLabels = items.map((i) => i.label.toLowerCase()).toSet();
    for (final a in _list(p['pgAmenities'])) {
      final name = a.toString().toLowerCase();
      if (existingLabels.contains(name)) continue;
      existingLabels.add(name);
      IconData icon = Icons.check_circle_outline_rounded;
      if (name.contains('gym'))   icon = Icons.fitness_center_rounded;
      if (name.contains('pool'))  icon = Icons.pool_rounded;
      if (name.contains('park'))  icon = Icons.park_rounded;
      if (name.contains('cctv'))  icon = Icons.videocam_rounded;
      if (name.contains('ac'))    icon = Icons.ac_unit_rounded;
      items.add(_AmenItem(icon, a.toString(), _C.text2));
    }
    return items;
  }

  // ── Contact card ────────────────────────────────────────────────────────

  Widget _buildContactCard(Map<String, dynamic> p) {
    final name = (p['contactName'] ?? p['ownerName'] ?? "Owner").toString();
    final initial = name.trim().isNotEmpty ? name.trim()[0].toUpperCase() : "?";
    final rawOwner = p['userId'] ?? p['ownerId'];
    final ownerId = rawOwner is Map
        ? (rawOwner['id'] as num?)?.toInt()
        : int.tryParse(rawOwner?.toString() ?? '');

    return _card(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Row(
        children: [
          // Avatar
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: _C.green,
              borderRadius: BorderRadius.circular(23),
            ),
            child: Center(
              child: Text(
                initial,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  fontSize: 18,
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),

          Expanded(
            child: Text(
              name,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: _C.text1,
              ),
            ),
          ),

          // Chat Now button
          GestureDetector(
            onTap: () {
              final propertyId = int.tryParse(p['id']?.toString() ?? '');
              if (propertyId == null || ownerId == null) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text("Chat unavailable for this property")),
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
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 11),
              decoration: BoxDecoration(
                color: _C.primaryDark,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Text(
                "Chat now",
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Nearby card ─────────────────────────────────────────────────────────

  Widget _buildNearbyCard(Map<String, dynamic> p) {
    // Placeholder nearby items — in production these would come from API/maps
    final nearbyItems = [
      _NearbyItem(Icons.restaurant_rounded, Colors.orange, "Gowtam Restaurant", "Restaurant", "1.1 km away"),
      _NearbyItem(Icons.directions_bus_rounded, Colors.green, "Zoo Stand", "Bus Stop", "1.1 km away"),
    ];

    return _card(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionHeader("Nearby"),
          const SizedBox(height: 12),
          Row(
            children: nearbyItems.map((item) {
              return Expanded(
                child: Container(
                  margin: const EdgeInsets.only(right: 8),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: _C.primaryLight,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: _C.border),
                  ),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          width: 44,
                          height: 44,
                          color: item.color.withOpacity(0.15),
                          child: Icon(item.icon, color: item.color, size: 22),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.name,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: _C.text1,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              item.type,
                              style: const TextStyle(fontSize: 10, color: _C.text3),
                            ),
                            Row(
                              children: [
                                const Icon(Icons.location_on_rounded, size: 10, color: _C.green),
                                const SizedBox(width: 2),
                                Text(
                                  item.distance,
                                  style: const TextStyle(
                                    fontSize: 10,
                                    color: _C.green,
                                    fontWeight: FontWeight.w600,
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
            }).toList(),
          ),
        ],
      ),
    );
  }

  // ── Rules card ─────────────────────────────────────────────────────────

  Widget _buildRulesCard(Map<String, dynamic> p) {
    final rules = p['rulesAndRegulation']?.toString() ?? "";
    final restrictions = _list(p['restrictions']);

    return _card(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: () => setState(() => _rulesExpanded = !_rulesExpanded),
            borderRadius: BorderRadius.circular(8),
            child: Row(
              children: [
                const Icon(Icons.shield_outlined, size: 18, color: _C.text2),
                const SizedBox(width: 8),
                const Text(
                  "Rules & Regulations",
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: _C.text1,
                  ),
                ),
                const Spacer(),
                Icon(
                  _rulesExpanded
                      ? Icons.keyboard_arrow_up_rounded
                      : Icons.keyboard_arrow_down_rounded,
                  color: _C.text3,
                  size: 22,
                ),
              ],
            ),
          ),
          if (_rulesExpanded) ...[
            const SizedBox(height: 12),
            if (restrictions.isNotEmpty)
              ...restrictions.map(
                (r) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Padding(
                        padding: EdgeInsets.only(top: 5),
                        child: Icon(Icons.circle, size: 5, color: _C.text2),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          r.toString(),
                          style: const TextStyle(fontSize: 13, color: _C.text2, height: 1.5),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            if (rules.isNotEmpty)
              Text(rules, style: const TextStyle(fontSize: 13, color: _C.text2, height: 1.6)),
          ],
        ],
      ),
    );
  }

  // ── Bottom action bar ──────────────────────────────────────────────────

  Widget _buildBottomBar(Map<String, dynamic> p) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.08),
            blurRadius: 14,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Row(
            children: [
              // Chat icon button
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: _C.primaryLight,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: _C.border),
                ),
                child: const Icon(Icons.chat_bubble_outline_rounded, color: _C.primary, size: 20),
              ),
              const SizedBox(width: 10),

              // Contact button
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    side: const BorderSide(color: _C.primary, width: 1.5),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: p['mobileNo'] != null
                      ? () => _launch("tel:${p['mobileNo']}")
                      : null,
                  icon: const Icon(Icons.phone_rounded, color: _C.primary, size: 18),
                  label: const Text(
                    "Contact",
                    style: TextStyle(
                      color: _C.primary,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),

              // Schedule Visit button
              Expanded(
                flex: 2,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _C.primaryDark,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    elevation: 0,
                  ),
                  onPressed: () {
                    final propertyId = int.tryParse(p['id'].toString());
                    if (propertyId == null) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text("Invalid property ID")),
                      );
                      return;
                    }
                    final propertyType =
                        (p['propertyType']?.toString().trim().isNotEmpty ?? false)
                            ? p['propertyType'].toString()
                            : (p['propertyType2']?.toString().trim().isNotEmpty ?? false)
                                ? p['propertyType2'].toString()
                                : 'PG';
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => VisitSchedulerScreen(
                          propertyId: propertyId,
                          propertyType: propertyType,
                        ),
                      ),
                    );
                  },
                  icon: const Icon(Icons.calendar_month_rounded, size: 18, color: Colors.white),
                  label: const Text(
                    "Schedule Visit",
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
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

  // ══════════════════════════════ SMALL HELPERS ════════════════════════════

  Widget _card({required Widget child, EdgeInsets? padding}) {
    return Container(
      color: _C.card,
      padding: padding ?? const EdgeInsets.all(16),
      child: child,
    );
  }

  Widget _sectionDivider() => Container(height: 8, color: _C.bg);

  Widget _sectionHeader(String title) {
    return Text(
      title,
      style: const TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w800,
        color: _C.text1,
        letterSpacing: -0.2,
      ),
    );
  }

  Widget _circleBtn(IconData icon, VoidCallback onTap, {Color color = Colors.white}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: Colors.black.withOpacity(0.35),
          shape: BoxShape.circle,
        ),
        child: Icon(icon, color: color, size: 18),
      ),
    );
  }

  Widget _noImg(double h) {
    return Container(
      height: h,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [_C.primaryDark, _C.accent],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: const Center(
        child: Icon(Icons.apartment_rounded, size: 60, color: Colors.white30),
      ),
    );
  }

  String _capitalize(String s) {
    if (s.isEmpty) return s;
    return s[0].toUpperCase() + s.substring(1).toLowerCase();
  }

  // ── Skeleton ────────────────────────────────────────────────────────────

  Widget _buildSkeleton() {
    return Scaffold(
      backgroundColor: _C.bg,
      body: SingleChildScrollView(
        child: Column(
          children: [
            _shimmer(double.infinity, 280),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _shimmer(200, 22),
                  const SizedBox(height: 10),
                  _shimmer(150, 14),
                  const SizedBox(height: 20),
                  _shimmer(double.infinity, 56),
                  const SizedBox(height: 16),
                  _shimmer(double.infinity, 100),
                  const SizedBox(height: 16),
                  _shimmer(double.infinity, 160),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _shimmer(double w, double h) {
    return Container(
      width: w,
      height: h,
      decoration: BoxDecoration(
        color: const Color(0xFFE8ECF0),
        borderRadius: BorderRadius.circular(10),
      ),
    );
  }

  // ── Error screen ─────────────────────────────────────────────────────────

  Widget _buildError() {
    return Scaffold(
      backgroundColor: _C.bg,
      appBar: AppBar(
        backgroundColor: _C.primaryDark,
        automaticallyImplyLeading: false,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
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
                  color: _C.primaryLight,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.error_outline_rounded, color: _C.primary, size: 40),
              ),
              const SizedBox(height: 16),
              const Text(
                "Something went wrong",
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: _C.text1),
              ),
              const SizedBox(height: 8),
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 13, color: _C.text2),
              ),
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  OutlinedButton(
                    onPressed: () => Navigator.pop(context),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: _C.primary),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    child: const Text("Go Back", style: TextStyle(color: _C.primary)),
                  ),
                  const SizedBox(width: 12),
                  ElevatedButton(
                    onPressed: _load,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _C.primaryDark,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    child: const Text("Retry", style: TextStyle(color: Colors.white)),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ─── Data models ──────────────────────────────────────────────────────────────

class _AmenItem {
  final IconData icon;
  final String label;
  final Color color;
  const _AmenItem(this.icon, this.label, this.color);
}

class _OverviewItem {
  final IconData icon;
  final String value;
  final String label;
  const _OverviewItem(this.icon, this.value, this.label);
}

class _NearbyItem {
  final IconData icon;
  final Color color;
  final String name;
  final String type;
  final String distance;
  const _NearbyItem(this.icon, this.color, this.name, this.type, this.distance);
}