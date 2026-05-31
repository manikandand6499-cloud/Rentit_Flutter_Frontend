// my_activity_screen.dart
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:rentit/ViewDetailsPages/ApartmentViewDetails/ApartmentPropertyDetails.dart';
import 'package:rentit/feature/like/provider/like_provider.dart';
import 'package:rentit/feature/like/repo/like_repo.dart' as ApiConstants;
import 'package:rentit/feature/visit/VisitProvider.dart';
import 'package:rentit/screen/nav/mainnavigationscreen.dart';
import 'package:rentit/screen/visit_scheduler_screen.dart';

// ─────────────────────────────────────────────────────────────────────────────
//  PALETTE
// ─────────────────────────────────────────────────────────────────────────────

const Color _primary      = Color(0xFF1A2B40);
const Color _primaryLight = Color(0xFFF0FAF4);
const Color _green        = Color(0xFF0A7C66);
const Color _orange       = Color(0xFFF59E0B);
const Color _red          = Color(0xFFEF4444);
const Color _text         = Color(0xFF111827);
const Color _text2        = Color(0xFF4B5563);
const Color _text3        = Color(0xFF9CA3AF);
const Color _border       = Color(0xFFE5E7EB);
const Color _bg           = Color(0xFFF5F6F8);

// ─────────────────────────────────────────────────────────────────────────────
//  HELPERS
// ─────────────────────────────────────────────────────────────────────────────

List<String> _parseImages(dynamic val) {
  if (val == null) return [];
  if (val is List) return val.map((e) => e.toString()).toList();
  try {
    final p = jsonDecode(val.toString());
    if (p is List) return p.map((e) => e.toString()).toList();
  } catch (_) {}
  return [];
}

List<String> _getFeatures(Map<String, dynamic> p) {
  final features = <String>[];
  final amenities = p['amenities'];
  if (amenities is List) {
    features.addAll(amenities.map((e) => e.toString()));
  }
  final pgAmenities = p['pgAmenities'];
  if (pgAmenities is Map) {
    pgAmenities.forEach((key, value) {
      if (value == true) {
        features.add(
          key.replaceAllMapped(RegExp(r'([A-Z])'), (m) => ' ${m.group(1)}').trim(),
        );
      }
    });
  }
  if ((p['furnishing'] ?? '').toString().isNotEmpty) {
    features.add(p['furnishing'].toString());
  }
  if ((p['parking'] ?? '').toString().isNotEmpty) {
    features.add('Parking');
  }
  if (p['petAllowed'] == true) features.add('Pet Friendly');
  if (p['foodIncluded'] == true) features.add('Food Included');
  return features.toSet().toList();
}

String _apartmentTitle(Map<String, dynamic> p) {
  final parts = <String>[
    if (p['bhkType'] != null)       p['bhkType'].toString(),
    if (p['apartmentType'] != null) p['apartmentType'].toString(),
    if (p['buildingType'] != null)  p['buildingType'].toString(),
  ];
  return parts.isNotEmpty ? parts.join(' ') : 'Apartment';
}

String _getAddress(Map<String, dynamic> p) {
  final parts = [p['locality'], p['city']]
      .where((e) => e != null && e.toString().trim().isNotEmpty)
      .map((e) => e.toString().trim())
      .toList();
  return parts.isNotEmpty ? parts.join(', ') : (p['street']?.toString() ?? '');
}

String? _formatRent(dynamic val) {
  if (val == null) return null;
  final num = double.tryParse(val.toString());
  if (num == null || num <= 0) return null;
  final s     = num.toInt().toString();
  if (s.length <= 3) return '₹$s';
  final last3 = s.substring(s.length - 3);
  final rest  = s.substring(0, s.length - 3);
  final buf   = StringBuffer();
  int count   = 0;
  for (int i = rest.length - 1; i >= 0; i--) {
    buf.write(rest[i]);
    count++;
    if (count == 2 && i != 0) { buf.write(','); count = 0; }
  }
  return '₹${buf.toString().split('').reversed.join()},$last3';
}

String _savedAgo(dynamic createdAt) {
  if (createdAt == null) return 'Saved recently';
  try {
    final diff = DateTime.now().difference(DateTime.parse(createdAt.toString()));
    if (diff.inDays >= 1)  return 'Saved ${diff.inDays} day${diff.inDays > 1 ? 's' : ''} ago';
    if (diff.inHours >= 1) return 'Saved ${diff.inHours}h ago';
    return 'Saved just now';
  } catch (_) {
    return 'Saved recently';
  }
}

/// e.g. "1d ago" label shown top-right on shortlist card
String _shortAgo(dynamic createdAt) {
  if (createdAt == null) return '';
  try {
    final diff = DateTime.now().difference(DateTime.parse(createdAt.toString()));
    if (diff.inDays >= 1)  return '${diff.inDays}d ago';
    if (diff.inHours >= 1) return '${diff.inHours}h ago';
    return 'just now';
  } catch (_) {
    return '';
  }
}

int _safeInt(dynamic val) {
  if (val == null) return 0;
  if (val is int)  return val;
  if (val is num)  return val.toInt();
  return int.tryParse(val.toString()) ?? 0;
}

String? _extractDate(dynamic raw) {
  if (raw == null) return null;
  try {
    final dt = DateTime.parse(raw.toString()).toLocal();
    return '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
  } catch (_) { return null; }
}

String? _extractTime(dynamic raw) {
  if (raw == null) return null;
  try {
    final dt = DateTime.parse(raw.toString()).toLocal();
    return '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
  } catch (_) { return null; }
}

String _buildTitle(Map<String, dynamic> p) {
  final bhk      = p['bhkType']?.toString().trim() ?? '';
  final locality = p['locality']?.toString().trim() ?? '';
  if (bhk.isNotEmpty) {
    return locality.isNotEmpty ? '$bhk Apartment in $locality' : '$bhk Apartment';
  }
  final propertyName = p['propertyName']?.toString().trim() ?? '';
  if (propertyName.isNotEmpty) return propertyName;
  final villaType = p['villaType']?.toString().trim() ?? '';
  if (villaType.isNotEmpty) {
    return locality.isNotEmpty ? '$villaType Villa in $locality' : '$villaType Villa';
  }
  final buildingType = p['buildingType']?.toString().trim() ?? '';
  if (buildingType.isNotEmpty) {
    return locality.isNotEmpty ? '$buildingType in $locality' : buildingType;
  }
  final propertyType = p['propertyType']?.toString().trim() ?? '';
  if (propertyType.isNotEmpty) return propertyType;
  return 'Property';
}

String _buildAddress(Map<String, dynamic> apartment) {
  return (
    apartment["location"]      ??
    apartment["address"]       ??
    apartment["fullAddress"]   ??
    apartment["googleAddress"] ??
    apartment["locality"]      ??
    ""
  ).toString();
}

String _tenantType(Map<String, dynamic> apartment) {
  final tenants = apartment['preferredTenant'];
  if (tenants is List && tenants.isNotEmpty) return tenants.first.toString();
  if (tenants is String && tenants.trim().isNotEmpty) return tenants.trim();
  return '';
}

// ═════════════════════════════════════════════════════════════════════════════
//  MY ACTIVITY SCREEN
// ═════════════════════════════════════════════════════════════════════════════

class MyActivityScreen extends ConsumerStatefulWidget {
  const MyActivityScreen({super.key});

  @override
  ConsumerState<MyActivityScreen> createState() => _MyActivityScreenState();
}

class _MyActivityScreenState extends ConsumerState<MyActivityScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this)
      ..addListener(() { if (mounted) setState(() {}); });
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  void _handleBack() {
    if (!mounted) return;
    if (Navigator.canPop(context)) {
      Navigator.pop(context);
    } else {
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const MainNavigationScreen()),
        (r) => r.isFirst,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final likesAsync  = ref.watch(likeProvider);
    final visitsAsync = ref.watch(visitProvider);

    final shortlistCount = likesAsync.maybeWhen(
      data:   (d) => d.length,
      orElse: () => 0,
    );
    final pendingVisitsCount = visitsAsync.maybeWhen(
      data: (d) => d
          .whereType<Map<String, dynamic>>()
          .where((v) => v['status']?.toString().toLowerCase() == 'pending')
          .length,
      orElse: () => 0,
    );

    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation:       0,
        centerTitle:     false,
        automaticallyImplyLeading: false,
        titleSpacing: 16,
        title: const Text(
          'My Activity',
          style: TextStyle(
            fontWeight: FontWeight.w700,
            fontSize:   24,
            color:      Colors.black,
            letterSpacing: -0.3,
          ),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(64),
          child: Container(
            color:   Colors.white,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: _SegmentedTabBar(
              controller:     _tabController,
              shortlistCount: shortlistCount,
              visitsCount:    pendingVisitsCount,
            ),
          ),
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _ShortlistedTab(likesAsync: likesAsync, ref: ref),
          _VisitsTab(visitsAsync: visitsAsync, ref: ref),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  SEGMENTED TAB BAR  – matches the pill-style switcher in the screenshot
// ─────────────────────────────────────────────────────────────────────────────

class _SegmentedTabBar extends StatelessWidget {
  final TabController controller;
  final int shortlistCount;
  final int visitsCount;

  const _SegmentedTabBar({
    required this.controller,
    required this.shortlistCount,
    required this.visitsCount,
  });

  @override
  Widget build(BuildContext context) => Container(
        height:     44,
        decoration: BoxDecoration(
          color:        const Color(0xFFEEEEEE),
          borderRadius: BorderRadius.circular(12),
        ),
        child: TabBar(
          controller:           controller,
          dividerColor:         Colors.transparent,
          indicatorSize:        TabBarIndicatorSize.tab,
          labelColor:           Colors.black,
          unselectedLabelColor: Colors.grey.shade500,
          labelStyle:           const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
          unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.w500, fontSize: 14),
          indicator: BoxDecoration(
            color:        Colors.white,
            borderRadius: BorderRadius.circular(10),
            boxShadow: [
              BoxShadow(
                color:      Colors.black.withOpacity(0.10),
                blurRadius: 6,
                offset:     const Offset(0, 2),
              ),
            ],
          ),
          tabs: [
            _tabLabel('Shortlisted', shortlistCount, controller.index == 0),
            _tabLabel('Visits',      visitsCount,    controller.index == 1),
          ],
        ),
      );

  Tab _tabLabel(String label, int count, bool active) => Tab(
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(label),
            if (count > 0) ...[
              const SizedBox(width: 6),
              _CountBadge(count: count, active: active),
            ],
          ],
        ),
      );
}

// ─────────────────────────────────────────────────────────────────────────────
//  COUNT BADGE
// ─────────────────────────────────────────────────────────────────────────────

class _CountBadge extends StatelessWidget {
  final int  count;
  final bool active;
  const _CountBadge({required this.count, this.active = true});

  @override
  Widget build(BuildContext context) => Container(
        padding:    const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        decoration: BoxDecoration(
          color:        active ? const Color(0xFF1A2B40) : Colors.grey.shade400,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          '$count',
          style: const TextStyle(
              color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
        ),
      );
}

// ═════════════════════════════════════════════════════════════════════════════
//  SHORTLISTED TAB
// ═════════════════════════════════════════════════════════════════════════════

class _ShortlistedTab extends StatelessWidget {
  final AsyncValue<List<dynamic>> likesAsync;
  final WidgetRef ref;

  const _ShortlistedTab({required this.likesAsync, required this.ref});

  @override
  Widget build(BuildContext context) {
    return likesAsync.when(
      loading: () => const _LoadingList(),
      error:   (e, _) => _ErrorState(message: e.toString()),
      data: (raw) {
        if (raw.isEmpty) return const _EmptyShortlist();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _listHeader('${raw.length} saved ${raw.length == 1 ? 'property' : 'properties'}'),
            Expanded(
              child: ListView.separated(
                padding:          const EdgeInsets.fromLTRB(16, 12, 16, 24),
                itemCount:        raw.length,
                separatorBuilder: (_, __) => const SizedBox(height: 16),
                itemBuilder: (context, i) {
                  final item        = raw[i] as Map<String, dynamic>;
                  final apartment   = _extractApartment(item);
                  final apartmentId = _resolveApartmentId(item, apartment);
                  final savedAt     = item['createdAt'] ?? item['savedAt'];
                  return _ShortlistCard(
                    apartment:     apartment,
                    savedAt:       savedAt,
                    onRemove:      () => ref.read(likeProvider.notifier).toggle(apartmentId),
                    onViewDetails: () {
                      if (!context.mounted || apartmentId == 0) return;
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => ApartmentPropertyDetailScreen(propertyId: apartmentId),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }

  Map<String, dynamic> _extractApartment(Map<String, dynamic> item) {
    final raw = item['apartment'] ?? item['property'] ?? item;
    if (raw is Map<String, dynamic>) return Map.from(raw);
    return {};
  }

  int _resolveApartmentId(Map<String, dynamic> item, Map<String, dynamic> apartment) {
    final fromItem = _safeInt(item['apartmentId']) > 0
        ? _safeInt(item['apartmentId'])
        : _safeInt(item['propertyId']);
    return fromItem > 0 ? fromItem : _safeInt(apartment['id']);
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  SHORTLIST CARD  – matches the exact card design in the screenshots
// ─────────────────────────────────────────────────────────────────────────────

class _ShortlistCard extends StatelessWidget {
  final Map<String, dynamic> apartment;
  final dynamic savedAt;
  final VoidCallback onRemove;
  final VoidCallback onViewDetails;

  const _ShortlistCard({
    required this.apartment,
    required this.savedAt,
    required this.onRemove,
    required this.onViewDetails,
  });

  @override
  Widget build(BuildContext context) {
    final images     = _parseImages(apartment['images']);
    final imageUrl   = images.isNotEmpty ? images.first : null;
    final title      = _buildTitle(apartment);
    final address    = _buildAddress(apartment);
    final rent       = _formatRent(apartment['expectedRent']) ?? '₹0';
    final tenantType = _tenantType(apartment);
    final features   = _getFeatures(apartment);

    final area = apartment['builtUpArea'] ??
        apartment['area'] ??
        apartment['squareFeet'] ??
        apartment['sqft'];
    final areaText = (area != null &&
            area.toString().trim().isNotEmpty &&
            area.toString() != '0')
        ? area.toString()
        : '';

    return Container(
      decoration: BoxDecoration(
        color:        Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            blurRadius: 16,
            offset:     const Offset(0, 4),
            color:      Colors.black.withOpacity(0.07),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [

          // ── IMAGE SECTION ────────────────────────────────────────────────
          Stack(
            children: [
              // Main image
              ClipRRect(
                borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
                child: imageUrl != null
                    ? Image.network(
                        imageUrl,
                        height:       220,
                        width:        double.infinity,
                        fit:          BoxFit.cover,
                        errorBuilder: (_, __, ___) => _imagePlaceholder(),
                      )
                    : _imagePlaceholder(),
              ),

              // Heart button (top-right)
              Positioned(
                top: 12, right: 58,
                child: _circleIconButton(Icons.favorite_border, null),
              ),

              // Share button (top-right)
              Positioned(
                top: 12, right: 12,
                child: _circleIconButton(Icons.share_outlined, null),
              ),

              // "Saved X days ago" green badge (bottom-left)
              Positioned(
                left: 12, bottom: 12,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                    color:        const Color(0xFFE6FBF1),
                    borderRadius: BorderRadius.circular(30),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.check_circle_rounded,
                          size: 13, color: Color(0xFF10B981)),
                      const SizedBox(width: 4),
                      Text(
                        _savedAgo(savedAt),
                        style: const TextStyle(
                          color:      Color(0xFF10B981),
                          fontSize:   12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // "1d ago" grey label (bottom-right)
              Positioned(
                right: 12, bottom: 16,
                child: Text(
                  _shortAgo(savedAt),
                  style: TextStyle(
                    color:      Colors.grey.shade500,
                    fontSize:   12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),

          // ── CARD BODY ────────────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [

                // Title
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize:   18,
                    fontWeight: FontWeight.w700,
                    color:      Color(0xFF111827),
                    height:     1.25,
                  ),
                ),

                const SizedBox(height: 6),

                // Address row
                Row(
                  children: [
                    Icon(Icons.location_on_outlined,
                        size: 15, color: Colors.grey.shade500),
                    const SizedBox(width: 3),
                    Expanded(
                      child: Text(
                        address,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            color: Colors.grey.shade600, fontSize: 13),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 12),

                // Price / area / tenant row
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      rent,
                      style: const TextStyle(
                        fontSize:   22,
                        fontWeight: FontWeight.w800,
                        color:      Color(0xFF111827),
                      ),
                    ),
                    Text(
                      '/mo',
                      style: TextStyle(
                          color:    Colors.grey.shade600,
                          fontSize: 14),
                    ),
                    if (areaText.isNotEmpty) ...[
                      const SizedBox(width: 16),
                      Icon(Icons.trending_up_rounded,
                          size: 15, color: Colors.grey.shade500),
                      const SizedBox(width: 3),
                      Text(
                        '$areaText sq.ft',
                        style: TextStyle(
                            color:    Colors.grey.shade700,
                            fontSize: 13,
                            fontWeight: FontWeight.w500),
                      ),
                    ],
                    if (tenantType.isNotEmpty) ...[
                      const SizedBox(width: 16),
                      Icon(Icons.people_outline,
                          size: 15, color: Colors.grey.shade500),
                      const SizedBox(width: 3),
                      Flexible(
                        child: Text(
                          tenantType,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                              color:      Colors.grey.shade700,
                              fontSize:   13,
                              fontWeight: FontWeight.w500),
                        ),
                      ),
                    ],
                  ],
                ),

                const SizedBox(height: 14),

                // FEATURES label
                Text(
                  'FEATURES',
                  style: TextStyle(
                    fontSize:      11,
                    letterSpacing: 1.1,
                    fontWeight:    FontWeight.w700,
                    color:         Colors.grey.shade500,
                  ),
                ),

                const SizedBox(height: 8),

                // Feature chips
                if (features.isNotEmpty)
                  Wrap(
                    spacing:    8,
                    runSpacing: 8,
                    children: features.map(
                      (e) => Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 7),
                        decoration: BoxDecoration(
                          color:        const Color(0xFFF4F4F5),
                          borderRadius: BorderRadius.circular(20),
                          border:       Border.all(
                              color: const Color(0xFFE5E7EB), width: 1),
                        ),
                        child: Text(
                          e,
                          style: const TextStyle(
                              fontSize:   13,
                              fontWeight: FontWeight.w500,
                              color:      Color(0xFF374151)),
                        ),
                      ),
                    ).toList(),
                  ),

                const SizedBox(height: 16),

                // Action buttons – "View Details" + "Remove"
                Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 48,
                        child: ElevatedButton(
                          onPressed: onViewDetails,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF1A2B40),
                            elevation:       0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: const Text(
                            'View Details',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize:   15,
                              color:      Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: SizedBox(
                        height: 48,
                        child: ElevatedButton(
                          onPressed: onRemove,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFFFCECEC),
                            elevation:       0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: const Text(
                            'Remove',
                            style: TextStyle(
                              color:      Color(0xFFDC2626),
                              fontWeight: FontWeight.w700,
                              fontSize:   15,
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
    );
  }

  Widget _imagePlaceholder() => Container(
        height:     220,
        width:      double.infinity,
        decoration: const BoxDecoration(
          color:        _primaryLight,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: const Center(
          child: Icon(Icons.apartment_outlined, size: 52, color: _green),
        ),
      );

  Widget _circleIconButton(IconData icon, VoidCallback? onTap) =>
      GestureDetector(
        onTap: onTap,
        child: Container(
          width:  40,
          height: 40,
          decoration: BoxDecoration(
            color:     Colors.white,
            shape:     BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color:      Colors.black.withOpacity(0.10),
                blurRadius: 8,
                offset:     const Offset(0, 2),
              ),
            ],
          ),
          child: Icon(icon, size: 20, color: const Color(0xFF374151)),
        ),
      );
}

// ═════════════════════════════════════════════════════════════════════════════
//  VISITS TAB
// ═════════════════════════════════════════════════════════════════════════════

class _VisitsTab extends StatelessWidget {
  final AsyncValue<List<dynamic>> visitsAsync;
  final WidgetRef ref;

  const _VisitsTab({required this.visitsAsync, required this.ref});

  @override
  Widget build(BuildContext context) {
    return visitsAsync.when(
      loading: () => const _LoadingList(),
      error:   (e, _) => _ErrorState(message: e.toString()),
      data: (raw) {
        final visits = raw.whereType<Map<String, dynamic>>().toList();
        if (visits.isEmpty) return const _EmptyVisits();

        final pending   = visits.where((v) => v['status']?.toString().toLowerCase() == 'pending').length;
        final cancelled = visits.where((v) => v['status']?.toString().toLowerCase() == 'cancelled').length;
        final subtitle  = '$pending active${cancelled > 0 ? ' · $cancelled cancelled' : ''}';

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _listHeader(subtitle),
            Expanded(
              child: ListView.separated(
                padding:          const EdgeInsets.fromLTRB(16, 12, 16, 24),
                itemCount:        visits.length,
                separatorBuilder: (_, __) => const SizedBox(height: 12),
                itemBuilder: (context, i) {
                  final visit     = visits[i];
                  final apartment = _extractApartment(visit);
                  final visitId   = _safeInt(visit['id']);

                  return _VisitCard(
                    visit:         visit,
                    apartment:     apartment,
                    onViewDetails: () => _openApartmentDetails(context, visit, apartment),
                    onReschedule:  () => _openReschedule(context, visit, apartment, visitId),
                    onCancel: () {
                      if (visitId > 0) {
                        ref.read(visitProvider.notifier).cancelVisit(visitId);
                      }
                    },
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }

  Map<String, dynamic> _extractApartment(Map<String, dynamic> visit) {
    final raw = visit['apartment'] ?? visit['property'] ?? <String, dynamic>{};
    if (raw is Map<String, dynamic>) return Map.from(raw);
    return {};
  }

  int _resolveApartmentId(Map<String, dynamic> visit, Map<String, dynamic> apartment) {
    final fromVisit = _safeInt(visit['apartmentId']) > 0
        ? _safeInt(visit['apartmentId'])
        : _safeInt(visit['propertyId']);
    return fromVisit > 0 ? fromVisit : _safeInt(apartment['id']);
  }

  void _openApartmentDetails(
      BuildContext context, Map<String, dynamic> visit, Map<String, dynamic> apartment) {
    final id = _resolveApartmentId(visit, apartment);
    if (id == 0 || !context.mounted) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ApartmentPropertyDetailScreen(propertyId: id),
      ),
    );
  }

  Future<void> _openReschedule(
    BuildContext context,
    Map<String, dynamic> visit,
    Map<String, dynamic> apartment,
    int visitId,
  ) async {
    final id = _resolveApartmentId(visit, apartment);
    if (id == 0 || !context.mounted) return;

    final rawDT       = visit['visitDateTime'] ?? visit['scheduledAt'];
    final initialDate = _extractDate(rawDT) ?? visit['date']?.toString();
    final initialTime = _extractTime(rawDT) ?? visit['time']?.toString();
    final safeVisitId = visitId > 0 ? visitId : null;

    final result = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => VisitSchedulerScreen(
          propertyId:   id,
          propertyType: 'apartment',
          visitId:      safeVisitId,
          initialDate:  initialDate,
          initialTime:  initialTime,
        ),
      ),
    );

    if (result == true) {
      // ignore: unused_result
      ref.invalidate(visitProvider);
    }
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  VISIT CARD
// ─────────────────────────────────────────────────────────────────────────────

class _VisitCard extends StatelessWidget {
  final Map<String, dynamic> visit;
  final Map<String, dynamic> apartment;
  final VoidCallback         onViewDetails;
  final VoidCallback         onReschedule;
  final VoidCallback         onCancel;

  const _VisitCard({
    required this.visit,
    required this.apartment,
    required this.onViewDetails,
    required this.onReschedule,
    required this.onCancel,
  });

  String _formatDate(dynamic raw) {
    if (raw == null) return 'Not scheduled';
    try {
      final dt = DateTime.parse(raw.toString()).toLocal();
      const months = ['Jan','Feb','Mar','Apr','May','Jun',
                      'Jul','Aug','Sep','Oct','Nov','Dec'];
      const days   = ['Mon','Tue','Wed','Thu','Fri','Sat','Sun'];
      return '${days[dt.weekday - 1]}, ${dt.day} ${months[dt.month - 1]} ${dt.year}';
    } catch (_) { return 'Invalid date'; }
  }

  String _formatTime(dynamic raw) {
    if (raw == null) return '';
    try {
      final dt   = DateTime.parse(raw.toString()).toLocal();
      final hour = dt.hour > 12 ? dt.hour - 12 : (dt.hour == 0 ? 12 : dt.hour);
      return '$hour:${dt.minute.toString().padLeft(2, '0')} ${dt.hour >= 12 ? 'PM' : 'AM'}';
    } catch (_) { return ''; }
  }

  @override
  Widget build(BuildContext context) {
    final status    = (visit['status'] ?? 'pending').toString().toLowerCase();
    final isPending = status == 'pending';
    final images    = _parseImages(apartment['images']);
    final imageUrl  = images.isNotEmpty ? images.first : null;
    final title     = _apartmentTitle(apartment);
    final address   = _getAddress(apartment);
    final dateText  = _formatDate(visit['visitDateTime']);
    final timeText  = _formatTime(visit['visitDateTime']);

    return Container(
      decoration: BoxDecoration(
        color:        Colors.white,
        borderRadius: BorderRadius.circular(16),
        border:       Border.all(color: Colors.black.withOpacity(0.07)),
        boxShadow: [
          BoxShadow(
            color:      Colors.black.withOpacity(0.04),
            blurRadius: 10,
            offset:     const Offset(0, 3),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _Thumbnail(imageUrl: imageUrl),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _StatusPill(status: status),
                      const SizedBox(height: 8),
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize:   16,
                          fontWeight: FontWeight.w700,
                          color:      _text,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 5),
                      if (address.isNotEmpty) _AddressRow(address: address),
                    ],
                  ),
                ),
              ],
            ),

            const SizedBox(height: 12),
            _DateTimeRow(dateText: dateText, timeText: timeText),
            const SizedBox(height: 12),

            if (isPending)
              _PendingActions(
                onViewDetails: onViewDetails,
                onReschedule:  onReschedule,
                onCancel:      onCancel,
              )
            else
              _ViewDetailsButton(onPressed: onViewDetails),
          ],
        ),
      ),
    );
  }
}

// ═════════════════════════════════════════════════════════════════════════════
//  SHARED SMALL WIDGETS
// ═════════════════════════════════════════════════════════════════════════════

class _Thumbnail extends StatelessWidget {
  final String? imageUrl;
  const _Thumbnail({this.imageUrl});

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: imageUrl != null
            ? Image.network(
                imageUrl!,
                width:        90,
                height:       90,
                fit:          BoxFit.cover,
                errorBuilder: (_, __, ___) => _placeholder(),
              )
            : _placeholder(),
      );

  Widget _placeholder() => Container(
        width:  90,
        height: 90,
        decoration: BoxDecoration(
          color:        _primaryLight,
          borderRadius: BorderRadius.circular(10),
        ),
        child: const Center(
          child: Icon(Icons.apartment_outlined, size: 32, color: _green),
        ),
      );
}

class _StatusPill extends StatelessWidget {
  final String status;
  const _StatusPill({required this.status});

  @override
  Widget build(BuildContext context) {
    final isPending   = status == 'pending';
    final isCancelled = status == 'cancelled';

    final bg     = isPending   ? const Color(0xFFFFF3E0)
                 : isCancelled ? const Color(0xFFFFEBEE)
                               : const Color(0xFFECFDF5);
    final border = isPending   ? const Color(0xFFFFB74D)
                 : isCancelled ? const Color(0xFFFFCDD2)
                               : const Color(0xFF6EE7B7);
    final color  = isPending   ? const Color(0xFFE65100)
                 : isCancelled ? _red
                               : _green;
    final icon   = isPending   ? Icons.access_time_rounded
                 : isCancelled ? Icons.cancel_outlined
                               : Icons.check_circle_outline_rounded;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color:        bg,
        borderRadius: BorderRadius.circular(20),
        border:       Border.all(color: border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 4),
          Text(
            '${status[0].toUpperCase()}${status.substring(1)}',
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: color),
          ),
        ],
      ),
    );
  }
}

class _AddressRow extends StatelessWidget {
  final String address;
  const _AddressRow({required this.address});

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Icon(Icons.location_on_outlined, size: 13, color: Colors.grey.shade500),
          const SizedBox(width: 3),
          Expanded(
            child: Text(
              address,
              style: TextStyle(
                  fontSize: 11, color: Colors.grey.shade600, fontWeight: FontWeight.w500),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      );
}

class _DateTimeRow extends StatelessWidget {
  final String dateText;
  final String timeText;
  const _DateTimeRow({required this.dateText, required this.timeText});

  @override
  Widget build(BuildContext context) => Container(
        width:   double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color:        const Color(0xFFF3F4F6),
          borderRadius: BorderRadius.circular(10),
          border:       Border.all(color: _border),
        ),
        child: Row(
          children: [
            Icon(Icons.calendar_today_outlined, size: 16, color: Colors.grey.shade700),
            const SizedBox(width: 6),
            Text(
              dateText,
              style: TextStyle(
                  fontSize: 13, fontWeight: FontWeight.w600, color: Colors.grey.shade800),
            ),
            const Spacer(),
            Container(height: 20, width: 1, color: Colors.grey.shade400),
            const Spacer(),
            if (timeText.isNotEmpty) ...[
              Icon(Icons.access_time, size: 16, color: Colors.grey.shade700),
              const SizedBox(width: 6),
              Text(
                timeText,
                style: TextStyle(
                    fontSize: 13, fontWeight: FontWeight.w600, color: Colors.grey.shade800),
              ),
            ],
          ],
        ),
      );
}

class _PendingActions extends StatelessWidget {
  final VoidCallback onViewDetails;
  final VoidCallback onReschedule;
  final VoidCallback onCancel;

  const _PendingActions({
    required this.onViewDetails,
    required this.onReschedule,
    required this.onCancel,
  });

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Expanded(
            child: SizedBox(
              height: 44,
              child: ElevatedButton(
                onPressed: onViewDetails,
                style: ElevatedButton.styleFrom(
                  backgroundColor: _primary,
                  foregroundColor: Colors.white,
                  elevation:       0,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                child: const Text('View Details',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: SizedBox(
              height: 44,
              child: OutlinedButton(
                onPressed: onReschedule,
                style: OutlinedButton.styleFrom(
                  backgroundColor: const Color(0xFFF3F4F6),
                  side:            const BorderSide(color: Color(0xFFCBD5E1)),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                child: const Text('Reschedule',
                    style: TextStyle(
                        fontSize: 13, color: _primary, fontWeight: FontWeight.w600)),
              ),
            ),
          ),
          const SizedBox(width: 8),
          SizedBox(
            height: 44,
            width:  44,
            child: OutlinedButton(
              onPressed: onCancel,
              style: OutlinedButton.styleFrom(
                backgroundColor: const Color(0xFFFFEBEE),
                side:            const BorderSide(color: Color(0xFFFFCDD2)),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                padding: EdgeInsets.zero,
              ),
              child: const Icon(Icons.close_rounded,
                  color: Color(0xFFE53935), size: 20),
            ),
          ),
        ],
      );
}

class _ViewDetailsButton extends StatelessWidget {
  final VoidCallback onPressed;
  const _ViewDetailsButton({required this.onPressed});

  @override
  Widget build(BuildContext context) => SizedBox(
        width:  double.infinity,
        height: 40,
        child: OutlinedButton(
          onPressed: onPressed,
          style: OutlinedButton.styleFrom(
            side:  BorderSide(color: Colors.grey.shade300),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
          child: const Text('View Details',
              style: TextStyle(
                  fontSize: 13, color: Colors.black87, fontWeight: FontWeight.w600)),
        ),
      );
}

// ─────────────────────────────────────────────────────────────────────────────
//  SHARED LIST HEADER
// ─────────────────────────────────────────────────────────────────────────────

Widget _listHeader(String text) => Container(
      width:   double.infinity,
      color:   Colors.white,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Text(
        text,
        style: TextStyle(
          color:      Colors.grey.shade600,
          fontSize:   13,
          fontWeight: FontWeight.w500,
        ),
      ),
    );

// ═════════════════════════════════════════════════════════════════════════════
//  EMPTY STATES
// ═════════════════════════════════════════════════════════════════════════════

class _EmptyShortlist extends StatelessWidget {
  const _EmptyShortlist();

  @override
  Widget build(BuildContext context) => const _EmptyState(
        icon:     Icons.favorite_border,
        title:    'No saved properties',
        subtitle: 'Tap the heart on any listing to save it here.',
      );
}

class _EmptyVisits extends StatelessWidget {
  const _EmptyVisits();

  @override
  Widget build(BuildContext context) => _EmptyState(
        icon:        Icons.calendar_today_outlined,
        title:       'No visits scheduled',
        subtitle:    'Schedule a visit from any property listing.',
        actionLabel: 'Browse Properties',
        onAction:    () => Navigator.pop(context),
      );
}

class _EmptyState extends StatelessWidget {
  final IconData      icon;
  final String        title;
  final String        subtitle;
  final String?       actionLabel;
  final VoidCallback? onAction;

  const _EmptyState({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) => Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width:  80,
              height: 80,
              decoration: const BoxDecoration(color: _primaryLight, shape: BoxShape.circle),
              child: Icon(icon, size: 36, color: _primary),
            ),
            const SizedBox(height: 18),
            Text(title,
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Text(subtitle,
                style: TextStyle(fontSize: 14, color: Colors.grey.shade500)),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: onAction,
                style: ElevatedButton.styleFrom(
                  backgroundColor: _primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 12),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                ),
                child: Text(actionLabel!),
              ),
            ],
          ],
        ),
      );
}

// ═════════════════════════════════════════════════════════════════════════════
//  LOADING / ERROR
// ═════════════════════════════════════════════════════════════════════════════

class _LoadingList extends StatelessWidget {
  const _LoadingList();

  @override
  Widget build(BuildContext context) => ListView.separated(
        padding:          const EdgeInsets.all(16),
        itemCount:        3,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (_, __) => Container(
          height:     100,
          decoration: BoxDecoration(
              color:        Colors.white,
              borderRadius: BorderRadius.circular(16)),
          child: Row(
            children: [
              Container(
                width: 90,
                decoration: BoxDecoration(
                  color: Colors.grey.shade200,
                  borderRadius:
                      const BorderRadius.horizontal(left: Radius.circular(16)),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisAlignment:  MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _shimmer(140, 14),
                    const SizedBox(height: 8),
                    _shimmer(100, 12),
                    const SizedBox(height: 8),
                    _shimmer(80, 12),
                  ],
                ),
              ),
            ],
          ),
        ),
      );

  Widget _shimmer(double w, double h) => Container(
        width:  w,
        height: h,
        decoration: BoxDecoration(
          color:        Colors.grey.shade200,
          borderRadius: BorderRadius.circular(6),
        ),
      );
}

class _ErrorState extends StatelessWidget {
  final String message;
  const _ErrorState({required this.message});

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('😕', style: TextStyle(fontSize: 48)),
              const SizedBox(height: 12),
              const Text('Something went wrong',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              const SizedBox(height: 6),
              Text(message,
                  style: TextStyle(color: Colors.grey.shade500, fontSize: 13),
                  textAlign: TextAlign.center),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: () => Navigator.pop(context),
                style: ElevatedButton.styleFrom(
                    backgroundColor: _primary, foregroundColor: Colors.white),
                child: const Text('Go back'),
              ),
            ],
          ),
        ),
      );
}

// ═════════════════════════════════════════════════════════════════════════════
//  VISIT PROVIDER
// ═════════════════════════════════════════════════════════════════════════════

final visitProvider =
    AsyncNotifierProvider<VisitNotifier, List<dynamic>>(VisitNotifier.new);

class VisitNotifier extends AsyncNotifier<List<dynamic>> {
  @override
  Future<List<dynamic>> build() => _fetch();

  Future<List<dynamic>> _fetch() async {
    final token = await _token();
    if (token == null) return [];

    final res = await http.get(
      Uri.parse('${ApiConstants.baseUrl}/visit/my'),
      headers: {
        'Content-Type':  'application/json',
        'Authorization': 'Bearer $token',
      },
    );

    if (res.statusCode == 200) {
      final data = jsonDecode(res.body);
      return data is List ? data : [];
    }
    return [];
  }

  Future<void> cancelVisit(int visitId) async {
    final token = await _token();
    if (token == null) return;

    await http.patch(
      Uri.parse('${ApiConstants.baseUrl}/visit/$visitId/cancel'),
      headers: {
        'Content-Type':  'application/json',
        'Authorization': 'Bearer $token',
      },
    );
    ref.invalidateSelf();
  }

  Future<String?> _token() async =>
      (await SharedPreferences.getInstance()).getString('token');
}