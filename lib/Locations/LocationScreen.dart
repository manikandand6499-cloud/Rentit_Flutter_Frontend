import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

// ─── Constants ────────────────────────────────────────────────────────────────

const String _kGoogleApiKey = "AIzaSyAqHSGVMdOrPb5fj03-jYSSZwWl2dj3Tic";

const Map<String, Map<String, double>> _kCityCentres = {
  'Chennai': {'lat': 13.0827, 'lng': 80.2707},
  'Coimbatore': {'lat': 11.0168, 'lng': 76.9558},
  'Hyderabad': {'lat': 17.3850, 'lng': 78.4867},
  'Bangalore': {'lat': 12.9716, 'lng': 77.5946},
};

// ─── Theme ────────────────────────────────────────────────────────────────────

class _T {
  static const Color primary = Color(0xFF0A7C66);
  static const Color primaryDark = Color(0xFF085F4E);
  static const Color primaryBg = Color(0xFFF0FAF4);
  static const Color chip = Color(0xFFD1FAE5);
  static const Color border = Color(0xFFE5E7EB);
  static const Color text = Color(0xFF1A1A2E);
  static const Color muted = Color(0xFF9CA3AF);
  static const Color muted2 = Color(0xFF4B5563);
  static const Color bg = Color(0xFFFFFFFF);
  static const Color surface = Color(0xFFF5F6F8);
  static const Color blue = Color(0xFF3B82F6);
  static const Color pink = Color(0xFFEC4899);
}

// ─── Models ───────────────────────────────────────────────────────────────────

class _Prediction {
  final String placeId, mainText, secondaryText;
  const _Prediction({
    required this.placeId,
    required this.mainText,
    required this.secondaryText,
  });

  factory _Prediction.fromJson(Map<String, dynamic> j) {
    final sf = j['structured_formatting'] as Map<String, dynamic>? ?? {};
    return _Prediction(
      placeId: j['place_id'] as String? ?? '',
      mainText: sf['main_text'] as String? ?? j['description'] as String? ?? '',
      secondaryText: sf['secondary_text'] as String? ?? '',
    );
  }
}

class _PlaceDetails {
  final String locality, city;
  const _PlaceDetails({this.locality = '', this.city = ''});
}

// ─── Google Places Service ────────────────────────────────────────────────────

class _Places {
  static String _session = DateTime.now().millisecondsSinceEpoch.toString();
  static void _newSession() =>
      _session = DateTime.now().millisecondsSinceEpoch.toString();

  static Future<List<_Prediction>> autocomplete(
    String input,
    String city,
  ) async {
    if (input.trim().isEmpty) return [];
    final c = _kCityCentres[city];
    final loc = c != null
        ? '&location=${c['lat']},${c['lng']}&radius=25000&strictbounds=true'
        : '';
    final uri = Uri.parse(
      'https://maps.googleapis.com/maps/api/place/autocomplete/json'
      '?input=${Uri.encodeComponent(input)}'
      '&components=country:in$loc'
      '&sessiontoken=$_session&key=$_kGoogleApiKey',
    );
    try {
      final res = await http.get(uri);
      if (res.statusCode != 200) return [];
      final body = jsonDecode(res.body);
      if (body['status'] != 'OK') return [];
      return (body['predictions'] as List)
          .map((p) => _Prediction.fromJson(p))
          .toList();
    } catch (_) {
      return [];
    }
  }

  static Future<_PlaceDetails> geocode(String placeId) async {
    final uri = Uri.parse(
      'https://maps.googleapis.com/maps/api/geocode/json'
      '?place_id=${Uri.encodeComponent(placeId)}'
      '&sessiontoken=$_session&key=$_kGoogleApiKey',
    );
    try {
      final res = await http.get(uri);
      if (res.statusCode != 200) return const _PlaceDetails();
      final body = jsonDecode(res.body) as Map<String, dynamic>;
      if (body['status'] != 'OK') return const _PlaceDetails();
      _newSession();
      final comps = (body['results'][0]['address_components'] as List)
          .cast<Map<String, dynamic>>();
      String get(List<String> types) {
        for (final c in comps) {
          if ((c['types'] as List).cast<String>().any(types.contains))
            return c['long_name'] as String? ?? '';
        }
        return '';
      }

      return _PlaceDetails(
        locality: get([
          'sublocality_level_1',
          'sublocality_level_2',
          'neighborhood',
        ]),
        city: get(['locality']),
      );
    } catch (_) {
      return const _PlaceDetails();
    }
  }
}

// ─── LocationScreen ───────────────────────────────────────────────────────────

class LocationScreen extends StatelessWidget {
  const LocationScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _T.surface,
      appBar: AppBar(
        backgroundColor: _T.bg,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_ios_new_rounded,
            size: 18,
            color: _T.text,
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: const Text(
          'Find Your PG',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: _T.text,
          ),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(height: 1, color: _T.border),
        ),
      ),
      body: const SafeArea(child: _SearchWidget()),
    );
  }
}

// ─── Search Widget ────────────────────────────────────────────────────────────

class _SearchWidget extends StatefulWidget {
  const _SearchWidget();
  @override
  State<_SearchWidget> createState() => _SearchWidgetState();
}

class _SearchWidgetState extends State<_SearchWidget> {
  final _ctrl = TextEditingController();
  final _focus = FocusNode();
  final _link = LayerLink();

  // ── User selections ────────────────────────────────────────────────────────
  // _city     → sent as "city"      param  → AllPropertiesScreen._filterCity
  // _pgFor    → sent as "pgFor"     param  → AllPropertiesScreen._pgFor
  //             values: '' | 'Anyone' | 'Boys' | 'Girls'
  //             AllPropertiesScreen default is "Anyone" so '' means skip the filter
  // _roomType → sent as "roomType"  param  → AllPropertiesScreen._roomTypes (list)
  //             values match kRoomTypes: 'Single'|'Double'|'Triple'|'Dormitory'
  String _city = '';
  String _pgFor = '';
  String _roomType = '';

  // ── Locality search state ─────────────────────────────────────────────────
  List<_Prediction> _sugg = [];
  _PlaceDetails? _place; // set after user picks from dropdown
  bool _loading = false;
  bool _noResult = false;

  Timer? _debounce;
  OverlayEntry? _overlay;

  @override
  void initState() {
    super.initState();
    _ctrl.addListener(_onText);
    _focus.addListener(_onFocus);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _ctrl.removeListener(_onText);
    _focus.removeListener(_onFocus);
    _ctrl.dispose();
    _focus.dispose();
    _dropOverlay();
    super.dispose();
  }

  // ── Text listener ──────────────────────────────────────────────────────────

  void _onText() {
    final v = _ctrl.text;
    if (v.isEmpty) {
      _debounce?.cancel();
      _dropOverlay();
      setState(() {
        _sugg = [];
        _place = null;
        _noResult = false;
      });
      return;
    }
    if (_place != null) setState(() => _place = null);
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () => _fetch(v));
  }

  void _onFocus() {
    if (!_focus.hasFocus) {
      Future.delayed(const Duration(milliseconds: 180), () {
        if (!mounted) return;
        _dropOverlay();
        setState(() {});
      });
    } else if (_sugg.isNotEmpty) {
      _showOverlay();
    }
  }

  // ── Fetch suggestions ─────────────────────────────────────────────────────

  Future<void> _fetch(String v) async {
    if (_city.isEmpty) return;
    setState(() {
      _loading = true;
      _noResult = false;
    });
    final res = await _Places.autocomplete(v, _city);
    if (!mounted) return;
    setState(() {
      _sugg = res;
      _loading = false;
      _noResult = res.isEmpty && v.isNotEmpty;
    });
    res.isNotEmpty ? _showOverlay() : _dropOverlay();
  }

  // ── Pick suggestion ────────────────────────────────────────────────────────

  Future<void> _pick(_Prediction p) async {
    _dropOverlay();
    setState(() {
      _ctrl.text = p.mainText;
      _sugg = [];
      _loading = true;
      _noResult = false;
    });
    final d = await _Places.geocode(p.placeId);
    if (!mounted) return;
    setState(() {
      _place = d;
      _loading = false;
    });
  }

  void _clearSearch() {
    _dropOverlay();
    _ctrl.clear();
    setState(() {
      _sugg = [];
      _place = null;
      _noResult = false;
    });
    _focus.requestFocus();
  }

  // ── Navigate to AllPropertiesScreen ───────────────────────────────────────
  //
  // AllPropertiesScreen.initState() reads:
  //   _search      = widget.queryParams["search"]   ?? ""
  //   _locality    = widget.queryParams["locality"] ?? ""
  //   _pgFor       = widget.queryParams["pgFor"]    ?? "Anyone"
  //   _filterCity  = widget.queryParams["city"]     ?? "All"
  //   initRoom     = widget.queryParams["roomType"] ?? ""
  //
  // AllPropertiesScreen._filtered then:
  //   • _filterCity != "All"  → filters p["city"].toLowerCase() == _filterCity.toLowerCase()
  //   • _locality not empty   → filters locality/landmark/street/pincode contains _locality
  //   • _search not empty     → filters city/locality/landmark/name/street contains _search
  //   • _pgFor != "Anyone"    → filters gender matches _pgFor.toLowerCase()
  //   • _roomTypes not empty  → filters roomType contains each value

 void _go() {
  if (_city.isEmpty) return;

  final params = <String, String>{};

  /// ✅ ALWAYS send city
  params['city'] = _city;

  /// locality
  if (_place?.locality.isNotEmpty == true) {
    params['locality'] = _place!.locality;
  }

  /// search fallback
  else if (_ctrl.text.trim().isNotEmpty) {
    params['search'] = _ctrl.text.trim();
  }

  /// filters
  if (_pgFor.isNotEmpty) params['pgFor'] = _pgFor;
  if (_roomType.isNotEmpty) params['roomType'] = _roomType;

  print("PARAMS 👉 $params"); // 🔥 debug

  Navigator.pushNamed(
    context,
    "/properties",
    arguments: params,
  );
}

  // ── Overlay helpers ────────────────────────────────────────────────────────

  void _showOverlay() {
    _dropOverlay();
    _overlay = OverlayEntry(
      builder: (_) => Positioned(
        left: 16,
        width: MediaQuery.of(context).size.width - 32,
        child: CompositedTransformFollower(
          link: _link,
          showWhenUnlinked: false,
          offset: const Offset(0, 56),
          child: Material(color: Colors.transparent, child: _dropdown()),
        ),
      ),
    );
    Overlay.of(context).insert(_overlay!);
  }

  void _dropOverlay() {
    _overlay?.remove();
    _overlay = null;
  }

  // ══════════════════════════════ BUILD ════════════════════════════════════

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _card(),
          const SizedBox(height: 14),
          _summaryChips(),
          const SizedBox(height: 14),
          _searchBtn(),
          const SizedBox(height: 20),
          _tipsCard(),
        ],
      ),
    );
  }

  // ── Summary chips ──────────────────────────────────────────────────────────

  Widget _summaryChips() {
    final items = <String>[];
    if (_city.isNotEmpty) items.add('📍 $_city');
    if (_place?.locality.isNotEmpty == true)
      items.add('🏘 ${_place!.locality}');
    if (_pgFor.isNotEmpty) items.add(_pgForEmoji(_pgFor));
    if (_roomType.isNotEmpty) items.add('🛏 $_roomType Room');
    if (items.isEmpty) return const SizedBox.shrink();
    return Wrap(
      spacing: 8,
      runSpacing: 6,
      children: items
          .map(
            (c) => Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: _T.primaryBg,
                border: Border.all(color: _T.chip),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                c,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: _T.primary,
                ),
              ),
            ),
          )
          .toList(),
    );
  }

  String _pgForEmoji(String v) {
    if (v == 'Boys') return '👦 Boys PG';
    if (v == 'Girls') return '👧 Girls PG';
    return '👥 Anyone';
  }

  // ── Card shell ─────────────────────────────────────────────────────────────

  Widget _card() => Container(
    decoration: BoxDecoration(
      color: _T.bg,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: _T.border),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withOpacity(0.06),
          blurRadius: 20,
          offset: const Offset(0, 4),
        ),
      ],
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: const BoxDecoration(
            color: _T.primaryBg,
            borderRadius: BorderRadius.only(
              topLeft: Radius.circular(16),
              topRight: Radius.circular(16),
            ),
          ),
          child: Row(
            children: [
              const Icon(Icons.apartment_outlined, size: 18, color: _T.primary),
              const SizedBox(width: 8),
              const Text(
                'PG / Hostel Search',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: _T.primary,
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: _T.primary,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Text(
                  'Rent',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ),
        const Divider(height: 1, color: _T.border),
        Padding(padding: const EdgeInsets.all(16), child: _body()),
      ],
    ),
  );

  // ── Card body ──────────────────────────────────────────────────────────────

  Widget _body() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _lbl('1. Select City'),
      const SizedBox(height: 8),
      _cityDropdown(),
      const SizedBox(height: 20),

      _lbl('2. Locality / Area  (optional)'),
      const SizedBox(height: 4),
      const Text(
        'Type an area and pick a suggestion for precise results',
        style: TextStyle(fontSize: 11, color: _T.muted),
      ),
      const SizedBox(height: 8),
      _localityInput(),

      if (_noResult && _ctrl.text.isNotEmpty && _place == null && !_loading)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Row(
            children: const [
              Icon(Icons.info_outline_rounded, size: 13, color: _T.muted),
              SizedBox(width: 6),
              Expanded(
                child: Text(
                  'No areas found — search will use city only.',
                  style: TextStyle(fontSize: 12, color: _T.muted),
                ),
              ),
            ],
          ),
        ),

      const SizedBox(height: 20),
      const Divider(height: 1, color: _T.border),
      const SizedBox(height: 16),

      _lbl('3. PG For'),
      const SizedBox(height: 10),
      _pgForRow(),

      const SizedBox(height: 18),
      const Divider(height: 1, color: _T.border),
      const SizedBox(height: 16),

      _lbl('4. Room Type  (optional)'),
      const SizedBox(height: 10),
      _roomTypeRow(),
    ],
  );

  // ── City dropdown ──────────────────────────────────────────────────────────

  Widget _cityDropdown() => Container(
    height: 52,
    padding: const EdgeInsets.symmetric(horizontal: 14),
    decoration: BoxDecoration(
      color: _T.bg,
      borderRadius: BorderRadius.circular(10),
      border: Border.all(
        color: _city.isNotEmpty ? _T.primary : _T.border,
        width: _city.isNotEmpty ? 1.5 : 1,
      ),
    ),
    child: Row(
      children: [
        Icon(
          Icons.location_city_outlined,
          size: 18,
          color: _city.isNotEmpty ? _T.primary : _T.muted,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: _city.isEmpty ? null : _city,
              hint: const Text(
                'Select city',
                style: TextStyle(fontSize: 14, color: _T.muted),
              ),
              icon: const Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 18,
                color: _T.muted,
              ),
              style: const TextStyle(fontSize: 14, color: _T.text),
              isExpanded: true,
              onChanged: (v) {
                setState(() {
                  _city = v ?? '';
                  _place = null;
                });
                _clearSearch();
              },
              items: _kCityCentres.keys
                  .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                  .toList(),
            ),
          ),
        ),
        if (_city.isNotEmpty)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: _T.chip,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: const [
                Icon(Icons.check_circle_rounded, size: 11, color: _T.primary),
                SizedBox(width: 4),
                Text(
                  'Selected',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: _T.primary,
                  ),
                ),
              ],
            ),
          ),
      ],
    ),
  );

  // ── Locality input ─────────────────────────────────────────────────────────

  Widget _localityInput() {
    final confirmed = _place?.locality.isNotEmpty == true;
    return CompositedTransformTarget(
      link: _link,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        height: 52,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          color: confirmed ? _T.primaryBg : _T.bg,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: confirmed
                ? _T.primary
                : _focus.hasFocus
                ? _T.primary
                : _T.border,
            width: confirmed || _focus.hasFocus ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              child: confirmed
                  ? const Icon(
                      Icons.location_on_rounded,
                      key: ValueKey('pin'),
                      size: 18,
                      color: _T.primary,
                    )
                  : Icon(
                      Icons.search_rounded,
                      key: const ValueKey('srch'),
                      size: 18,
                      color: _city.isEmpty ? _T.muted : _T.primary,
                    ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: _ctrl,
                focusNode: _focus,
                enabled: _city.isNotEmpty,
                style: TextStyle(
                  fontSize: 14,
                  color: confirmed ? _T.primary : _T.text,
                  fontWeight: confirmed ? FontWeight.w600 : FontWeight.normal,
                ),
                decoration: InputDecoration(
                  border: InputBorder.none,
                  isDense: true,
                  contentPadding: EdgeInsets.zero,
                  hintText: _city.isNotEmpty
                      ? 'e.g. Anna Nagar, T Nagar…'
                      : 'Select a city first',
                  hintStyle: const TextStyle(fontSize: 14, color: _T.muted),
                ),
                onTap: () {
                  if (_ctrl.text.isNotEmpty && _sugg.isNotEmpty) _showOverlay();
                },
              ),
            ),
            if (_loading)
              const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: _T.primary,
                ),
              )
            else if (_ctrl.text.isNotEmpty) ...[
              if (confirmed)
                Container(
                  margin: const EdgeInsets.only(right: 6),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: _T.chip,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: const [
                      Icon(
                        Icons.check_circle_rounded,
                        size: 11,
                        color: _T.primary,
                      ),
                      SizedBox(width: 4),
                      Text(
                        'Pinned',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: _T.primary,
                        ),
                      ),
                    ],
                  ),
                ),
              GestureDetector(
                onTap: _clearSearch,
                child: Container(
                  padding: const EdgeInsets.all(2),
                  decoration: const BoxDecoration(
                    color: _T.border,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.close, size: 12, color: _T.muted2),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // ── Suggestions dropdown ───────────────────────────────────────────────────

  Widget _dropdown() => Container(
    constraints: const BoxConstraints(maxHeight: 300),
    decoration: BoxDecoration(
      color: _T.bg,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: _T.border),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withOpacity(0.10),
          blurRadius: 16,
          offset: const Offset(0, 6),
        ),
      ],
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: ListView.separated(
            shrinkWrap: true,
            padding: EdgeInsets.zero,
            itemCount: _sugg.length,
            separatorBuilder: (_, __) =>
                const Divider(height: 1, color: _T.border, indent: 44),
            itemBuilder: (_, i) {
              final p = _sugg[i];
              return InkWell(
                onTap: () => _pick(p),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          color: _T.primaryBg,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Icon(
                          Icons.location_on_outlined,
                          size: 15,
                          color: _T.primary,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              p.mainText,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: _T.text,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            if (p.secondaryText.isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Text(
                                p.secondaryText,
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: _T.muted,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ],
                        ),
                      ),
                      const Icon(
                        Icons.north_west_rounded,
                        size: 13,
                        color: _T.muted,
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: const BoxDecoration(
            color: Color(0xFFFAFAFA),
            border: Border(top: BorderSide(color: _T.border)),
            borderRadius: BorderRadius.only(
              bottomLeft: Radius.circular(12),
              bottomRight: Radius.circular(12),
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              const Text(
                'powered by ',
                style: TextStyle(fontSize: 10, color: _T.muted),
              ),
              Image.network(
                'https://developers.google.com/static/maps/documentation/images/google_on_white.png',
                height: 12,
                errorBuilder: (_, __, ___) => const Text(
                  'Google',
                  style: TextStyle(fontSize: 10, color: _T.muted),
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );

  // ── PG For chips ───────────────────────────────────────────────────────────

  Widget _pgForRow() {
    // IMPORTANT: These label values are passed directly as "pgFor" param.
    // AllPropertiesScreen._pgFor defaults to "Anyone".
    // It filters: g == _pgFor.toLowerCase()
    // So "Boys" → matches gender=="boys", "Girls" → gender=="girls"
    // "Anyone" → _pgFor != "Anyone" is false → no filter applied (shows all)
    final opts = [
      {'label': 'Anyone', 'icon': Icons.people_rounded, 'color': _T.primary},
      {'label': 'Boys', 'icon': Icons.male_rounded, 'color': _T.blue},
      {'label': 'Girls', 'icon': Icons.female_rounded, 'color': _T.pink},
    ];
    return Wrap(
      spacing: 10,
      runSpacing: 10,
      children: opts.map((o) {
        final lbl = o['label'] as String;
        final icon = o['icon'] as IconData;
        final color = o['color'] as Color;
        final sel = _pgFor == lbl;
        return GestureDetector(
          onTap: () => setState(() => _pgFor = sel ? '' : lbl),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: sel ? color : _T.bg,
              border: Border.all(color: sel ? color : _T.border, width: 1.5),
              borderRadius: BorderRadius.circular(24),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 15, color: sel ? Colors.white : _T.muted2),
                const SizedBox(width: 6),
                Text(
                  lbl,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: sel ? Colors.white : _T.muted2,
                  ),
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  // ── Room Type chips ────────────────────────────────────────────────────────

  Widget _roomTypeRow() {
    // Values match kRoomTypes exactly: "Single","Double","Triple","Dormitory"
    // AllPropertiesScreen checks: _roomTypes.any((r) => rt.toLowerCase().contains(r.toLowerCase()))
    const opts = ['Single', 'Double', 'Triple', 'Dormitory'];
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        _chip('Any', _roomType.isEmpty, () => setState(() => _roomType = '')),
        ...opts.map(
          (r) => _chip(
            r,
            _roomType == r,
            () => setState(() => _roomType = _roomType == r ? '' : r),
          ),
        ),
      ],
    );
  }

  Widget _chip(String label, bool sel, VoidCallback onTap) => GestureDetector(
    onTap: onTap,
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: sel ? _T.primary : _T.bg,
        border: Border.all(color: sel ? _T.primary : _T.border, width: 1.5),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: sel ? Colors.white : _T.muted2,
        ),
      ),
    ),
  );

  // ── Search button ──────────────────────────────────────────────────────────

  Widget _searchBtn() {
    final ok = _city.isNotEmpty;
    return GestureDetector(
      onTap: ok ? _go : null,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        height: 54,
        decoration: BoxDecoration(
          color: ok ? _T.primary : _T.muted,
          borderRadius: BorderRadius.circular(12),
          boxShadow: ok
              ? [
                  BoxShadow(
                    color: _T.primary.withOpacity(0.35),
                    blurRadius: 14,
                    offset: const Offset(0, 4),
                  ),
                ]
              : [],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.search_rounded, size: 20, color: Colors.white),
            const SizedBox(width: 10),
            Text(
              ok ? 'Search PGs in $_city' : 'Select a city to search',
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── Tips card ──────────────────────────────────────────────────────────────

  Widget _tipsCard() {
    final tips = [
      (
        Icons.location_on_outlined,
        'Select a city first. Optionally type your area for precise results.',
      ),
      (
        Icons.people_outlined,
        'Choose Boys, Girls or Anyone to pre-filter by gender.',
      ),
      (
        Icons.tune_rounded,
        'Refine further with budget, amenities & more on the results page.',
      ),
    ];
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _T.primaryBg,
        border: Border.all(color: _T.chip),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons.lightbulb_outline_rounded,
                size: 14,
                color: _T.primary,
              ),
              SizedBox(width: 6),
              Text(
                'Search Tips',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: _T.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ...tips.map(
            (t) => Padding(
              padding: const EdgeInsets.only(bottom: 7),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(t.$1, size: 13, color: _T.primaryDark),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      t.$2,
                      style: const TextStyle(
                        fontSize: 12,
                        color: _T.muted2,
                        height: 1.4,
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

  Widget _lbl(String t) => Text(
    t,
    style: const TextStyle(
      fontSize: 12,
      fontWeight: FontWeight.w600,
      color: _T.muted2,
      letterSpacing: 0.3,
    ),
  );
}
