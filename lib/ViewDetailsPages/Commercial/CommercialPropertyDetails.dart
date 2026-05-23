// CommercialPropertyDetails.dart
// A-to-Z Full Clean Production Code
// Backend: NestJS + Prisma | Flutter + Riverpod

import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:rentit/feature/like/provider/like_provider.dart';
import 'package:rentit/main/chatscreen.dart';
import 'package:rentit/screen/visit_scheduler_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

// ─────────────────────────────────────────────────────────────────────────────
// CONSTANTS
// ─────────────────────────────────────────────────────────────────────────────
const String _kBase = 'http://10.128.3.103:5000';

// ─────────────────────────────────────────────────────────────────────────────
// THEME PALETTE
// ─────────────────────────────────────────────────────────────────────────────
class _C {
  static const primary      = Color(0xFF1A2B40);
  static const primaryMid   = Color(0xFF2F4253);
  static const primaryLight = Color(0xFFE8F0F9);
  static const accent       = Color(0xFF52697D);
  static const green        = Color(0xFF10B981);
  static const red          = Color(0xFFEF4444);
  static const blue         = Color(0xFF3B82F6);
  static const orange       = Color(0xFFF97316);
  static const gold         = Color(0xFFF59E0B);
  static const bg           = Color(0xFFF4F6F9);
  static const card         = Color(0xFFFFFFFF);
  static const text1        = Color(0xFF0D1B2A);
  static const text2        = Color(0xFF4A5568);
  static const text3        = Color(0xFF9AA5B4);
  static const border       = Color(0xFFEDF0F4);
}

// ─────────────────────────────────────────────────────────────────────────────
// SMALL DATA MODELS
// ─────────────────────────────────────────────────────────────────────────────
class _OverviewItem {
  final IconData icon;
  final String   value;
  final String   label;
  const _OverviewItem(this.icon, this.value, this.label);
}

// ─────────────────────────────────────────────────────────────────────────────
// MAIN SCREEN
// ─────────────────────────────────────────────────────────────────────────────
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
  bool   _loading = true;
  String? _error;

  // Gallery
  int _activeImg = 0;
  late PageController _pageCtrl;

  // Expand toggles
  bool _descExpanded = false;
  bool _featExpanded = false;

  // Like
  bool _isLiked     = false;
  bool _likeLoading = false;

  // Animation
  late AnimationController _fadeCtrl;
  late Animation<double>   _fadeAnim;

  // ── Init / Dispose ─────────────────────────────────────────────────────────
  @override
  void initState() {
    super.initState();
    _pageCtrl = PageController();
    _fadeCtrl = AnimationController(
      vsync:    this,
      duration: const Duration(milliseconds: 550),
    );
    _fadeAnim = CurvedAnimation(parent: _fadeCtrl, curve: Curves.easeOut);
    _load();
  }

  @override
  void dispose() {
    _pageCtrl.dispose();
    _fadeCtrl.dispose();
    super.dispose();
  }

  // ── Helpers ────────────────────────────────────────────────────────────────
  Future<String?> _token() async {
    final p = await SharedPreferences.getInstance();
    return p.getString('token');
  }

  List<dynamic> _list(dynamic v) {
    if (v == null) return [];
    if (v is List) return v;
    if (v is String) {
      try {
        final p = jsonDecode(v);
        return p is List ? p : [v];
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

  /// Format number as Indian currency string e.g. ₹1,20,000
  String _fmt(dynamic n) {
    if (n == null) return '—';
    final num = double.tryParse(n.toString());
    if (num == null) return n.toString();
    final str   = num.toStringAsFixed(0);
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

  bool _notEmpty(dynamic v) =>
      v != null && v.toString().trim().isNotEmpty && v != 'null';

  bool _hasAvailability(Map p) =>
      p['availabilityDay'] != null ||
      p['startTime'] != null ||
      p['endTime'] != null ||
      p['availableAllDay'] != null ||
      p['availableFrom'] != null;

  Future<void> _launch(String url) async {
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) await launchUrl(uri);
  }

  // ── Sync Like State ────────────────────────────────────────────────────────
  void _syncLike() {
    if (!mounted) return;
    ref.read(likeProvider).whenData((likes) {
      final liked = likes.any((l) {
        final pid = l['property']?['id'] ?? l['propertyId'];
        return pid == widget.propertyId;
      });
      if (mounted && liked != _isLiked) {
        setState(() => _isLiked = liked);
      }
    });
  }

  // ── Load Property ──────────────────────────────────────────────────────────
  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });

    try {
      final token = await _token();
      final headers = <String, String>{
        if (token != null && token.isNotEmpty)
          'Authorization': 'Bearer $token',
      };

      // Fire-and-forget: increment view count (✅ correct endpoint)
      http.post(
        Uri.parse('$_kBase/commercial/${widget.propertyId}/view'),
        headers: headers,
      );

      final res = await http.get(
        Uri.parse('$_kBase/commercial/${widget.propertyId}'),
        headers: headers,
      );

      if (!mounted) return;

      if (res.statusCode == 200) {
        final data = jsonDecode(res.body) as Map<String, dynamic>;
        setState(() { _prop = data; _loading = false; });
        _fadeCtrl.forward();
        _syncLike();
      } else {
        setState(() { _error = 'Server error ${res.statusCode}'; _loading = false; });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() { _error = e.toString(); _loading = false; });
    }
  }

  // ── Toggle Like ────────────────────────────────────────────────────────────
  Future<void> _toggleLike() async {
    if (_likeLoading) return;
    HapticFeedback.lightImpact();

    setState(() { _likeLoading = true; _isLiked = !_isLiked; });

    try {
      await ref.read(likeProvider.notifier).toggle(widget.propertyId);
      if (!mounted) return;
      ref.read(likeProvider).whenData((likes) {
        final liked = likes.any((l) {
          final pid = l['property']?['id'] ?? l['propertyId'];
          return pid == widget.propertyId;
        });
        if (mounted) setState(() => _isLiked = liked);
      });
    } catch (e) {
      if (mounted) setState(() => _isLiked = !_isLiked); // rollback
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Like failed: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _likeLoading = false);
    }
  }

  // ═══════════════════════════════════ BUILD ════════════════════════════════

  @override
  Widget build(BuildContext context) {
    if (_loading) return _buildSkeleton();
    if (_error != null) return _buildError();

    final p       = _prop!;
    final images  = _list(p['images']);
    final address = [p['street'], p['locality'], p['landmark'], p['city']]
        .where((e) => e != null && e.toString().trim().isNotEmpty)
        .join(', ');

    return Scaffold(
      backgroundColor: _C.bg,
      extendBodyBehindAppBar: true,
      body: FadeTransition(
        opacity: _fadeAnim,
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            // ── Sliver App Bar ────────────────────────────────────────────────
            SliverAppBar(
              expandedHeight: 300,
              pinned:         true,
              stretch:        true,
              backgroundColor: _C.primary,
              systemOverlayStyle: SystemUiOverlayStyle.light,
              automaticallyImplyLeading: false,
              leading: Padding(
                padding: const EdgeInsets.all(8),
                child: _circleBtn(Icons.arrow_back,
                    () => Navigator.pop(context)),
              ),
              actions: [
                Padding(
                  padding: const EdgeInsets.all(8),
                  child: _circleBtn(
                    _isLiked
                        ? Icons.favorite_rounded
                        : Icons.favorite_border_rounded,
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
                background:   _buildGallery(images, p),
              ),
            ),

            SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildTitleCard(p, address),
                  _gap(),
                  _buildPricingCard(p),
                  _gap(),
                  if (_notEmpty(p['description'])) ...[
                    _buildDescCard(p), _gap(),
                  ],
                  _buildOverviewCard(p),
                  _gap(),
                  if (_list(p['otherFeatures']).isNotEmpty ||
                      _list(p['furnishing']).isNotEmpty) ...[
                    _buildFeaturesCard(p), _gap(),
                  ],
                  if (_list(p['idealFor']).isNotEmpty) ...[
                    _buildIdealForCard(p), _gap(),
                  ],
                  if (_hasAvailability(p)) ...[
                    _buildAvailabilityCard(p), _gap(),
                  ],
                  if (_notEmpty(p['addOthertags'])) ...[
                    _buildTagsCard(p), _gap(),
                  ],
                  if (p['latitude'] != null && p['longitude'] != null) ...[
                    _buildLocationCard(p), _gap(),
                  ],
                  _buildContactCard(p),
                  _gap(),
                  _buildListingInfoCard(p),
                  const SizedBox(height: 120),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: _buildBottomBar(p),
    );
  }

  // ══════════════════════════════ SECTIONS ══════════════════════════════════

  // ── Gallery ────────────────────────────────────────────────────────────────
  Widget _buildGallery(List images, Map<String, dynamic> p) {
    return Stack(
      fit: StackFit.expand,
      children: [
        // Page view
        PageView.builder(
          controller: _pageCtrl,
          itemCount:  images.isEmpty ? 1 : images.length,
          onPageChanged: (i) => setState(() => _activeImg = i),
          itemBuilder: (_, i) {
            if (images.isEmpty) return _noImgPlaceholder(double.infinity);
            return Image.network(
              images[i].toString(),
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => _noImgPlaceholder(double.infinity),
            );
          },
        ),

        // Top gradient
        Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end:   Alignment.center,
              colors: [Colors.black54, Colors.transparent],
            ),
          ),
        ),

        // Bottom gradient
        Positioned(
          bottom: 0, left: 0, right: 0,
          child: Container(
            height: 90,
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.bottomCenter,
                end:   Alignment.topCenter,
                colors: [Colors.black54, Colors.transparent],
              ),
            ),
          ),
        ),

        // Bottom info bar
        Positioned(
          bottom: 14, left: 14, right: 14,
          child: Row(
            children: [
              _imgBadge(_ago(p['createdAt']), Icons.access_time_rounded),

              // Views count
              const SizedBox(width: 8),
              _imgBadge(
                '${p['viewscount'] ?? 0} views',
                Icons.remove_red_eye_outlined,
              ),

              const Spacer(),
              if (images.length > 1) ...[
                // Dot indicators
                Row(
                  children: List.generate(
                    images.length.clamp(0, 7),
                    (i) => AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      width:  _activeImg == i ? 18 : 6,
                      height: 6,
                      margin: const EdgeInsets.only(right: 4),
                      decoration: BoxDecoration(
                        color: _activeImg == i
                            ? Colors.white : Colors.white38,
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

        // Tap zones left / right
        if (images.length > 1) ...[
          Positioned(
            left: 0, top: 60, bottom: 60, width: 55,
            child: GestureDetector(
              onTap: () {
                final prev = (_activeImg - 1 + images.length) % images.length;
                _pageCtrl.animateToPage(prev,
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
                _pageCtrl.animateToPage(next,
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

  // ── Title Card ─────────────────────────────────────────────────────────────
  Widget _buildTitleCard(Map<String, dynamic> p, String address) {
    final propType     = (p['commercialPropertyType'] ??
                          p['propertyType'] ?? 'Commercial Property').toString();
    final buildingType = p['buildingType']?.toString() ?? '';
    final isVerified   = p['isDraft'] == false;

    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Badges
          Wrap(
            spacing: 6, runSpacing: 6,
            children: [
              if (isVerified)
                _badge('✓ Verified', _C.primaryLight, _C.primary),
              if (_notEmpty(p['rentType']))
                _badge(p['rentType'].toString().toUpperCase(),
                    const Color(0xFFEFF6FF), _C.blue),
              if (p['rentNegotiable'] == true)
                _badge('Negotiable', const Color(0xFFF0FDF4), _C.green),
            ],
          ),
          const SizedBox(height: 10),

          Text(propType,
              style: const TextStyle(
                fontSize:      22,
                fontWeight:    FontWeight.w800,
                color:         _C.text1,
                letterSpacing: -0.4,
              )),

          if (buildingType.isNotEmpty) ...[
            const SizedBox(height: 3),
            Text(buildingType,
                style: const TextStyle(fontSize: 14, color: _C.text2)),
          ],

          const SizedBox(height: 10),

          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.location_on_rounded,
                  size: 15, color: _C.primary),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  address.isNotEmpty ? address : (p['city']?.toString() ?? ''),
                  style: const TextStyle(
                      fontSize: 13, color: _C.text2, height: 1.4),
                ),
              ),
              if (p['latitude'] != null && p['longitude'] != null)
                GestureDetector(
                  onTap: () => _launch(
                      'https://maps.google.com/?q=${p['latitude']},${p['longitude']}'),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 9, vertical: 4),
                    decoration: BoxDecoration(
                      color:        _C.primaryLight,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.map_rounded, size: 12, color: _C.primary),
                        SizedBox(width: 3),
                        Text('Map',
                            style: TextStyle(
                              fontSize:   11,
                              fontWeight: FontWeight.w600,
                              color:      _C.primary,
                            )),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  // ── Pricing Card ───────────────────────────────────────────────────────────
  Widget _buildPricingCard(Map<String, dynamic> p) {
    final rent       = p['expectedRent'];
    final deposit    = p['deposit'];
    final maint      = p['maintenanceAmount'];
    final maintExtra = p['maintenanceExtra'] == true;
    final leaseDur   = p['leaseDuration']?.toString() ?? '';
    final lockIn     = p['lockinPeriod']?.toString() ?? '';

    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle('Pricing & Lease', Icons.currency_rupee_rounded),
          const SizedBox(height: 16),

          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Monthly Rent',
                      style: TextStyle(fontSize: 11, color: _C.text3)),
                  const SizedBox(height: 2),
                  Text(
                    rent != null ? _fmt(rent) : 'On Request',
                    style: TextStyle(
                      fontSize:   rent != null ? 28 : 18,
                      fontWeight: FontWeight.w900,
                      color:      _C.primary,
                    ),
                  ),
                  if (rent != null)
                    const Text('/month',
                        style: TextStyle(fontSize: 12, color: _C.text3)),
                ],
              ),
              const Spacer(),
              if (deposit != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 14, vertical: 10),
                  decoration: BoxDecoration(
                    color:        const Color(0xFFFFF8EC),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                        color: _C.gold.withOpacity(0.3)),
                  ),
                  child: Column(
                    children: [
                      const Icon(Icons.account_balance_wallet_outlined,
                          size: 16, color: _C.gold),
                      const SizedBox(height: 4),
                      Text(_fmt(deposit),
                          style: const TextStyle(
                            fontSize:   16,
                            fontWeight: FontWeight.w800,
                            color:      _C.gold,
                          )),
                      const Text('Deposit',
                          style: TextStyle(fontSize: 10, color: _C.text3)),
                    ],
                  ),
                ),
            ],
          ),

          if (maint != null || leaseDur.isNotEmpty || lockIn.isNotEmpty) ...[
            const SizedBox(height: 14),
            const Divider(color: _C.border, height: 1),
            const SizedBox(height: 14),
            Wrap(
              spacing: 10, runSpacing: 8,
              children: [
                if (maint != null)
                  _infoChip(
                    Icons.build_outlined,
                    'Maintenance: ${_fmt(maint)}${maintExtra ? ' (extra)' : ''}',
                    _C.text2,
                  ),
                if (leaseDur.isNotEmpty)
                  _infoChip(Icons.calendar_today_outlined,
                      'Lease: $leaseDur', _C.text2),
                if (lockIn.isNotEmpty)
                  _infoChip(Icons.lock_outline,
                      'Lock-in: $lockIn', _C.text2),
              ],
            ),
          ],
        ],
      ),
    );
  }

  // ── Description Card ───────────────────────────────────────────────────────
  Widget _buildDescCard(Map<String, dynamic> p) {
    final desc = (p['description'] ?? '').toString();
    final long = desc.length > 160;

    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle('Description', Icons.description_rounded),
          const SizedBox(height: 10),
          AnimatedCrossFade(
            firstChild: Text(desc,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    fontSize: 13.5, color: _C.text2, height: 1.65)),
            secondChild: Text(desc,
                style: const TextStyle(
                    fontSize: 13.5, color: _C.text2, height: 1.65)),
            crossFadeState: _descExpanded
                ? CrossFadeState.showSecond
                : CrossFadeState.showFirst,
            duration: const Duration(milliseconds: 250),
          ),
          if (long) ...[
            const SizedBox(height: 8),
            GestureDetector(
              onTap: () =>
                  setState(() => _descExpanded = !_descExpanded),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _descExpanded ? 'Show less' : 'Read more',
                    style: const TextStyle(
                      fontSize:   13,
                      fontWeight: FontWeight.w600,
                      color:      _C.primary,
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

  // ── Overview Card ──────────────────────────────────────────────────────────
  Widget _buildOverviewCard(Map<String, dynamic> p) {
    _OverviewItem? tryAdd(IconData icon, dynamic val, String lbl) {
      if (val == null) return null;
      final s = val.toString().trim();
      if (s.isEmpty || s == '0' || s == 'null') return null;
      return _OverviewItem(icon, s, lbl);
    }

    final items = <_OverviewItem>[
      ...[tryAdd(Icons.square_foot_rounded,
          p['builtUpArea'] != null ? '${p['builtUpArea']} sq.ft' : null,
          'Built-up Area')].whereType<_OverviewItem>(),
      ...[tryAdd(Icons.layers_rounded,
          p['floor'] != null
              ? '${p['floor']}${p['totalFloor'] != null ? ' / ${p['totalFloor']}' : ''}'
              : null,
          'Floor')].whereType<_OverviewItem>(),
      ...[tryAdd(Icons.home_work_rounded,
          p['buildingType'], 'Building Type')].whereType<_OverviewItem>(),
      ...[tryAdd(Icons.history_rounded,
          p['propertyAge'], 'Property Age')].whereType<_OverviewItem>(),
      ...[tryAdd(Icons.chair_alt_outlined,
          _text(p['furnishing']), 'Furnishing')].whereType<_OverviewItem>(),
      ...[tryAdd(Icons.event_rounded,
          p['availableFrom'] != null ? _fmtDate(p['availableFrom']) : null,
          'Available From')].whereType<_OverviewItem>(),
      ...[tryAdd(Icons.payments_outlined,
          p['rentNegotiable'] == true
              ? 'Yes'
              : p['rentNegotiable'] == false ? 'No' : null,
          'Rent Negotiable')].whereType<_OverviewItem>(),
      ...[tryAdd(Icons.account_balance_outlined,
          p['depositNegotiable'] == true
              ? 'Yes'
              : p['depositNegotiable'] == false ? 'No' : null,
          'Deposit Negotiable')].whereType<_OverviewItem>(),
      ...[tryAdd(Icons.build_circle_outlined,
          p['maintenanceExtra'] == true
              ? 'Extra'
              : p['maintenanceExtra'] == false ? 'Included' : null,
          'Maintenance')].whereType<_OverviewItem>(),
      ...[tryAdd(Icons.category_outlined,
          _text(p['commercialPropertyType']), 'Type')].whereType<_OverviewItem>(),
      ...[tryAdd(Icons.remove_red_eye_outlined,
          '${p['viewscount'] ?? 0}', 'Views')].whereType<_OverviewItem>(),
    ];

    if (items.isEmpty) return const SizedBox.shrink();

    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle('Property Overview', Icons.grid_view_rounded),
          const SizedBox(height: 14),
          GridView.builder(
            shrinkWrap:  true,
            physics:     const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount:   2,
              childAspectRatio: 2.8,
              crossAxisSpacing: 10,
              mainAxisSpacing:  10,
            ),
            itemCount:   items.length,
            itemBuilder: (_, i) {
              final item = items[i];
              return Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color:        _C.bg,
                  borderRadius: BorderRadius.circular(10),
                  border:       Border.all(color: _C.border),
                ),
                child: Row(
                  children: [
                    Icon(item.icon, size: 16, color: _C.primary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment:  MainAxisAlignment.center,
                        children: [
                          Text(item.value,
                              style: const TextStyle(
                                fontSize:   11,
                                fontWeight: FontWeight.w700,
                                color:      _C.text1,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis),
                          Text(item.label,
                              style: const TextStyle(
                                  fontSize: 10, color: _C.text3)),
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

  // ── Features Card ──────────────────────────────────────────────────────────
  Widget _buildFeaturesCard(Map<String, dynamic> p) {
    final furnishing    = _list(p['furnishing']);
    final otherFeatures = _list(p['otherFeatures']);
    final all  = [...furnishing, ...otherFeatures];
    if (all.isEmpty) return const SizedBox.shrink();
    final show = _featExpanded ? all : all.take(8).toList();

    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle('Features & Furnishing', Icons.star_rounded),
          const SizedBox(height: 12),
          GridView.builder(
            shrinkWrap:  true,
            physics:     const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount:   3,
              childAspectRatio: 2.6,
              crossAxisSpacing: 8,
              mainAxisSpacing:  8,
            ),
            itemCount:   show.length,
            itemBuilder: (_, i) {
              return Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 8, vertical: 6),
                decoration: BoxDecoration(
                  color:        _C.primaryLight,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                      color: _C.primary.withOpacity(0.15)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.check_circle_outline_rounded,
                        size: 13, color: _C.primary),
                    const SizedBox(width: 5),
                    Expanded(
                      child: Text(
                        show[i].toString(),
                        style: const TextStyle(
                          fontSize:   11,
                          fontWeight: FontWeight.w500,
                          color:      _C.text1,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
          if (all.length > 8) ...[
            const SizedBox(height: 10),
            GestureDetector(
              onTap: () => setState(() => _featExpanded = !_featExpanded),
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 16, vertical: 7),
                  decoration: BoxDecoration(
                    color:        _C.primaryLight,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    _featExpanded ? 'Show less' : '+ ${all.length - 8} more',
                    style: const TextStyle(
                      fontSize:   12,
                      fontWeight: FontWeight.w600,
                      color:      _C.primary,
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

  // ── Ideal For Card ─────────────────────────────────────────────────────────
  Widget _buildIdealForCard(Map<String, dynamic> p) {
    final items = _list(p['idealFor']);
    if (items.isEmpty) return const SizedBox.shrink();

    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle('Ideal For', Icons.business_center_rounded),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8, runSpacing: 8,
            children: items.map((item) => _idealChip(item.toString())).toList(),
          ),
        ],
      ),
    );
  }

  Widget _idealChip(String label) {
    final icon = _idealIcon(label.toLowerCase());
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color:        _C.primaryLight,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _C.primary.withOpacity(0.2)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: _C.primary),
          const SizedBox(width: 5),
          Text(label,
              style: const TextStyle(
                fontSize:   12,
                fontWeight: FontWeight.w600,
                color:      _C.primary,
              )),
        ],
      ),
    );
  }

  IconData _idealIcon(String label) {
    if (label.contains('office'))   return Icons.business_rounded;
    if (label.contains('retail'))   return Icons.storefront_rounded;
    if (label.contains('show'))     return Icons.display_settings_rounded;
    if (label.contains('ware'))     return Icons.warehouse_rounded;
    if (label.contains('food') || label.contains('restaurant'))
      return Icons.restaurant_rounded;
    if (label.contains('co-work') || label.contains('cowork'))
      return Icons.groups_rounded;
    if (label.contains('medical'))  return Icons.local_hospital_rounded;
    if (label.contains('gym') || label.contains('fitness'))
      return Icons.fitness_center_rounded;
    return Icons.check_circle_outline_rounded;
  }

  // ── Availability Card ──────────────────────────────────────────────────────
  Widget _buildAvailabilityCard(Map<String, dynamic> p) {
    final days      = _list(p['availabilityDay']);
    final startTime = p['startTime']?.toString() ?? '';
    final endTime   = p['endTime']?.toString() ?? '';
    final allDay    = p['availableAllDay'] == true;
    final avFrom    = p['availableFrom'];

    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle('Availability', Icons.access_time_rounded),
          const SizedBox(height: 14),

          if (avFrom != null) ...[
            _availRow(Icons.event_available_rounded,
                'Available From', _fmtDate(avFrom)),
            const SizedBox(height: 10),
          ],

          if (allDay) ...[
            _availRow(Icons.wb_sunny_rounded, 'Timing', 'All Day'),
            const SizedBox(height: 10),
          ] else if (startTime.isNotEmpty || endTime.isNotEmpty) ...[
            _availRow(
              Icons.schedule_rounded,
              'Timing',
              '${startTime.isNotEmpty ? startTime : '—'} → ${endTime.isNotEmpty ? endTime : '—'}',
            ),
            const SizedBox(height: 10),
          ],

          if (days.isNotEmpty) ...[
            const Text('Available Days',
                style: TextStyle(
                    fontSize:   11,
                    color:      _C.text3,
                    fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            _buildDaysRow(days),
          ],
        ],
      ),
    );
  }

  Widget _availRow(IconData icon, String label, String value) => Row(
        children: [
          Container(
            width: 36, height: 36,
            decoration: const BoxDecoration(
                color: _C.primaryLight, shape: BoxShape.circle),
            child: Icon(icon, size: 16, color: _C.primary),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label,
                  style: const TextStyle(fontSize: 11, color: _C.text3)),
              Text(value,
                  style: const TextStyle(
                    fontSize:   13,
                    fontWeight: FontWeight.w700,
                    color:      _C.text1,
                  )),
            ],
          ),
        ],
      );

  Widget _buildDaysRow(List days) {
    const allDays    = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final activeDays = days.map((d) => d.toString().toLowerCase()).toSet();

    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: allDays.map((day) {
        final isActive = activeDays.any((d) =>
            d.startsWith(day.toLowerCase()));
        return Container(
          width: 38, height: 38,
          decoration: BoxDecoration(
            color: isActive ? _C.primary : _C.bg,
            shape: BoxShape.circle,
            border: Border.all(
                color: isActive ? _C.primary : _C.border),
          ),
          child: Center(
            child: Text(day[0],
                style: TextStyle(
                  fontSize:   12,
                  fontWeight: FontWeight.w700,
                  color:      isActive ? Colors.white : _C.text3,
                )),
          ),
        );
      }).toList(),
    );
  }

  // ── Tags Card ──────────────────────────────────────────────────────────────
  Widget _buildTagsCard(Map<String, dynamic> p) {
    final raw  = p['addOthertags']?.toString() ?? '';
    if (raw.isEmpty) return const SizedBox.shrink();
    final tags = raw.split(',').map((t) => t.trim())
        .where((t) => t.isNotEmpty).toList();
    if (tags.isEmpty) return const SizedBox.shrink();

    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle('Other Tags', Icons.label_outline_rounded),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8, runSpacing: 8,
            children: tags.map((t) => Container(
              padding: const EdgeInsets.symmetric(
                  horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color:        _C.bg,
                borderRadius: BorderRadius.circular(20),
                border:       Border.all(color: _C.border),
              ),
              child: Text(t,
                  style: const TextStyle(fontSize: 12, color: _C.text2)),
            )).toList(),
          ),
        ],
      ),
    );
  }

  // ── Location Card ──────────────────────────────────────────────────────────
  Widget _buildLocationCard(Map<String, dynamic> p) {
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _sectionTitle('Location', Icons.location_on_rounded),
              const Spacer(),
              GestureDetector(
                onTap: () => _launch(
                    'https://maps.google.com/?q=${p['latitude']},${p['longitude']}'),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color:        _C.primary,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.open_in_new, size: 12, color: Colors.white),
                      SizedBox(width: 4),
                      Text('Open Maps',
                          style: TextStyle(
                            fontSize:   11,
                            fontWeight: FontWeight.w600,
                            color:      Colors.white,
                          )),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Map thumbnail
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Container(
              height: 120,
              width:  double.infinity,
              color:  _C.primaryLight,
              child: Image.network(
                'https://maps.googleapis.com/maps/api/staticmap'
                '?center=${p['latitude']},${p['longitude']}'
                '&zoom=15&size=600x200&markers=${p['latitude']},${p['longitude']}',
                fit: BoxFit.cover,
                width: double.infinity,
                errorBuilder: (_, __, ___) => Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.map_rounded,
                          size: 40, color: _C.primary),
                      const SizedBox(height: 8),
                      Text(
                        'Lat: ${(p['latitude'] as num?)?.toStringAsFixed(4)}, '
                        'Lng: ${(p['longitude'] as num?)?.toStringAsFixed(4)}',
                        style: const TextStyle(
                            fontSize: 11, color: _C.text2),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),

          const SizedBox(height: 10),

          Row(
            children: [
              Expanded(
                child: _locInfoChip(Icons.location_city_rounded,
                    p['city']?.toString() ?? '—', 'City'),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _locInfoChip(Icons.near_me_rounded,
                    p['locality']?.toString() ?? '—', 'Locality'),
              ),
            ],
          ),

          if (_notEmpty(p['landmark'])) ...[
            const SizedBox(height: 8),
            _locInfoChip(Icons.place_rounded,
                p['landmark'].toString(), 'Landmark'),
          ],
        ],
      ),
    );
  }

  Widget _locInfoChip(IconData icon, String value, String label) =>
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color:        _C.bg,
          borderRadius: BorderRadius.circular(10),
          border:       Border.all(color: _C.border),
        ),
        child: Row(
          children: [
            Icon(icon, size: 14, color: _C.primary),
            const SizedBox(width: 7),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(value,
                      style: const TextStyle(
                        fontSize:   12,
                        fontWeight: FontWeight.w600,
                        color:      _C.text1,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis),
                  Text(label,
                      style: const TextStyle(
                          fontSize: 10, color: _C.text3)),
                ],
              ),
            ),
          ],
        ),
      );

  // ── Contact Card ───────────────────────────────────────────────────────────
  Widget _buildContactCard(Map<String, dynamic> p) {
    final name     = (p['contactName'] ?? 'Owner').toString();
    final initial  = name.trim().isNotEmpty
        ? name.trim()[0].toUpperCase() : '?';
    final mobile   = p['mobileNo']?.toString() ?? '';
    final whatsapp = p['whatsapp'] == true;

    final rawOwner = p['userId'] ?? p['ownerId'];
    final ownerId  = rawOwner is Map
        ? (rawOwner['id'] as num?)?.toInt()
        : int.tryParse(rawOwner?.toString() ?? '');
    final propId = int.tryParse(p['id']?.toString() ?? '');

    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle('Contact Owner', Icons.person_rounded),
          const SizedBox(height: 14),

          Row(
            children: [
              // Avatar
              Container(
                width: 52, height: 52,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [_C.primary, _C.accent],
                    begin:  Alignment.topLeft,
                    end:    Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Center(
                  child: Text(initial,
                      style: const TextStyle(
                        color:      Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize:   22,
                      )),
                ),
              ),
              const SizedBox(width: 12),

              // Info
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name,
                        style: const TextStyle(
                          fontSize:   15,
                          fontWeight: FontWeight.w700,
                          color:      _C.text1,
                        )),
                    const Row(
                      children: [
                        Text('Verified Owner',
                            style: TextStyle(
                                fontSize: 11, color: _C.text3)),
                        SizedBox(width: 4),
                        Icon(Icons.verified_rounded,
                            color: _C.blue, size: 13),
                      ],
                    ),
                    if (mobile.isNotEmpty)
                      Text(mobile,
                          style: const TextStyle(
                              fontSize: 12, color: _C.text2)),
                  ],
                ),
              ),

              // Chat button
              if (propId != null && ownerId != null)
                GestureDetector(
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => ChatScreen(
                        propertyId: propId,
                        ownerName:  name,
                        ownerId:    ownerId,
                      ),
                    ),
                  ),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                          colors: [_C.primary, _C.accent]),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.chat_bubble_rounded,
                            size: 14, color: Colors.white),
                        SizedBox(width: 5),
                        Text('Chat',
                            style: TextStyle(
                              color:      Colors.white,
                              fontSize:   13,
                              fontWeight: FontWeight.w600,
                            )),
                      ],
                    ),
                  ),
                ),
            ],
          ),

          // WhatsApp
          if (mobile.isNotEmpty && whatsapp) ...[
            const SizedBox(height: 12),
            GestureDetector(
              onTap: () => _launch('https://wa.me/$mobile'),
              child: Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color:        const Color(0xFFE7FDF0),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                      color: const Color(0xFF25D366).withOpacity(0.4)),
                ),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.chat_rounded,
                        color: Color(0xFF25D366), size: 18),
                    SizedBox(width: 8),
                    Text('Message on WhatsApp',
                        style: TextStyle(
                          color:      Color(0xFF128C7E),
                          fontWeight: FontWeight.w700,
                          fontSize:   13,
                        )),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  // ── Listing Info Card ──────────────────────────────────────────────────────
  Widget _buildListingInfoCard(Map<String, dynamic> p) {
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle('Listing Info', Icons.info_outline_rounded),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(child: _listingInfoItem(
                  Icons.tag_rounded, 'ID #${p['id'] ?? '—'}', 'Property ID')),
              const SizedBox(width: 10),
              Expanded(child: _listingInfoItem(
                  Icons.schedule_rounded, _ago(p['createdAt']), 'Posted')),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: _listingInfoItem(
                  Icons.check_circle_outline_rounded,
                  p['isDraft'] == false ? 'Active' : 'Draft', 'Status')),
              const SizedBox(width: 10),
              Expanded(child: _listingInfoItem(
                  Icons.remove_red_eye_outlined,
                  '${p['viewscount'] ?? 0}', 'Total Views')),
            ],
          ),
        ],
      ),
    );
  }

  Widget _listingInfoItem(IconData icon, String value, String label) =>
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color:        _C.bg,
          borderRadius: BorderRadius.circular(10),
          border:       Border.all(color: _C.border),
        ),
        child: Row(
          children: [
            Icon(icon, size: 15, color: _C.primary),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(value,
                      style: const TextStyle(
                        fontSize:   12,
                        fontWeight: FontWeight.w700,
                        color:      _C.text1,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis),
                  Text(label,
                      style: const TextStyle(
                          fontSize: 10, color: _C.text3)),
                ],
              ),
            ),
          ],
        ),
      );

  // ── Bottom Action Bar ──────────────────────────────────────────────────────
  Widget _buildBottomBar(Map<String, dynamic> p) {
    final mobile = p['mobileNo']?.toString() ?? '';

    return Container(
      decoration: BoxDecoration(
        color: _C.card,
        boxShadow: [
          BoxShadow(
            color:      Colors.black.withOpacity(0.10),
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
              // WhatsApp icon button
              if (mobile.isNotEmpty && p['whatsapp'] == true)
                Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: GestureDetector(
                    onTap: () => _launch('https://wa.me/$mobile'),
                    child: Container(
                      width: 48, height: 48,
                      decoration: BoxDecoration(
                        color:        const Color(0xFF25D366),
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: [
                          BoxShadow(
                            color:      const Color(0xFF25D366).withOpacity(0.3),
                            blurRadius: 8,
                            offset:     const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: const Icon(Icons.chat_rounded,
                          color: Colors.white, size: 22),
                    ),
                  ),
                ),

              // Call button
              Expanded(
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    side: const BorderSide(color: _C.primary, width: 1.5),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                  onPressed: mobile.isNotEmpty
                      ? () => _launch('tel:$mobile') : null,
                  icon: const Icon(Icons.phone_rounded,
                      color: _C.primary, size: 18),
                  label: const Text('Call Now',
                      style: TextStyle(
                        color:      _C.primary,
                        fontSize:   14,
                        fontWeight: FontWeight.w700,
                      )),
                ),
              ),
              const SizedBox(width: 10),

              // Schedule Visit button
              Expanded(
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _C.primary,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                    elevation: 0,
                  ),
              onPressed: () {
  // ✅ Get Commercial Property ID
  final commercialId = int.tryParse(p['id']?.toString() ?? '');

  if (commercialId == null) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text("Invalid Commercial Property ID"),
      ),
    );
    return;
  }

  // ✅ Open VisitSchedulerScreen directly
  Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => VisitSchedulerScreen(
        propertyId: commercialId,
        propertyType: "Commercial",
      ),
    ),
  );
},
                  icon: const Icon(Icons.calendar_month_rounded,
                      size: 18, color: Colors.white),
                  label: const Text('Schedule Visit',
                      style: TextStyle(
                        color:      Colors.white,
                        fontSize:   13,
                        fontWeight: FontWeight.w700,
                      )),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ══════════════════════════════ SMALL WIDGETS ═════════════════════════════

  Widget _card({required Widget child}) => Container(
        color:   _C.card,
        padding: const EdgeInsets.all(16),
        child:   child,
      );

  Widget _gap() => Container(height: 8, color: _C.bg);

  Widget _sectionTitle(String title, IconData icon) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color:        _C.primaryLight,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, size: 14, color: _C.primary),
          ),
          const SizedBox(width: 8),
          Text(title,
              style: const TextStyle(
                fontSize:   15,
                fontWeight: FontWeight.w800,
                color:      _C.text1,
              )),
        ],
      );

  Widget _badge(String label, Color bg, Color fg) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(
            color: bg, borderRadius: BorderRadius.circular(20)),
        child: Text(label,
            style: TextStyle(
                fontSize:   11,
                fontWeight: FontWeight.w600,
                color:      fg)),
      );

  Widget _infoChip(IconData icon, String label, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color:        _C.bg,
          borderRadius: BorderRadius.circular(8),
          border:       Border.all(color: _C.border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 13, color: color),
            const SizedBox(width: 5),
            Text(label,
                style: TextStyle(
                    fontSize:   12,
                    color:      color,
                    fontWeight: FontWeight.w500)),
          ],
        ),
      );

  Widget _circleBtn(
    IconData icon,
    VoidCallback onTap, {
    Color color = Colors.white,
  }) =>
      GestureDetector(
        onTap: onTap,
        child: Container(
          width: 36, height: 36,
          decoration: BoxDecoration(
              color: Colors.black.withOpacity(0.35),
              shape: BoxShape.circle),
          child: Icon(icon, color: color, size: 18),
        ),
      );

  Widget _imgBadge(String label, IconData icon) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
            color: Colors.black54, borderRadius: BorderRadius.circular(20)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, color: Colors.white, size: 11),
            const SizedBox(width: 4),
            Text(label,
                style: const TextStyle(
                    color:      Colors.white,
                    fontSize:   10,
                    fontWeight: FontWeight.w500)),
          ],
        ),
      );

  Widget _noImgPlaceholder(double h) => Container(
        height: h,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [_C.primary, _C.primaryMid],
            begin:  Alignment.topLeft,
            end:    Alignment.bottomRight,
          ),
        ),
        child: const Center(
          child: Icon(Icons.business_rounded,
              size: 64, color: Colors.white24),
        ),
      );

  // ── Skeleton ────────────────────────────────────────────────────────────────
  Widget _buildSkeleton() => Scaffold(
        backgroundColor: _C.bg,
        body: SingleChildScrollView(
          child: Column(
            children: [
              _shim(double.infinity, 300),
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _shim(200, 22),
                    const SizedBox(height: 8),
                    _shim(160, 14),
                    const SizedBox(height: 20),
                    _shim(double.infinity, 70),
                    const SizedBox(height: 16),
                    _shim(double.infinity, 110),
                    const SizedBox(height: 16),
                    _shim(double.infinity, 140),
                  ],
                ),
              ),
            ],
          ),
        ),
      );

  Widget _shim(double w, double h) => Container(
        width:  w,
        height: h,
        margin: const EdgeInsets.only(bottom: 6),
        decoration: BoxDecoration(
          color:        const Color(0xFFE8ECF0),
          borderRadius: BorderRadius.circular(10),
        ),
      );

  // ── Error ──────────────────────────────────────────────────────────────────
  Widget _buildError() => Scaffold(
        backgroundColor: _C.bg,
        appBar: AppBar(
          backgroundColor: _C.primary,
          automaticallyImplyLeading: false,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back, color: Colors.white),
            onPressed: () => Navigator.pop(context),
          ),
          title: const Text('Commercial Property',
              style: TextStyle(color: Colors.white)),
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
                      color: _C.primaryLight, shape: BoxShape.circle),
                  child: const Icon(Icons.error_outline_rounded,
                      color: _C.primary, size: 40),
                ),
                const SizedBox(height: 16),
                const Text('Something went wrong',
                    style: TextStyle(
                        fontSize:   18,
                        fontWeight: FontWeight.w700,
                        color:      _C.text1)),
                const SizedBox(height: 8),
                Text(_error!,
                    textAlign: TextAlign.center,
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
                            borderRadius: BorderRadius.circular(10)),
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