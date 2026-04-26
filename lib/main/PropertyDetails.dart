import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:rentit/main/chatscreen.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:rentit/feature/like/provider/like_provider.dart';

// ─── Theme ────────────────────────────────────────────────────────────────────

class _C {
  static const primary = Color(0xFF0A7C66);
  static const primaryDark = Color(0xFF085F4E);
  static const primaryLight = Color(0xFFE8F7F3);
  static const accent = Color(0xFF00C896);
  static const bg = Color(0xFFF4F6F9);
  static const card = Color(0xFFFFFFFF);
  static const text1 = Color(0xFF0D1B2A);
  static const text2 = Color(0xFF4A5568);
  static const text3 = Color(0xFF9AA5B4);
  static const border = Color(0xFFEDF0F4);
  static const gold = Color(0xFFF59E0B);
  static const red = Color(0xFFEF4444);
  static const blue = Color(0xFF3B82F6);
  static const orange = Color(0xFFF97316);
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
  bool _amenExpanded = false;
  bool _isLiked = false;
  bool _likeLoading = false;

  // Similar & recently viewed lists from API
  List<Map<String, dynamic>> _similarProps = [];
  List<Map<String, dynamic>> _recentProps = [];
  bool _similarLoading = false;
  bool _recentLoading = false;

  late PageController _imgCtrl;
  late AnimationController _fadeCtrl;
  late Animation<double> _fadeAnim;

  static const _base = "https://rentit-vp5s.onrender.com";

  @override
  void initState() {
    super.initState();
    _imgCtrl = PageController();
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

  // Sync like state safely — only call after mount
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
      _isLiked = !_isLiked; // Optimistic update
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
      // Revert optimistic update on error
      if (mounted) setState(() => _isLiked = !_isLiked);
    } finally {
      if (mounted) setState(() => _likeLoading = false);
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString("token");
      final headers = {"Authorization": "Bearer $token"};

      final res = await http.get(
        Uri.parse("$_base/property/${widget.propertyId}"),
        headers: headers,
      );

      if (!mounted) return;

      if (res.statusCode == 200) {
        final prop = jsonDecode(res.body) as Map<String, dynamic>;
        setState(() {
          _prop = prop;
          _loading = false;
        });
        _fadeCtrl.forward();
        _syncLike();

        // Load similar and recently viewed after main data is ready
        _loadSimilar(prop, headers);
        _loadRecentlyViewed(headers);
      } else {
        setState(() {
          _error = "Server error ${res.statusCode}";
          _loading = false;
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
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
      final type = prop['propertyType'] ?? '';
      final res = await http.get(
        Uri.parse(
          "$_base/property?city=${Uri.encodeComponent(city)}&propertyType=${Uri.encodeComponent(type)}&limit=6",
        ),
        headers: headers,
      );
      if (!mounted) return;
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        final List<dynamic> list = data is List
            ? data
            : (data['properties'] ?? data['data'] ?? []);
        // Exclude the current property from similar list
        final filtered = list
            .whereType<Map<String, dynamic>>()
            .where(
              (p) =>
                  (p['id']?.toString() ?? '') != widget.propertyId.toString(),
            )
            .take(6)
            .toList();
        if (mounted) setState(() => _similarProps = filtered);
      }
    } catch (_) {
      // Fail silently — similar props are non-critical
    } finally {
      if (mounted) setState(() => _similarLoading = false);
    }
  }

  Future<void> _loadRecentlyViewed(Map<String, String> headers) async {
    if (!mounted) return;
    setState(() => _recentLoading = true);
    try {
      final res = await http.get(
        Uri.parse("$_base/property/recently-viewed"),
        headers: headers,
      );
      if (!mounted) return;
      if (res.statusCode == 200) {
        final data = jsonDecode(res.body);
        final List<dynamic> list = data is List
            ? data
            : (data['properties'] ?? data['data'] ?? []);
        final filtered = list
            .whereType<Map<String, dynamic>>()
            .where(
              (p) =>
                  (p['id']?.toString() ?? '') != widget.propertyId.toString(),
            )
            .take(6)
            .toList();
        if (mounted) setState(() => _recentProps = filtered);
      }
    } catch (_) {
      // Fail silently
    } finally {
      if (mounted) setState(() => _recentLoading = false);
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
      if (count == 2 && i != 0) {
        buf.write(',');
        count = 0;
      }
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
      } catch (_) {
        return [v];
      }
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
      } catch (_) {
        return v;
      }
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
    } catch (_) {
      return "Recently";
    }
  }

  String _fmtDate(dynamic v) {
    try {
      final d = DateTime.parse(v.toString());
      const m = [
        'Jan',
        'Feb',
        'Mar',
        'Apr',
        'May',
        'Jun',
        'Jul',
        'Aug',
        'Sep',
        'Oct',
        'Nov',
        'Dec',
      ];
      return "${d.day} ${m[d.month - 1]} ${d.year}";
    } catch (_) {
      return v.toString();
    }
  }

  Future<void> _launch(String url) async {
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) await launchUrl(uri);
  }

  bool get _isPG {
    final p = _prop!;
    final t = (p['propertyType'] ?? '').toString().toLowerCase();
    final t2 = (p['propertyType2'] ?? '').toString().toLowerCase();
    return t.contains('pg') ||
        t2.contains('pg') ||
        t.contains('hostel') ||
        t2.contains('hostel');
  }

  List<Map<String, dynamic>> _rooms() {
    final p = _prop!;
    final rooms = <Map<String, dynamic>>[];

    final raw = p['roomType'];
    if (raw != null) {
      for (final item in _list(raw)) {
        if (item is Map) {
          rooms.add({
            'name':
                item['type']?.toString() ?? item['name']?.toString() ?? 'Room',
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

  List<_AmenItem> _pgAmenities() {
    final p = _prop!;
    final items = <_AmenItem>[];

    void add(bool condition, IconData icon, String label, {Color? color}) {
      if (condition) items.add(_AmenItem(icon, label, color ?? _C.primary));
    }

    final pgAmenText = _text(p['pgAmenities']).toLowerCase();

    add(
      p['wifi'] == true || pgAmenText.contains('wifi'),
      Icons.wifi_rounded,
      "WiFi",
    );
    add(
      p['powerBackup'] == true,
      Icons.bolt_rounded,
      "Power Backup",
      color: _C.gold,
    );
    add(p['mess'] == true, Icons.restaurant_rounded, "Mess", color: _C.orange);
    add(p['commonTV'] == true, Icons.tv_rounded, "Common TV");
    add(
      p['gatedCommunity'] == true,
      Icons.home_work_rounded,
      "Gated",
      color: _C.blue,
    );
    add(
      p['gateSecurity'] == true,
      Icons.security_rounded,
      "Security",
      color: _C.blue,
    );
    add(
      p['petAllowed'] == true,
      Icons.pets_rounded,
      "Pets OK",
      color: _C.orange,
    );
    add(
      p['nonVegAllowed'] == true,
      Icons.restaurant_menu_rounded,
      "Non-Veg OK",
    );
    add(p['warden'] != null, Icons.shield_rounded, "Warden", color: _C.blue);
    add(p['laundry'] != null, Icons.local_laundry_service_rounded, "Laundry");
    add(
      p['roomCleaning'] != null,
      Icons.cleaning_services_rounded,
      "Housekeeping",
    );
    add(
      p['waterSupply'] != null,
      Icons.water_drop_rounded,
      "Water Supply",
      color: _C.blue,
    );
    add(p['lift'] != null, Icons.elevator_rounded, "Lift");
    add(p['parking'] != null, Icons.local_parking_rounded, "Parking");

    final existingLabels = items.map((i) => i.label.toLowerCase()).toSet();
    for (final a in _list(p['pgAmenities']).take(8)) {
      final name = a.toString().toLowerCase();
      if (existingLabels.contains(name)) continue;
      existingLabels.add(name);
      IconData icon = Icons.check_circle_outline_rounded;
      Color color = _C.primary;
      if (name.contains('gym')) icon = Icons.fitness_center_rounded;
      if (name.contains('pool')) {
        icon = Icons.pool_rounded;
        color = _C.blue;
      }
      if (name.contains('park')) {
        icon = Icons.park_rounded;
        color = Colors.green;
      }
      if (name.contains('cctv')) icon = Icons.videocam_rounded;
      if (name.contains('ac')) {
        icon = Icons.ac_unit_rounded;
        color = _C.blue;
      }
      items.add(_AmenItem(icon, a.toString(), color));
    }

    return items;
  }

  // ── Build ──────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    // Listen for like state changes from other screens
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
    final address = [
      p['street'],
      p['locality'],
      p['landmark'],
      p['city'],
      p['pincode'],
    ].where((e) => e != null && e.toString().trim().isNotEmpty).join(", ");
    final rooms = _isPG ? _rooms() : <Map<String, dynamic>>[];
    final amenItems = _pgAmenities();

    return Scaffold(
      backgroundColor: _C.bg,
      extendBodyBehindAppBar: true,
      body: FadeTransition(
        opacity: _fadeAnim,
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            // ── SLIVER APP BAR ──────────────────────────────────────────────
            SliverAppBar(
              expandedHeight: 300,
              pinned: true,
              stretch: true,
              backgroundColor: _C.primaryDark,
              systemOverlayStyle: SystemUiOverlayStyle.light,
              automaticallyImplyLeading: false,
              leading: Padding(
                padding: const EdgeInsets.all(8),
                child: _circleBtn(
                  Icons.arrow_back_ios_new_rounded,
                  () => Navigator.pop(context),
                ),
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
                    // TODO: Implement share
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
                  // ── TITLE CARD ────────────────────────────────────────────
                  _buildTitleCard(p, address, rooms),

                  _gap(),

                  // ── DESCRIPTION ──────────────────────────────────────────
                  if ((p['propertyDescription'] ?? p['description']) != null)
                    _buildDescCard(p),

                  if ((p['propertyDescription'] ?? p['description']) != null)
                    _gap(),

                  // ── ROOM TYPES (PG) ───────────────────────────────────────
                  if (_isPG && rooms.isNotEmpty) _buildRoomsCard(rooms),

                  if (_isPG && rooms.isNotEmpty) _gap(),

                  // ── OVERVIEW ─────────────────────────────────────────────
                  _buildOverviewCard(p),

                  _gap(),

                  // ── AMENITIES ─────────────────────────────────────────────
                  if (amenItems.isNotEmpty) _buildAmenitiesCard(amenItems),

                  if (amenItems.isNotEmpty) _gap(),

                  // ── RULES & REGULATIONS ────────────────────────────────────
                  if (p['rulesAndRegulation'] != null ||
                      _list(p['restrictions']).isNotEmpty)
                    _buildRulesCard(p),

                  if (p['rulesAndRegulation'] != null ||
                      _list(p['restrictions']).isNotEmpty)
                    _gap(),

                  // ── PREFERRED GUESTS ──────────────────────────────────────
                  if (_list(p['preferredGuests']).isNotEmpty ||
                      _list(p['preferredTenant']).isNotEmpty)
                    _buildPreferredCard(p),

                  if (_list(p['preferredGuests']).isNotEmpty ||
                      _list(p['preferredTenant']).isNotEmpty)
                    _gap(),

                  // ── CONTACT ────────────────────────────────────────────────
                  _buildContactCard(p),

                  _gap(),

                  // ── NEARBY ────────────────────────────────────────────────
                  _buildNearbyCard(p),

                  _gap(),

                  // ── SIMILAR PROPERTIES ────────────────────────────────────
                  _buildSimilarSection(p),

                  _gap(),

                  // ── RECENTLY VIEWED ───────────────────────────────────────
                  if (_recentProps.isNotEmpty) _buildRecentSection(),

                  if (_recentProps.isNotEmpty) _gap(),

                  const SizedBox(height: 110),
                ],
              ),
            ),
          ],
        ),
      ),

      // ── STICKY BOTTOM BAR ──────────────────────────────────────────────────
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
          bottom: 0,
          left: 0,
          right: 0,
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
          bottom: 14,
          left: 14,
          right: 14,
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
                  "${_activeImg + 1}/${images.length}",
                  Icons.photo_library_rounded,
                ),
              ],
            ],
          ),
        ),

        // Tap-zone navigation
        if (images.length > 1) ...[
          Positioned(
            left: 0,
            top: 60,
            bottom: 60,
            width: 55,
            child: GestureDetector(
              onTap: () {
                final prev = (_activeImg - 1 + images.length) % images.length;
                _imgCtrl.animateToPage(
                  prev,
                  duration: const Duration(milliseconds: 280),
                  curve: Curves.easeInOut,
                );
              },
              child: Container(color: Colors.transparent),
            ),
          ),
          Positioned(
            right: 0,
            top: 60,
            bottom: 60,
            width: 55,
            child: GestureDetector(
              onTap: () {
                final next = (_activeImg + 1) % images.length;
                _imgCtrl.animateToPage(
                  next,
                  duration: const Duration(milliseconds: 280),
                  curve: Curves.easeInOut,
                );
              },
              child: Container(color: Colors.transparent),
            ),
          ),
        ],
      ],
    );
  }

  // ── Title card ─────────────────────────────────────────────────────────────

  Widget _buildTitleCard(
    Map<String, dynamic> p,
    String address,
    List<Map<String, dynamic>> rooms,
  ) {
    final name =
        p['propertyName'] ??
        p['propertyType2'] ??
        p['propertyType'] ??
        "Property";
    final gender = (p['gender'] ?? '').toString();
    final foodType = _text(p['foodType']);
    final isVerified = p['isDraft'] == false;

    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Badge row
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              if (isVerified) _badge("✓ Verified", _C.primaryLight, _C.primary),
              if (gender.isNotEmpty)
                _badge(
                  gender.toLowerCase() == 'boys'
                      ? '♂ Boys Only'
                      : gender.toLowerCase() == 'girls'
                      ? '♀ Girls Only'
                      : '⚥ Co-ed',
                  gender.toLowerCase() == 'girls'
                      ? const Color(0xFFFCE7F3)
                      : const Color(0xFFEFF6FF),
                  gender.toLowerCase() == 'girls'
                      ? const Color(0xFFEC4899)
                      : _C.blue,
                ),
              if (foodType.isNotEmpty)
                _badge("🍽 Meals Incl.", const Color(0xFFFFF7ED), _C.orange),
            ],
          ),
          const SizedBox(height: 10),

          Text(
            name.toString(),
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: _C.text1,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 6),

          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.location_on_rounded,
                size: 14,
                color: _C.primary,
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  address.isNotEmpty ? address : (p['city']?.toString() ?? ""),
                  style: const TextStyle(
                    fontSize: 12,
                    color: _C.text2,
                    height: 1.4,
                  ),
                ),
              ),
              if (p['latitude'] != null && p['longitude'] != null)
                GestureDetector(
                  onTap: () => _launch(
                    "https://maps.google.com/?q=${p['latitude']},${p['longitude']}",
                  ),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: _C.primaryLight,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.map_rounded, size: 11, color: _C.primary),
                        SizedBox(width: 3),
                        Text(
                          "Map",
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: _C.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),

          const SizedBox(height: 14),
          const Divider(color: _C.border, height: 1),
          const SizedBox(height: 14),

          if (_isPG && rooms.isNotEmpty)
            _buildRoomPricePills(rooms)
          else
            _buildSinglePrice(p),
        ],
      ),
    );
  }

  Widget _buildRoomPricePills(List<Map<String, dynamic>> rooms) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          "ROOM PRICING",
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: _C.text3,
            letterSpacing: 0.5,
          ),
        ),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: rooms.map((room) {
              return Container(
                margin: const EdgeInsets.only(right: 10),
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
                decoration: BoxDecoration(
                  color: _C.primaryLight,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: _C.primary.withOpacity(0.2)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.bed_rounded,
                          size: 13,
                          color: _C.primary,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          room['name'].toString(),
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: _C.text2,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      room['rent'] != null ? "${_fmt(room['rent'])}/mo" : "—",
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: _C.primary,
                      ),
                    ),
                    if (room['deposit'] != null)
                      Text(
                        "Dep: ${_fmt(room['deposit'])}",
                        style: const TextStyle(fontSize: 10, color: _C.text3),
                      ),
                    if (room['availability'] != null)
                      Container(
                        margin: const EdgeInsets.only(top: 4),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.green.shade50,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          "${room['availability']} slots",
                          style: TextStyle(
                            fontSize: 9,
                            color: Colors.green.shade700,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                  ],
                ),
              );
            }).toList(),
          ),
        ),
      ],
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
              const Text(
                "/month",
                style: TextStyle(fontSize: 12, color: _C.text3),
              ),
          ],
        ),
        const Spacer(),
        if (p['deposit'] != null)
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              const Text(
                "Deposit",
                style: TextStyle(fontSize: 10, color: _C.text3),
              ),
              Text(
                _fmt(p['deposit']),
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: _C.text2,
                ),
              ),
            ],
          ),
      ],
    );
  }

  // ── Description card ────────────────────────────────────────────────────────

  Widget _buildDescCard(Map<String, dynamic> p) {
    final desc = (p['propertyDescription'] ?? p['description'] ?? "")
        .toString();
    final long = desc.length > 150;
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle("Description", Icons.description_rounded),
          const SizedBox(height: 10),
          Text(
            desc.isEmpty ? "No description provided." : desc,
            style: const TextStyle(
              fontSize: 13.5,
              color: _C.text2,
              height: 1.65,
            ),
            maxLines: _descExpanded ? null : 3,
            overflow: _descExpanded
                ? TextOverflow.visible
                : TextOverflow.ellipsis,
          ),
          if (long) ...[
            const SizedBox(height: 8),
            GestureDetector(
              onTap: () => setState(() => _descExpanded = !_descExpanded),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    _descExpanded ? "Show less" : "Read more",
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: _C.primary,
                    ),
                  ),
                  const SizedBox(width: 3),
                  Icon(
                    _descExpanded
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    size: 16,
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

  // ── Room type detail cards ─────────────────────────────────────────────────

  Widget _buildRoomsCard(List<Map<String, dynamic>> rooms) {
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle("Room Details", Icons.bed_rounded),
          const SizedBox(height: 12),
          ...rooms.map((room) => _roomDetailTile(room)),
        ],
      ),
    );
  }

  Widget _roomDetailTile(Map<String, dynamic> room) {
    final amenities = _list(room['amenities']);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: _C.bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _C.border),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: _C.primaryLight,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.bed_rounded,
                    color: _C.primary,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        room['name'].toString(),
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: _C.text1,
                        ),
                      ),
                      if (room['availability'] != null)
                        Text(
                          "${room['availability']} bed${((room['availability'] as num?)?.toInt() ?? 0) > 1 ? 's' : ''} available",
                          style: const TextStyle(fontSize: 11, color: _C.text3),
                        ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      room['rent'] != null ? _fmt(room['rent']) : "—",
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: _C.primary,
                      ),
                    ),
                    const Text(
                      "/month",
                      style: TextStyle(fontSize: 10, color: _C.text3),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (room['deposit'] != null)
            Container(
              margin: const EdgeInsets.fromLTRB(14, 0, 14, 10),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF7ED),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: const Color(0xFFFED7AA)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.account_balance_wallet_rounded,
                    size: 13,
                    color: _C.orange,
                  ),
                  const SizedBox(width: 5),
                  Text(
                    "Security deposit: ${_fmt(room['deposit'])}",
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: _C.orange,
                    ),
                  ),
                ],
              ),
            ),
          if (amenities.isNotEmpty) ...[
            const Divider(color: _C.border, height: 1),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceAround,
                children: _roomAmenIcons(amenities)
                    .map(
                      (a) => Column(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: _C.bg,
                              border: Border.all(color: _C.border),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(a.icon, size: 18, color: a.color),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            a.label,
                            style: const TextStyle(
                              fontSize: 9.5,
                              color: _C.text3,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    )
                    .toList(),
              ),
            ),
          ],
        ],
      ),
    );
  }

  List<_AmenItem> _roomAmenIcons(List amenities) {
    if (amenities.isEmpty) {
      return [
        _AmenItem(Icons.door_sliding_rounded, "Cupboard", _C.text2),
        _AmenItem(Icons.ac_unit_rounded, "AC", _C.blue),
        _AmenItem(Icons.bathtub_rounded, "Bathroom", _C.text2),
        _AmenItem(Icons.bed_rounded, "Bedding", _C.text2),
        _AmenItem(Icons.wifi_rounded, "WiFi", _C.primary),
      ];
    }
    return amenities.take(5).map((a) {
      final name = a.toString().toLowerCase();
      IconData icon = Icons.check_circle_outline_rounded;
      Color color = _C.text2;
      if (name.contains('ac') || name.contains('air')) {
        icon = Icons.ac_unit_rounded;
        color = _C.blue;
      }
      if (name.contains('wifi')) {
        icon = Icons.wifi_rounded;
        color = _C.primary;
      }
      if (name.contains('tv')) icon = Icons.tv_rounded;
      if (name.contains('bed')) icon = Icons.bed_rounded;
      if (name.contains('bath')) icon = Icons.bathtub_rounded;
      if (name.contains('wardrobe') || name.contains('cup')) {
        icon = Icons.door_sliding_rounded;
      }
      if (name.contains('fridge')) icon = Icons.kitchen_rounded;
      return _AmenItem(icon, a.toString(), color);
    }).toList();
  }

  // ── Overview card ──────────────────────────────────────────────────────────

  Widget _buildOverviewCard(Map<String, dynamic> p) {
    // Helper returns null if value is missing/empty so we can filter cleanly
    _OverviewItem? tryAdd(IconData icon, String? val, String lbl) {
      if (val == null || val.trim().isEmpty || val == "—") return null;
      return _OverviewItem(icon, val, lbl);
    }

    final String? parkingVal = _text(p['parking']).isNotEmpty
        ? _text(p['parking'])
        : null;
    final String? foodVal = p['foodIncluded'] == true
        ? (_text(p['foodType']).isNotEmpty ? _text(p['foodType']) : "Included")
        : null;

    final items = <_OverviewItem>[
      if (p['noticePeriod'] != null)
        ...[
          tryAdd(
            Icons.calendar_today_rounded,
            "${p['noticePeriod']} Days",
            "Notice Period",
          ),
        ].whereType<_OverviewItem>(),
      if (p['availableFrom'] != null)
        ...[
          tryAdd(
            Icons.event_rounded,
            _fmtDate(p['availableFrom']),
            "Available From",
          ),
        ].whereType<_OverviewItem>(),
      if (p['floor'] != null)
        ...[
          tryAdd(
            Icons.layers_rounded,
            "${p['floor']}${p['totalFloor'] != null ? ' / ${p['totalFloor']}' : ''}",
            "Floor",
          ),
        ].whereType<_OverviewItem>(),
      ...[
        tryAdd(Icons.local_parking_rounded, parkingVal, "Parking"),
      ].whereType<_OverviewItem>(),
      if (p['gender'] != null)
        ...[
          tryAdd(
            Icons.person_outline_rounded,
            p['gender'].toString(),
            "Gender",
          ),
        ].whereType<_OverviewItem>(),
      if (p['occupancy'] != null)
        ...[
          tryAdd(Icons.vpn_key_rounded, p['occupancy'].toString(), "Occupancy"),
        ].whereType<_OverviewItem>(),
      if (p['builtUpArea'] != null)
        ...[
          tryAdd(
            Icons.square_foot_rounded,
            "${p['builtUpArea']} sq.ft",
            "Built-up",
          ),
        ].whereType<_OverviewItem>(),
      if (p['facing'] != null)
        ...[
          tryAdd(Icons.explore_rounded, p['facing'].toString(), "Facing"),
        ].whereType<_OverviewItem>(),
      if (p['propertyAge'] != null)
        ...[
          tryAdd(
            Icons.home_rounded,
            p['propertyAge'].toString(),
            "Property Age",
          ),
        ].whereType<_OverviewItem>(),
      ...[
        tryAdd(Icons.restaurant_rounded, foodVal, "Food"),
      ].whereType<_OverviewItem>(),
      if (p['gateClosingTime'] != null)
        ...[
          tryAdd(
            Icons.access_time_rounded,
            _text(p['gateClosingTime']),
            "Gate Closing",
          ),
        ].whereType<_OverviewItem>(),
    ];

    if (items.isEmpty) return const SizedBox.shrink();

    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle("Overview", Icons.grid_view_rounded),
          const SizedBox(height: 12),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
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
                  border: Border.all(color: _C.border),
                ),
                child: Row(
                  children: [
                    Icon(item.icon, size: 16, color: _C.primary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            item.value,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: _C.text1,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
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
          _sectionTitle("Amenities", Icons.star_rounded),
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
                    width: 48,
                    height: 48,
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
                      fontSize: 10,
                      color: _C.text2,
                      fontWeight: FontWeight.w500,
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
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: _C.primaryLight,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    _amenExpanded
                        ? "Show less"
                        : "+ ${items.length - 8} more amenities",
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: _C.primary,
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

  // ── Rules card ─────────────────────────────────────────────────────────────

  Widget _buildRulesCard(Map<String, dynamic> p) {
    final rules = p['rulesAndRegulation']?.toString() ?? "";
    final restrictions = _list(p['restrictions']);
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: () => setState(() => _rulesExpanded = !_rulesExpanded),
            borderRadius: BorderRadius.circular(8),
            child: Row(
              children: [
                _sectionTitle("Rules & Regulations", Icons.gavel_rounded),
                const Spacer(),
                Icon(
                  _rulesExpanded
                      ? Icons.keyboard_arrow_up_rounded
                      : Icons.keyboard_arrow_down_rounded,
                  color: _C.text3,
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
                        padding: EdgeInsets.only(top: 6),
                        child: Icon(Icons.circle, size: 6, color: _C.primary),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          r.toString(),
                          style: const TextStyle(
                            fontSize: 13,
                            color: _C.text2,
                            height: 1.5,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            if (rules.isNotEmpty)
              Text(
                rules,
                style: const TextStyle(
                  fontSize: 13,
                  color: _C.text2,
                  height: 1.6,
                ),
              ),
          ],
        ],
      ),
    );
  }

  // ── Preferred guests card ──────────────────────────────────────────────────

  Widget _buildPreferredCard(Map<String, dynamic> p) {
    final guests = _list(p['preferredGuests'] ?? p['preferredTenant']);
    if (guests.isEmpty) return const SizedBox.shrink();
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle("Preferred Tenants", Icons.people_alt_rounded),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: guests
                .map(
                  (g) => Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: _C.primaryLight,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: _C.primary.withOpacity(0.2)),
                    ),
                    child: Text(
                      g.toString(),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: _C.primary,
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
        ],
      ),
    );
  }

  // ── Contact card ───────────────────────────────────────────────────────────

  Widget _buildContactCard(Map<String, dynamic> p) {
    final name = (p['contactName'] ?? p['ownerName'] ?? "Owner").toString();
    final initial = name.trim().isNotEmpty ? name.trim()[0].toUpperCase() : "?";

    final rawOwner = p['userId'] ?? p['ownerId'];
    final ownerId = rawOwner is Map
        ? (rawOwner['id'] as num?)?.toInt()
        : int.tryParse(rawOwner?.toString() ?? '');

    debugPrint(
      'ownerId raw value: ${p['userId']} | ${p['ownerId']} | parsed: $ownerId',
    );

    return _card(
      child: Row(
        children: [
          Container(
            width: 50,
            height: 50,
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
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  fontSize: 20,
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
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: _C.text1,
                  ),
                ),
                Row(
                  children: [
                    const Text(
                      "Verified Owner",
                      style: TextStyle(fontSize: 11, color: _C.text3),
                    ),
                    const SizedBox(width: 4),
                    const Icon(
                      Icons.verified_rounded,
                      color: _C.blue,
                      size: 13,
                    ),
                  ],
                ),
              ],
            ),
          ),
          GestureDetector(
            onTap: () {
              final propertyId = int.tryParse(p['id']?.toString() ?? '');

              if (propertyId == null || ownerId == null) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text("Chat unavailable for this property"),
                  ),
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
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: const Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.chat_bubble_rounded,
                    size: 14,
                    color: Colors.white,
                  ),
                  SizedBox(width: 5),
                  Text(
                    "Chat",
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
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

  // ── Nearby card ────────────────────────────────────────────────────────────

  Widget _buildNearbyCard(Map<String, dynamic> p) {
    final city = p['city']?.toString() ?? '';
    final nearbyRaw = _list(p['nearbyPlaces'] ?? p['nearby']);

    // If API returns nearby places, use them; otherwise show generic placeholders
    final List<_NearbyItem> items = nearbyRaw.isNotEmpty
        ? nearbyRaw
              .map((n) {
                final name = (n is Map ? n['name'] : n).toString();
                final dist = n is Map ? (n['distance']?.toString() ?? '') : '';
                return _NearbyItem(
                  Icons.place_rounded,
                  _C.primary,
                  name,
                  dist.isNotEmpty ? dist : "Nearby",
                );
              })
              .take(5)
              .toList()
        : [
            _NearbyItem(
              Icons.restaurant_rounded,
              _C.orange,
              "Restaurants",
              "Nearby",
            ),
            _NearbyItem(
              Icons.directions_bus_rounded,
              _C.blue,
              "Bus Stand",
              city.isNotEmpty ? city : "Nearby",
            ),
            _NearbyItem(
              Icons.local_hospital_rounded,
              _C.red,
              "Hospital",
              "Nearby",
            ),
            _NearbyItem(
              Icons.school_rounded,
              Colors.purple,
              "School / College",
              "Nearby",
            ),
            _NearbyItem(
              Icons.shopping_bag_rounded,
              _C.primary,
              "Market",
              "Nearby",
            ),
          ];

    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionTitle("Nearby", Icons.near_me_rounded),
          const SizedBox(height: 10),
          ...items.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: item.color.withOpacity(0.1),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(item.icon, color: item.color, size: 18),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      item.label,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: _C.text1,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: _C.bg,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: _C.border),
                    ),
                    child: Text(
                      item.sub,
                      style: const TextStyle(fontSize: 10, color: _C.text3),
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

  // ── Similar properties ─────────────────────────────────────────────────────

  Widget _buildSimilarSection(Map<String, dynamic> p) {
    if (_similarLoading && _similarProps.isEmpty) {
      return Container(
        color: _C.card,
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _sectionTitle("Similar Properties", Icons.apartment_rounded),
            const SizedBox(height: 12),
            SizedBox(
              height: 200,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                itemCount: 3,
                itemBuilder: (_, __) => Container(
                  width: 155,
                  margin: const EdgeInsets.only(right: 12),
                  decoration: BoxDecoration(
                    color: _C.bg,
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    if (_similarProps.isEmpty) return const SizedBox.shrink();

    return Container(
      color: _C.card,
      padding: const EdgeInsets.fromLTRB(16, 16, 0, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Row(
              children: [
                _sectionTitle("Similar Properties", Icons.apartment_rounded),
                const Spacer(),
                GestureDetector(
                  onTap: () {
                    // TODO: Navigate to filtered list
                  },
                  child: const Text(
                    "View all",
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: _C.primary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 210,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              itemCount: _similarProps.length,
              itemBuilder: (_, i) => _similarCard(_similarProps[i]),
            ),
          ),
        ],
      ),
    );
  }

  Widget _similarCard(Map<String, dynamic> prop) {
    final images = _list(prop['images']);
    final name =
        (prop['propertyName'] ??
                prop['propertyType2'] ??
                prop['propertyType'] ??
                "Property")
            .toString();
    final city = prop['city']?.toString() ?? "";
    final rent = prop['rent'];
    final id = int.tryParse(prop['id']?.toString() ?? '');

    return GestureDetector(
      onTap: id != null
          ? () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => PropertyDetailScreen(propertyId: id),
              ),
            )
          : null,
      child: Container(
        width: 155,
        margin: const EdgeInsets.only(right: 12),
        decoration: BoxDecoration(
          color: _C.card,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: _C.border),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.04),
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
                top: Radius.circular(12),
              ),
              child: SizedBox(
                height: 95,
                child: images.isNotEmpty
                    ? Image.network(
                        images.first.toString(),
                        fit: BoxFit.cover,
                        width: double.infinity,
                        errorBuilder: (_, __, ___) => _similarPlaceholder(),
                      )
                    : _similarPlaceholder(),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: _C.text1,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    city,
                    style: const TextStyle(fontSize: 10, color: _C.text3),
                  ),
                  if (rent != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      "${_fmt(rent)}/mo",
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: _C.primary,
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: GestureDetector(
                          onTap: () {
                            // TODO: open WhatsApp or chat
                          },
                          child: Container(
                            height: 28,
                            decoration: BoxDecoration(
                              color: const Color(0xFF25D366),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: const Center(
                              child: Text(
                                "Chat",
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 5),
                      Expanded(
                        child: GestureDetector(
                          onTap: id != null
                              ? () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) =>
                                        PropertyDetailScreen(propertyId: id),
                                  ),
                                )
                              : null,
                          child: Container(
                            height: 28,
                            decoration: BoxDecoration(
                              color: _C.primary,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: const Center(
                              child: Text(
                                "View",
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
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

  Widget _similarPlaceholder() {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            _C.primary.withOpacity(0.3),
            _C.primaryDark.withOpacity(0.5),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: const Center(
        child: Icon(Icons.apartment_rounded, color: Colors.white54, size: 40),
      ),
    );
  }

  // ── Recently viewed ────────────────────────────────────────────────────────

  Widget _buildRecentSection() {
    return Container(
      color: _C.card,
      padding: const EdgeInsets.fromLTRB(16, 16, 0, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Row(
              children: [
                _sectionTitle("Recently Viewed", Icons.history_rounded),
                const Spacer(),
                GestureDetector(
                  onTap: () {
                    // TODO: navigate to history screen
                  },
                  child: const Text(
                    "View all",
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: _C.primary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 160,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              itemCount: _recentProps.length,
              itemBuilder: (_, i) => _recentCard(_recentProps[i]),
            ),
          ),
        ],
      ),
    );
  }

  Widget _recentCard(Map<String, dynamic> prop) {
    final images = _list(prop['images']);
    final rent = prop['rent'];
    final type = (prop['propertyType2'] ?? prop['propertyType'] ?? "Property")
        .toString();
    final id = int.tryParse(prop['id']?.toString() ?? '');

    return GestureDetector(
      onTap: id != null
          ? () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => PropertyDetailScreen(propertyId: id),
              ),
            )
          : null,
      child: Container(
        width: 140,
        margin: const EdgeInsets.only(right: 12),
        decoration: BoxDecoration(
          color: _C.card,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: _C.border),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.04),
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
                top: Radius.circular(12),
              ),
              child: SizedBox(
                height: 70,
                width: double.infinity,
                child: images.isNotEmpty
                    ? Image.network(
                        images.first.toString(),
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => _recentPlaceholder(),
                      )
                    : _recentPlaceholder(),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    rent != null ? "${_fmt(rent)}/mo" : "—",
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color: _C.primary,
                    ),
                  ),
                  Text(
                    type,
                    style: const TextStyle(fontSize: 10, color: _C.text3),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 6),
                  Container(
                    height: 24,
                    decoration: BoxDecoration(
                      color: _C.primary,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Center(
                      child: Text(
                        "View Details",
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 9,
                          fontWeight: FontWeight.w600,
                        ),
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

  Widget _recentPlaceholder() {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [_C.accent.withOpacity(0.3), _C.primary.withOpacity(0.5)],
        ),
      ),
      child: const Center(
        child: Icon(Icons.home_rounded, color: Colors.white54, size: 30),
      ),
    );
  }

  // ── Bottom action bar ──────────────────────────────────────────────────────

  Widget _buildBottomBar(Map<String, dynamic> p) {
    return Container(
      decoration: BoxDecoration(
        color: _C.card,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.10),
            blurRadius: 16,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Row(
            children: [
              // WhatsApp quick button
              if (p['mobileNo'] != null)
                Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: GestureDetector(
                    onTap: () => _launch("https://wa.me/${p['mobileNo']}"),
                    child: Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: const Color(0xFF25D366),
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF25D366).withOpacity(0.3),
                            blurRadius: 8,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.chat_rounded,
                        color: Colors.white,
                        size: 22,
                      ),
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
                  onPressed: p['mobileNo'] != null
                      ? () => _launch("tel:${p['mobileNo']}")
                      : null,
                  icon: const Icon(
                    Icons.phone_rounded,
                    color: _C.primary,
                    size: 18,
                  ),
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
                    Navigator.pushNamed(
                      context,
                      "/visitScheduler",
                      arguments: {"propertyId": p['id']},
                    );
                  },
                  icon: const Icon(
                    Icons.calendar_month_rounded,
                    size: 18,
                    color: Colors.white,
                  ),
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

  // ══════════════════════════════ SMALL WIDGETS ════════════════════════════

  Widget _card({required Widget child}) {
    return Container(
      color: _C.card,
      padding: const EdgeInsets.all(16),
      child: child,
    );
  }

  Widget _gap() => Container(height: 8, color: _C.bg);

  Widget _sectionTitle(String title, IconData icon) {
    return Row(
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
        Text(
          title,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w800,
            color: _C.text1,
          ),
        ),
      ],
    );
  }

  Widget _badge(String label, Color bg, Color fg) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: fg),
      ),
    );
  }

  Widget _circleBtn(
    IconData icon,
    VoidCallback onTap, {
    Color color = Colors.white,
  }) {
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

  Widget _imgBadge(String label, IconData icon) {
    return Container(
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
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 10,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _noImg(double h) {
    return Container(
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
  }

  Widget _buildSkeleton() {
    return Scaffold(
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
  }

  Widget _shimmer(double w, double h) {
    return Container(
      width: w,
      height: h,
      decoration: BoxDecoration(
        color: const Color(0xFFE8ECF0),
        borderRadius: BorderRadius.circular(8),
      ),
    );
  }

  Widget _buildError() {
    return Scaffold(
      backgroundColor: _C.bg,
      appBar: AppBar(
        backgroundColor: _C.primary,
        automaticallyImplyLeading: false,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_ios_new_rounded,
            color: Colors.white,
          ),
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
                width: 80,
                height: 80,
                decoration: const BoxDecoration(
                  color: _C.primaryLight,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.error_outline_rounded,
                  color: _C.primary,
                  size: 40,
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                "Something went wrong",
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: _C.text1,
                ),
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
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: const Text(
                      "Go Back",
                      style: TextStyle(color: _C.primary),
                    ),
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
                    child: const Text(
                      "Retry",
                      style: TextStyle(color: Colors.white),
                    ),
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
  final String label;
  final String sub;
  const _NearbyItem(this.icon, this.color, this.label, this.sub);
}
