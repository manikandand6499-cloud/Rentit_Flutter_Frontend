// MyActivityScreen.dart
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:rentit/ViewDetailsPages/Commercial/CommercialPropertyDetails.dart';
import 'package:rentit/feature/like/repo/like_repo.dart' as ApiConstants;
import 'package:rentit/main/PropertyDetails.dart';
import 'package:rentit/main/ViewAllpropertys.dart';
import 'package:rentit/screen/nav/mainnavigationscreen.dart';
import 'package:rentit/screen/visit_scheduler_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:rentit/feature/like/provider/like_provider.dart';
import 'package:rentit/ViewDetailsPages/ApartmentViewDetails/ApartmentPropertyDetails.dart';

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

List<dynamic> _parseList(dynamic val) {
  if (val == null) return [];
  if (val is bool)  return [];
  if (val is List)  return val;
  if (val is Map)   return val.values.toList();
  try {
    final p = jsonDecode(val.toString());
    return p is List ? p : [];
  } catch (_) {
    return [];
  }
}

String _getTitle(Map<String, dynamic> p) {
  if (p['occupation'] != null ||
      p['gender'] != null ||
      p['preferredTenant'] != null) {
    return 'Flatmate';
  }
  if (p['propertyName'] != null ||
      p['roomType'] != null ||
      p['foodIncluded'] != null) {
    return p['propertyName']?.toString() ?? 'PG';
  }
  if (p['commercialPropertyType'] != null ||
      p['shopType'] != null ||
      p['officeType'] != null) {
    return p['commercialPropertyType']?.toString() ?? 'Commercial';
  }
  final parts = <String>[
    if (p['bhkType'] != null)       p['bhkType'].toString(),
    if (p['apartmentType'] != null) p['apartmentType'].toString(),
    if (p['buildingType'] != null)  p['buildingType'].toString(),
  ];
  if (parts.isNotEmpty) return parts.join(' ');
  return 'Property';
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
    final dt   = DateTime.parse(createdAt.toString());
    final diff = DateTime.now().difference(dt);
    if (diff.inDays >= 1) {
      return 'Saved ${diff.inDays} day${diff.inDays > 1 ? 's' : ''} ago';
    }
    if (diff.inHours >= 1) return 'Saved ${diff.inHours}h ago';
    return 'Saved just now';
  } catch (_) {
    return 'Saved recently';
  }
}

int _safeInt(dynamic val) {
  if (val == null) return 0;
  if (val is int)  return val;
  if (val is num)  return val.toInt();
  return int.tryParse(val.toString()) ?? 0;
}

/// Extract "YYYY-MM-DD" from an ISO datetime string.
String? _extractDate(dynamic visitDateTime) {
  if (visitDateTime == null) return null;
  try {
    final dt = DateTime.parse(visitDateTime.toString()).toLocal();
    return '${dt.year}-'
        '${dt.month.toString().padLeft(2, '0')}-'
        '${dt.day.toString().padLeft(2, '0')}';
  } catch (_) {
    return null;
  }
}

/// Extract "HH:mm" 24-hour time from an ISO datetime string.
String? _extractTime(dynamic visitDateTime) {
  if (visitDateTime == null) return null;
  try {
    final dt = DateTime.parse(visitDateTime.toString()).toLocal();
    return '${dt.hour.toString().padLeft(2, '0')}:'
        '${dt.minute.toString().padLeft(2, '0')}';
  } catch (_) {
    return null;
  }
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
    _tabController = TabController(length: 2, vsync: this);
    _tabController.addListener(() {
      if (mounted) setState(() {});
    });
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
        (route) => route.isFirst,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final likesState  = ref.watch(likeProvider);
    final visitsAsync = ref.watch(visitProvider);

    final shortlistCount = likesState.maybeWhen(
      data:   (d) => d.length,
      orElse: () => 0,
    );
    final visitsCount = visitsAsync.maybeWhen(
      data: (d) => d
          .where((v) =>
              (v as Map<String, dynamic>)['status']
                  ?.toString()
                  .toLowerCase() ==
              'pending')
          .length,
      orElse: () => 0,
    );

    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation:       0,
        centerTitle:     false,
        title: const Text(
          'My Activity',
          style: TextStyle(
            fontWeight: FontWeight.w600,
            fontSize:   20,
            color:      Colors.black,
          ),
        ),
        leading: IconButton(
          icon:      const Icon(Icons.arrow_back, size: 22, color: _primary),
          onPressed: _handleBack,
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(56),
          child: Container(
            color:   Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Container(
              height:     40,
              decoration: BoxDecoration(
                color:        const Color(0xFFF0F0F0),
                borderRadius: BorderRadius.circular(10),
              ),
              child: TabBar(
                controller:           _tabController,
                indicatorSize:        TabBarIndicatorSize.tab,
                dividerColor:         Colors.transparent,
                labelColor:           Colors.black,
                unselectedLabelColor: Colors.grey.shade500,
                labelStyle: const TextStyle(
                    fontWeight: FontWeight.w600, fontSize: 13),
                unselectedLabelStyle: const TextStyle(
                    fontWeight: FontWeight.w500, fontSize: 13),
                indicator: BoxDecoration(
                  color:        Colors.white,
                  borderRadius: BorderRadius.circular(8),
                  boxShadow: [
                    BoxShadow(
                      color:      Colors.black.withOpacity(0.10),
                      blurRadius: 4,
                      offset:     const Offset(0, 1),
                    ),
                  ],
                ),
                tabs: [
                  Tab(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Text('Shortlisted'),
                        if (shortlistCount > 0) ...[
                          const SizedBox(width: 6),
                          _CountBadge(
                            count:  shortlistCount,
                            active: _tabController.index == 0,
                          ),
                        ],
                      ],
                    ),
                  ),
                  Tab(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Text('Visits'),
                        if (visitsCount > 0) ...[
                          const SizedBox(width: 6),
                          _CountBadge(
                            count:  visitsCount,
                            active: _tabController.index == 1,
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _ShortlistedTab(likesState: likesState, ref: ref),
          _VisitsTab(visitsAsync: visitsAsync, ref: ref),
        ],
      ),
    );
  }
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
        padding:    const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
          color:        active ? Colors.black : Colors.grey.shade400,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Text(
          '$count',
          style: const TextStyle(
              color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
        ),
      );
}

// ─────────────────────────────────────────────────────────────────────────────
//  SHORTLISTED TAB
// ─────────────────────────────────────────────────────────────────────────────

class _ShortlistedTab extends StatelessWidget {
  final AsyncValue<List<dynamic>> likesState;
  final WidgetRef ref;
  const _ShortlistedTab({required this.likesState, required this.ref});

  @override
  Widget build(BuildContext context) {
    return likesState.when(
      loading: () => const _LoadingList(),
      error:   (e, _) => _ErrorState(message: e.toString()),
      data: (likesRaw) {
        if (likesRaw.isEmpty) return const _EmptyShortlist();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width:   double.infinity,
              color:   Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Text(
                '${likesRaw.length} saved '
                '${likesRaw.length == 1 ? 'property' : 'properties'}',
                style: TextStyle(
                  color:      Colors.grey.shade600,
                  fontSize:   13,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(
                    horizontal: 16, vertical: 12),
                itemCount:        likesRaw.length,
                separatorBuilder: (_, __) => const SizedBox(height: 14),
                itemBuilder: (context, i) {
                  final item = likesRaw[i] as Map<String, dynamic>;

                  final bool isFlatmate =
                      item['flatmate'] != null || item['flatmateId'] != null;

                  final Map<String, dynamic> property = isFlatmate
                      ? Map<String, dynamic>.from(
                          item['flatmate'] as Map<String, dynamic>? ?? {},
                        )
                      : Map<String, dynamic>.from(
                          (item['apartment'] as Map<String, dynamic>?) ??
                              (item['property'] as Map<String, dynamic>?) ??
                              item,
                        );

                  final int propertyId = isFlatmate
                      ? _safeInt(item['flatmateId']) > 0
                          ? _safeInt(item['flatmateId'])
                          : _safeInt(property['id'])
                      : _safeInt(item['apartmentId']) > 0
                          ? _safeInt(item['apartmentId'])
                          : _safeInt(item['propertyId']) > 0
                              ? _safeInt(item['propertyId'])
                              : _safeInt(property['id']);

                  final dynamic savedAt = item['createdAt'] ?? item['savedAt'];

                  return _ShortlistCard(
                    apartment: property,
                    savedAt:   savedAt,
                    onRemove: () =>
                        ref.read(likeProvider.notifier).toggle(propertyId),
                    onViewDetails: () {
                      if (!context.mounted || propertyId == 0) return;
                      if (isFlatmate) {
                        Navigator.pushNamed(
                          context,
                          '/flatmatepropertydetails',
                          arguments: propertyId,
                        );
                      } else {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => ApartmentPropertyDetailScreen(
                              propertyId: propertyId,
                            ),
                          ),
                        );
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
}

// ─────────────────────────────────────────────────────────────────────────────
//  SHORTLIST CARD
// ─────────────────────────────────────────────────────────────────────────────

class _ShortlistCard extends StatelessWidget {
  final Map<String, dynamic> apartment;
  final dynamic              savedAt;
  final VoidCallback         onRemove;
  final VoidCallback         onViewDetails;

  const _ShortlistCard({
    required this.apartment,
    required this.savedAt,
    required this.onRemove,
    required this.onViewDetails,
  });

  @override
  Widget build(BuildContext context) {
    final images   = _parseList(apartment['images']);
    final imageUrl = images.isNotEmpty ? images[0].toString() : null;
    final title    = _getTitle(apartment);
    final address  = _getAddress(apartment);
    final rent     = _formatRent(apartment['expectedRent']);
    final timeAgo  = _savedAgo(savedAt);
    final bhk        = apartment['bhkType']?.toString();
    final furnishing = apartment['furnishing']?.toString();
    final floor      = apartment['floor'];

    return Container(
      decoration: BoxDecoration(
        color:        Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.black.withOpacity(0.10), width: 1),
        boxShadow: [
          BoxShadow(
            color:      Colors.black.withOpacity(0.06),
            blurRadius: 12,
            offset:     const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize:       MainAxisSize.min,
        children: [
          // ── Image ──────────────────────────────────────────────────────
          Stack(
            children: [
              ClipRRect(
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(16)),
                child: imageUrl != null
                    ? Image.network(
                        imageUrl,
                        height:  200,
                        width:   double.infinity,
                        fit:     BoxFit.cover,
                        errorBuilder:   (_, __, ___) => _imgPlaceholder(),
                        loadingBuilder: (_, child, progress) =>
                            progress == null ? child : _imgPlaceholder(),
                      )
                    : _imgPlaceholder(),
              ),
              Positioned.fill(
                child: ClipRRect(
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(16)),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin:  Alignment.topCenter,
                        end:    Alignment.bottomCenter,
                        colors: [
                          Colors.transparent,
                          Colors.transparent,
                          Colors.black.withOpacity(0.55),
                        ],
                        stops: const [0.0, 0.50, 1.0],
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 10, left: 10,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 9, vertical: 5),
                  decoration: BoxDecoration(
                    color:        Colors.black.withOpacity(0.50),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.access_time_rounded,
                          color: Colors.white, size: 12),
                      const SizedBox(width: 4),
                      Text(timeAgo,
                          style: const TextStyle(
                              color:      Colors.white,
                              fontSize:   11,
                              fontWeight: FontWeight.w500)),
                    ],
                  ),
                ),
              ),
              if (images.length > 1)
                Positioned(
                  bottom: 44, left: 12,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 7, vertical: 3),
                    decoration: BoxDecoration(
                        color:        Colors.black54,
                        borderRadius: BorderRadius.circular(20)),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.photo_camera_outlined,
                            size: 11, color: Colors.white),
                        const SizedBox(width: 4),
                        Text('${images.length} photos',
                            style: const TextStyle(
                                color:      Colors.white,
                                fontSize:   10,
                                fontWeight: FontWeight.w600)),
                      ],
                    ),
                  ),
                ),
              if (rent != null)
                Positioned(
                  bottom: 12, left: 14,
                  child: Text(
                    '$rent/month',
                    style: const TextStyle(
                      color:         Colors.white,
                      fontSize:      18,
                      fontWeight:    FontWeight.bold,
                      letterSpacing: 0.2,
                      shadows: [
                        Shadow(
                            blurRadius: 6,
                            color:      Colors.black54,
                            offset:     Offset(0, 1)),
                      ],
                    ),
                  ),
                ),
              Positioned(
                top: 10, right: 10,
                child: GestureDetector(
                  onTap: onRemove,
                  child: Container(
                    width:  36,
                    height: 36,
                    decoration: const BoxDecoration(
                      color: Colors.white, shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                            color:      Colors.black12,
                            blurRadius: 6,
                            offset:     Offset(0, 2)),
                      ],
                    ),
                    child: const Center(
                      child: Icon(Icons.favorite, size: 18, color: _red),
                    ),
                  ),
                ),
              ),
            ],
          ),

          // ── Body ───────────────────────────────────────────────────────
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 13, 14, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize:   16,
                    fontWeight: FontWeight.w800,
                    color:      _text,
                    height:     1.2,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 5),
                if (address.isNotEmpty)
                  Row(
                    children: [
                      const Icon(Icons.location_on_outlined,
                          size: 14, color: _text3),
                      const SizedBox(width: 3),
                      Expanded(
                        child: Text(
                          address,
                          style: const TextStyle(
                              fontSize: 12, color: _text3),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6, runSpacing: 6,
                  children: [
                    if (bhk != null)
                      _infoPill(bhk,
                          bg: const Color(0xFFF3F4F6), color: _text2),
                    if (furnishing != null)
                      _infoPill(furnishing,
                          bg: const Color(0xFFEFF6FF),
                          color: const Color(0xFF3B82F6)),
                    if (floor != null)
                      _infoPill('Floor $floor',
                          bg: const Color(0xFFFFF7ED), color: _orange),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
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
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10)),
                          ),
                          child: const Text('View Details',
                              style: TextStyle(
                                  fontSize:   13,
                                  fontWeight: FontWeight.w700)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    SizedBox(
                      height: 44,
                      child: OutlinedButton.icon(
                        onPressed: onRemove,
                        icon: const Icon(Icons.delete_outline,
                            size: 18, color: Color(0xFFE53935)),
                        label: const Text('Remove',
                            style: TextStyle(
                              fontSize:   13,
                              fontWeight: FontWeight.w600,
                              color:      Color(0xFFE53935),
                            )),
                        style: OutlinedButton.styleFrom(
                          backgroundColor: const Color(0xFFFFEBEE),
                          side: const BorderSide(
                              color: Color(0xFFFFCDD2), width: 1.2),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10)),
                          padding:
                              const EdgeInsets.symmetric(horizontal: 16),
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

  Widget _infoPill(String text,
          {required Color bg, required Color color}) =>
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
            color: bg, borderRadius: BorderRadius.circular(6)),
        child: Text(text,
            style: TextStyle(
                fontSize:   11,
                fontWeight: FontWeight.w600,
                color:      color)),
      );

  Widget _imgPlaceholder() => Container(
        height: 200,
        width:  double.infinity,
        decoration: const BoxDecoration(
          color:        _primaryLight,
          borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
        ),
        child: const Center(
          child: Icon(Icons.apartment_outlined, size: 52, color: _green),
        ),
      );
}

// ─────────────────────────────────────────────────────────────────────────────
//  VISITS TAB
// ─────────────────────────────────────────────────────────────────────────────

class _VisitsTab extends StatelessWidget {
  final AsyncValue<List<dynamic>> visitsAsync;
  final WidgetRef ref;
  const _VisitsTab({required this.visitsAsync, required this.ref});

  @override
  Widget build(BuildContext context) {
    return visitsAsync.when(
      loading: () => const _LoadingList(),
      error:   (e, _) => _ErrorState(message: e.toString()),
      data: (visitsRaw) {
        final visits =
            visitsRaw.map((e) => e as Map<String, dynamic>).toList();
        if (visits.isEmpty) return const _EmptyVisits();

        final active = visits
            .where((v) =>
                v['status']?.toString().toLowerCase() == 'pending')
            .length;
        final cancelled =
            visits.where((v) => v['status'] == 'cancelled').length;

        String subtitle = '$active active';
        if (cancelled > 0) subtitle += ' · $cancelled cancelled';

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width:   double.infinity,
              color:   Colors.white,
              padding: const EdgeInsets.symmetric(
                  horizontal: 16, vertical: 10),
              child: Text(
                subtitle,
                style: TextStyle(
                  color:      Colors.grey.shade600,
                  fontSize:   13,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(
                    horizontal: 16, vertical: 12),
                itemCount:        visits.length,
                separatorBuilder: (_, __) => const SizedBox(height: 12),
                itemBuilder: (context, i) {
                  final visit = visits[i];

                  // property object for address/images
                  final p = (visit['property'] ??
                      visit['apartment'] ??
                      <String, dynamic>{}) as Map<String, dynamic>;

                  final int safeVisitId = _safeInt(visit['id']);

                  return _VisitCard(
                    visit:    visit,
                    property: p,

                    // ── View Details ──────────────────────────────────────
                    onViewDetails: () {
                      final int propId =
                          _safeInt(visit['propertyId']) > 0
                              ? _safeInt(visit['propertyId'])
                              : _safeInt(visit['apartmentId']) > 0
                                  ? _safeInt(visit['apartmentId'])
                                  : _safeInt(p['id']);

                      if (propId == 0 || !context.mounted) return;

                      final String propertyType = (visit['propertyType'] ??
                              p['propertyType'] ??
                              p['propertyType2'] ??
                              p['commercialPropertyType'] ??
                              '')
                          .toString()
                          .trim()
                          .toLowerCase();

                      debugPrint('VISIT PROPERTY TYPE 👉 $propertyType');
                      debugPrint('VISIT PROPERTY ID   👉 $propId');

                      if (propertyType.contains('pg') ||
                          propertyType.contains('hostel') ||
                          propertyType.contains('flatmate')) {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) =>
                                PropertyDetailScreen(propertyId: propId),
                          ),
                        );
                        return;
                      }

                      if (propertyType.contains('commercial') ||
                          p['commercialPropertyType'] != null) {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => CommercialPropertyDetailScreen(
                                propertyId: propId),
                          ),
                        );
                        return;
                      }

                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => ApartmentPropertyDetailScreen(
                              propertyId: propId),
                        ),
                      );
                    },

                    // ── Reschedule ────────────────────────────────────────
                    onReschedule: () async {
                      final int propId =
                          _safeInt(visit['propertyId']) > 0
                              ? _safeInt(visit['propertyId'])
                              : _safeInt(visit['apartmentId']) > 0
                                  ? _safeInt(visit['apartmentId'])
                                  : _safeInt(p['id']);

                      if (propId == 0 || !context.mounted) return;

                      final String propertyType = (visit['propertyType'] ??
                              p['propertyType'] ??
                              p['propertyType2'] ??
                              p['commercialPropertyType'] ??
                              '')
                          .toString()
                          .trim();

                      // Safe visitId: only pass if > 0
                      final int? rescheduleVisitId =
                          safeVisitId > 0 ? safeVisitId : null;

                      // Extract date + time from visitDateTime ISO string
                      String? initialDateStr;
                      String? initialTimeStr;

                      final dynamic rawDT =
                          visit['visitDateTime'] ??
                          visit['scheduledAt'] ??
                          visit['dateTime'];

                      if (rawDT != null) {
                        initialDateStr = _extractDate(rawDT);
                        initialTimeStr = _extractTime(rawDT);
                      } else {
                        // Fallback: separate fields
                        initialDateStr = visit['date']?.toString();
                        initialTimeStr = visit['time']?.toString();
                      }

                      debugPrint('🔁 RESCHEDULE VISIT ID     : $rescheduleVisitId');
                      debugPrint('🔁 RESCHEDULE PROPERTY ID  : $propId');
                      debugPrint('🔁 RESCHEDULE PROPERTY TYPE: $propertyType');
                      debugPrint('🔁 INITIAL DATE            : $initialDateStr');
                      debugPrint('🔁 INITIAL TIME (24h)      : $initialTimeStr');

                      final result = await Navigator.push<bool>(
                        context,
                        MaterialPageRoute(
                          builder: (_) => VisitSchedulerScreen(
                            propertyId:   propId,
                            propertyType: propertyType,
                            visitId:      rescheduleVisitId,
                            initialDate:  initialDateStr,
                            initialTime:  initialTimeStr,
                          ),
                        ),
                      );

                      // Refresh visits list after a successful reschedule
                      if (result == true) {
                        ref.invalidate(visitProvider);
                      }
                    },

                    // ── Cancel ────────────────────────────────────────────
                    onCancel: () {
                      if (safeVisitId > 0) {
                        ref
                            .read(visitProvider.notifier)
                            .cancelVisit(safeVisitId);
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
}

// ─────────────────────────────────────────────────────────────────────────────
//  VISIT CARD
// ─────────────────────────────────────────────────────────────────────────────

class _VisitCard extends StatelessWidget {
  final Map<String, dynamic> visit;
  final Map<String, dynamic> property;
  final VoidCallback         onViewDetails;
  final VoidCallback         onReschedule;
  final VoidCallback         onCancel;

  const _VisitCard({
    required this.visit,
    required this.property,
    required this.onViewDetails,
    required this.onReschedule,
    required this.onCancel,
  });

  String _capitalize(String s) =>
      s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

  String _formatDate(dynamic dtRaw) {
    if (dtRaw == null) return 'Not scheduled';
    try {
      final dt = DateTime.parse(dtRaw.toString()).toLocal();
      const months = [
        'Jan','Feb','Mar','Apr','May','Jun',
        'Jul','Aug','Sep','Oct','Nov','Dec',
      ];
      const days = ['Mon','Tue','Wed','Thu','Fri','Sat','Sun'];
      return '${days[dt.weekday - 1]}, ${dt.day} ${months[dt.month - 1]} ${dt.year}';
    } catch (_) {
      return 'Invalid date';
    }
  }

  String _formatTime(dynamic dtRaw) {
    if (dtRaw == null) return '';
    try {
      final dt   = DateTime.parse(dtRaw.toString()).toLocal();
      final hour = dt.hour > 12
          ? dt.hour - 12
          : (dt.hour == 0 ? 12 : dt.hour);
      final ampm = dt.hour >= 12 ? 'PM' : 'AM';
      return '$hour:${dt.minute.toString().padLeft(2, '0')} $ampm';
    } catch (_) {
      return '';
    }
  }

  @override
  Widget build(BuildContext context) {
    final status    = (visit['status'] ?? 'pending').toString();
    final isPending = status.toLowerCase() == 'pending';

    final rawType = visit['propertyType']?.toString().trim() ?? '';
    final title   = rawType.isNotEmpty ? rawType : _getTitle(property);

    final address  = _getAddress(property);
    final images   = _parseList(property['images']);
    final imageUrl = images.isNotEmpty ? images[0].toString() : null;
    final dateText = _formatDate(visit['visitDateTime']);
    final timeText = _formatTime(visit['visitDateTime']);

    return Container(
      decoration: BoxDecoration(
        color:        Colors.white,
        borderRadius: BorderRadius.circular(16),
        border:       Border.all(color: Colors.black.withOpacity(0.07)),
        boxShadow: [
          BoxShadow(
              color:      Colors.black.withOpacity(0.04),
              blurRadius: 10,
              offset:     const Offset(0, 3)),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Top row ───────────────────────────────────────────────
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: imageUrl != null
                      ? Image.network(
                          imageUrl,
                          width: 90, height: 90, fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => _thumbPlaceholder(),
                        )
                      : _thumbPlaceholder(),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Status pill
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: isPending
                              ? const Color(0xFFFFF3E0)
                              : status.toLowerCase() == 'cancelled'
                                  ? const Color(0xFFFFEBEE)
                                  : const Color(0xFFECFDF5),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: isPending
                                ? const Color(0xFFFFB74D)
                                : status.toLowerCase() == 'cancelled'
                                    ? const Color(0xFFFFCDD2)
                                    : const Color(0xFF6EE7B7),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              isPending
                                  ? Icons.access_time_rounded
                                  : status.toLowerCase() == 'cancelled'
                                      ? Icons.cancel_outlined
                                      : Icons.check_circle_outline_rounded,
                              size:  14,
                              color: isPending
                                  ? const Color(0xFFE65100)
                                  : status.toLowerCase() == 'cancelled'
                                      ? _red
                                      : _green,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              _capitalize(status),
                              style: TextStyle(
                                fontSize:   10,
                                fontWeight: FontWeight.w600,
                                color: isPending
                                    ? const Color(0xFFE65100)
                                    : status.toLowerCase() == 'cancelled'
                                        ? _red
                                        : _green,
                              ),
                            ),
                          ],
                        ),
                      ),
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
                      if (address.isNotEmpty)
                        Row(
                          children: [
                            Icon(Icons.location_on_outlined,
                                size:  13,
                                color: Colors.grey.shade500),
                            const SizedBox(width: 3),
                            Expanded(
                              child: Text(
                                address,
                                style: TextStyle(
                                    fontSize:   11,
                                    color:      Colors.grey.shade600,
                                    fontWeight: FontWeight.w500),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
              ],
            ),

            const SizedBox(height: 12),

            // ── Date/time row ─────────────────────────────────────────
            Container(
              width:   double.infinity,
              padding: const EdgeInsets.symmetric(
                  horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color:        const Color(0xFFF3F4F6),
                borderRadius: BorderRadius.circular(10),
                border:       Border.all(color: _border),
              ),
              child: Row(
                children: [
                  Icon(Icons.calendar_today_outlined,
                      size: 16, color: Colors.grey.shade700),
                  const SizedBox(width: 6),
                  Text(dateText,
                      style: TextStyle(
                          fontSize:   13,
                          fontWeight: FontWeight.w600,
                          color:      Colors.grey.shade800)),
                  const Spacer(),
                  Container(
                      height: 20, width: 1,
                      color: Colors.grey.shade400),
                  const Spacer(),
                  if (timeText.isNotEmpty) ...[
                    Icon(Icons.access_time,
                        size: 16, color: Colors.grey.shade700),
                    const SizedBox(width: 6),
                    Text(timeText,
                        style: TextStyle(
                            fontSize:   13,
                            fontWeight: FontWeight.w600,
                            color:      Colors.grey.shade800)),
                  ],
                  const Spacer(),
                ],
              ),
            ),

            const SizedBox(height: 12),

            // ── Action buttons ────────────────────────────────────────
            if (isPending)
              Row(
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
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10)),
                        ),
                        child: const Text('View Details',
                            style: TextStyle(
                                fontSize:   13,
                                fontWeight: FontWeight.w600)),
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
                          side: const BorderSide(
                              color: Color(0xFFCBD5E1)),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10)),
                        ),
                        child: const Text('Reschedule',
                            style: TextStyle(
                                fontSize:   13,
                                color:      _primary,
                                fontWeight: FontWeight.w600)),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    height: 44, width: 44,
                    child: OutlinedButton(
                      onPressed: onCancel,
                      style: OutlinedButton.styleFrom(
                        backgroundColor: const Color(0xFFFFEBEE),
                        side: const BorderSide(
                            color: Color(0xFFFFCDD2)),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10)),
                        padding: EdgeInsets.zero,
                      ),
                      child: const Icon(Icons.close_rounded,
                          color: Color(0xFFE53935), size: 20),
                    ),
                  ),
                ],
              )
            else
              SizedBox(
                width:  double.infinity,
                height: 40,
                child: OutlinedButton(
                  onPressed: onViewDetails,
                  style: OutlinedButton.styleFrom(
                    side:  BorderSide(color: Colors.grey.shade300),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                  ),
                  child: const Text('View Details',
                      style: TextStyle(
                          fontSize:   13,
                          color:      Colors.black87,
                          fontWeight: FontWeight.w600)),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _thumbPlaceholder() => Container(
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

// ─────────────────────────────────────────────────────────────────────────────
//  VISIT PROVIDER
// ─────────────────────────────────────────────────────────────────────────────

final visitProvider = AsyncNotifierProvider<VisitNotifier, List<dynamic>>(
  VisitNotifier.new,
);

class VisitNotifier extends AsyncNotifier<List<dynamic>> {
  @override
  Future<List<dynamic>> build() => _fetchVisits();

  Future<List<dynamic>> _fetchVisits() async {
    final token = await _getToken();
    if (token == null) return [];

    final response = await http.get(
      Uri.parse('${ApiConstants.baseUrl}/visit/my'),
      headers: {
        'Content-Type':  'application/json',
        'Authorization': 'Bearer $token',
      },
    );

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);
      return data is List ? data : [];
    }

    return [];
  }

  Future<void> cancelVisit(int visitId) async {
    final token = await _getToken();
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

  Future<void> rescheduleVisit(
      int visitId, String newDate, String newTime) async {
    final token = await _getToken();
    if (token == null) return;

    await http.patch(
      Uri.parse('${ApiConstants.baseUrl}/visit/$visitId/reschedule'),
      headers: {
        'Content-Type':  'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({'date': newDate, 'time': newTime}),
    );

    ref.invalidateSelf();
  }

  Future<String?> _getToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('token');
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  EMPTY STATES
// ─────────────────────────────────────────────────────────────────────────────

class _EmptyShortlist extends StatelessWidget {
  const _EmptyShortlist();

  @override
  Widget build(BuildContext context) => Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width:  80, height: 80,
              decoration: const BoxDecoration(
                  color: _primaryLight, shape: BoxShape.circle),
              child: const Icon(Icons.favorite_border,
                  size: 36, color: _primary),
            ),
            const SizedBox(height: 18),
            const Text('No saved properties',
                style: TextStyle(
                    fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Text(
              'Tap the heart on any listing to save it here.',
              style: TextStyle(
                  fontSize: 14, color: Colors.grey.shade500),
            ),
            const SizedBox(height: 24),
          ],
        ),
      );
}

class _EmptyVisits extends StatelessWidget {
  const _EmptyVisits();

  @override
  Widget build(BuildContext context) => Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width:  80, height: 80,
              decoration: const BoxDecoration(
                  color: _primaryLight, shape: BoxShape.circle),
              child: const Icon(Icons.calendar_today_outlined,
                  size: 36, color: _primary),
            ),
            const SizedBox(height: 18),
            const Text('No visits scheduled',
                style: TextStyle(
                    fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Text(
              'Schedule a visit from any property listing.',
              style: TextStyle(
                  fontSize: 14, color: Colors.grey.shade500),
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: () => Navigator.pop(context),
              style: ElevatedButton.styleFrom(
                backgroundColor: _primary,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                    horizontal: 28, vertical: 12),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10)),
              ),
              child: const Text('Browse Properties'),
            ),
          ],
        ),
      );
}

// ─────────────────────────────────────────────────────────────────────────────
//  LOADING / ERROR
// ─────────────────────────────────────────────────────────────────────────────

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
                  color:        Colors.grey.shade200,
                  borderRadius: const BorderRadius.horizontal(
                      left: Radius.circular(16)),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisAlignment:  MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _shimmer(width: 140, height: 14),
                    const SizedBox(height: 8),
                    _shimmer(width: 100, height: 12),
                    const SizedBox(height: 8),
                    _shimmer(width: 80,  height: 12),
                  ],
                ),
              ),
            ],
          ),
        ),
      );

  Widget _shimmer({required double width, required double height}) =>
      Container(
        width:  width,
        height: height,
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
                  style: TextStyle(
                      fontSize: 16, fontWeight: FontWeight.bold)),
              const SizedBox(height: 6),
              Text(message,
                  style: TextStyle(
                      color: Colors.grey.shade500, fontSize: 13),
                  textAlign: TextAlign.center),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: () => Navigator.pop(context),
                style: ElevatedButton.styleFrom(
                    backgroundColor: _primary,
                    foregroundColor: Colors.white),
                child: const Text('Go back'),
              ),
            ],
          ),
        ),
      );
}