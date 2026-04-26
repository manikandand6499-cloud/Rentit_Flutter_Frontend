import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:rentit/feature/like/repo/like_repo.dart' as ApiConstants;
import 'package:rentit/screen/visit_scheduler_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:rentit/feature/like/provider/like_provider.dart';
import 'package:rentit/main/PropertyDetails.dart';

const Color _primary = Color(0xFF0F766E);
const Color _primaryLight = Color(0xFFE1F5EE);
const Color _primaryDark = Color(0xFF085041);

// ─────────────────────────── MY ACTIVITY SCREEN ──────────────────────────────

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
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final likesState = ref.watch(likeProvider);
    final visitsAsync = ref.watch(visitProvider);

    // Count badges
    final shortlistCount = likesState.maybeWhen(
      data: (d) => d.length,
      orElse: () => 0,
    );
    final visitsCount = visitsAsync.maybeWhen(
      data: (d) => d
          .where((v) => (v as Map<String, dynamic>)['status'] == 'pending')
          .length,
      orElse: () => 0,
    );

    return Scaffold(
      backgroundColor: const Color(0xFFF5F6F8),
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0,
        title: const Text(
          "My Activity",
          style: TextStyle(
            fontWeight: FontWeight.bold,
            fontSize: 18,
            color: Colors.black,
          ),
        ),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios, color: Colors.black),
          onPressed: () => Navigator.pop(context),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(52),
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(
              color: const Color(0xFFF0F0F0),
              borderRadius: BorderRadius.circular(12),
            ),
            child: TabBar(
              controller: _tabController,
              indicator: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.08),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              indicatorSize: TabBarIndicatorSize.tab,
              dividerColor: Colors.transparent,
              labelColor: Colors.black,
              unselectedLabelColor: Colors.grey.shade500,
              labelStyle: const TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
              unselectedLabelStyle: const TextStyle(
                fontWeight: FontWeight.w500,
                fontSize: 13,
              ),
              tabs: [
                Tab(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Text("Shortlisted"),
                      if (shortlistCount > 0) ...[
                        const SizedBox(width: 6),
                        _Badge(count: shortlistCount),
                      ],
                    ],
                  ),
                ),
                Tab(
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Text("Visits"),
                      if (visitsCount > 0) ...[
                        const SizedBox(width: 6),
                        _Badge(count: visitsCount, color: _primary),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          // ── Tab 1: Shortlisted ──
          _ShortlistedTab(likesState: likesState, ref: ref),

          // ── Tab 2: Visits ──
          _VisitsTab(visitsAsync: visitsAsync, ref: ref),
        ],
      ),
    );
  }
}

// ─────────────────────────── BADGE ───────────────────────────────────────────

class _Badge extends StatelessWidget {
  final int count;
  final Color color;

  const _Badge({required this.count, this.color = const Color(0xFF0F766E)});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        "$count",
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}

// ─────────────────────────── SHORTLISTED TAB ─────────────────────────────────

class _ShortlistedTab extends StatelessWidget {
  final AsyncValue<List<dynamic>> likesState;
  final WidgetRef ref;

  const _ShortlistedTab({required this.likesState, required this.ref});

  @override
  Widget build(BuildContext context) {
    return likesState.when(
      loading: () => const _LoadingList(),
      error: (e, _) => _ErrorState(message: e.toString()),
      data: (likesRaw) {
        final likes = likesRaw.cast<dynamic>();
        if (likes.isEmpty) return const _EmptyShortlist();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              color: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Text(
                "${likes.length} saved ${likes.length == 1 ? 'property' : 'properties'}",
                style: TextStyle(
                  color: Colors.grey.shade600,
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 4,
                ),
                itemCount: likes.length,
                separatorBuilder: (_, __) => const SizedBox(height: 14),
                itemBuilder: (context, i) {
                  final item = likes[i];
                  final p = (item["property"] ?? item) as Map<String, dynamic>;
                  return _ShortlistCard(
                    property: p,
                    onRemove: () =>
                        ref.read(likeProvider.notifier).toggle(p["id"] as int),
                    onViewDetails: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) =>
                            PropertyDetailScreen(propertyId: p["id"] as int),
                      ),
                    ),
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

// ─────────────────────────── SHORTLIST CARD ──────────────────────────────────

class _ShortlistCard extends StatelessWidget {
  final Map<String, dynamic> property;
  final VoidCallback onRemove;
  final VoidCallback onViewDetails;

  const _ShortlistCard({
    required this.property,
    required this.onRemove,
    required this.onViewDetails,
  });

  String? _fmtRupee(dynamic n) {
    if (n == null) return null;
    final num = double.tryParse(n.toString());
    if (num == null) return null;
    return "₹${num.toStringAsFixed(0).replaceAllMapped(RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'), (m) => '${m[1]},')}";
  }

  List<dynamic> _parseList(dynamic val) {
    if (val == null) return [];
    if (val is List) return val;
    if (val is String) {
      try {
        final parsed = jsonDecode(val);
        if (parsed is List) return parsed;
        if (parsed is Map) return parsed.values.toList();
        return [parsed];
      } catch (_) {
        return [val];
      }
    }
    if (val is Map) return val.values.toList();
    return [];
  }

  String _savedAgo(dynamic createdAt) {
    if (createdAt == null) return "Saved recently";
    try {
      final dt = DateTime.parse(createdAt.toString());
      final diff = DateTime.now().difference(dt);
      if (diff.inDays >= 1)
        return "Saved ${diff.inDays} day${diff.inDays > 1 ? 's' : ''} ago";
      if (diff.inHours >= 1) return "Saved ${diff.inHours}h ago";
      return "Saved just now";
    } catch (_) {
      return "Saved recently";
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = property;
    final images = _parseList(p['images']);
    final imageUrl = images.isNotEmpty ? images[0].toString() : null;
    final title =
        p['propertyName'] ??
        p['propertyType2'] ??
        p['propertyType'] ??
        "Property";
    final address = [
      p['locality'],
      p['city'],
    ].where((e) => e != null && e.toString().isNotEmpty).join(", ");
    final rent = _fmtRupee(p['rent']);
    final savedAgo = _savedAgo(p['createdAt'] ?? p['savedAt']);

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.black.withOpacity(0.07)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Image with overlay
          Stack(
            children: [
              ClipRRect(
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(16),
                ),
                child: imageUrl != null
                    ? Image.network(
                        imageUrl,
                        height: 180,
                        width: double.infinity,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => _placeholder(),
                      )
                    : _placeholder(),
              ),
              // Gradient
              Positioned.fill(
                child: ClipRRect(
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(16),
                  ),
                  child: Container(
                    decoration: const BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Colors.transparent, Colors.black38],
                      ),
                    ),
                  ),
                ),
              ),
              // Saved ago badge
              Positioned(
                top: 10,
                left: 10,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black54,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.access_time,
                        color: Colors.white,
                        size: 11,
                      ),
                      const SizedBox(width: 3),
                      Text(
                        savedAgo,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              // Rent overlay on image bottom
              if (rent != null)
                Positioned(
                  bottom: 10,
                  left: 10,
                  child: Text(
                    "$rent/month",
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      shadows: [Shadow(blurRadius: 4, color: Colors.black54)],
                    ),
                  ),
                ),
            ],
          ),

          // Body
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                if (address.isNotEmpty)
                  Row(
                    children: [
                      const Icon(
                        Icons.location_on_outlined,
                        size: 13,
                        color: _primary,
                      ),
                      const SizedBox(width: 3),
                      Expanded(
                        child: Text(
                          address,
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade600,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 40,
                        child: ElevatedButton(
                          onPressed: onViewDetails,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _primary,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          child: const Text(
                            "View Details",
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    SizedBox(
                      height: 40,
                      child: OutlinedButton.icon(
                        onPressed: onRemove,
                        icon: const Icon(
                          Icons.delete_outline,
                          size: 15,
                          color: Colors.red,
                        ),
                        label: const Text(
                          "Remove",
                          style: TextStyle(fontSize: 13, color: Colors.red),
                        ),
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: Colors.red),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                          padding: const EdgeInsets.symmetric(horizontal: 12),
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

  Widget _placeholder() {
    return Container(
      height: 180,
      width: double.infinity,
      color: Colors.grey.shade200,
      child: const Icon(Icons.home, size: 60, color: Colors.grey),
    );
  }
}

// ─────────────────────────── VISITS TAB ──────────────────────────────────────

class _VisitsTab extends StatelessWidget {
  final AsyncValue<List<dynamic>> visitsAsync;
  final WidgetRef ref;

  const _VisitsTab({required this.visitsAsync, required this.ref});

  @override
  Widget build(BuildContext context) {
    return visitsAsync.when(
      loading: () => const _LoadingList(),
      error: (e, _) => _ErrorState(message: e.toString()),
      data: (visitsRaw) {
        final visits = visitsRaw.map((e) => e as Map<String, dynamic>).toList();
        if (visits.isEmpty) return const _EmptyVisits();

        final active = visits
            .where((v) => v['status'].toString().toLowerCase() == 'pending')
            .length;
        final cancelled = visits
            .where((v) => v['status'] == 'cancelled')
            .length;

        String subtitle = "$active active";
        if (cancelled > 0) subtitle += " · $cancelled cancelled";

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              color: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              child: Text(
                subtitle,
                style: TextStyle(
                  color: Colors.grey.shade600,
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: ListView.separated(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 4,
                ),
                itemCount: visits.length,
                separatorBuilder: (_, __) => const SizedBox(height: 12),
                itemBuilder: (context, i) {
                  final visit = visits[i];
                  final p = (visit['property'] ?? {}) as Map<String, dynamic>;
                  return _VisitCard(
                    visit: visit,
                    property: p,
                    onViewDetails: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => PropertyDetailScreen(
                          propertyId: visit['propertyId'] as int,
                        ),
                      ),
                    ),
                    onReschedule: () async {
                      await Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => VisitSchedulerScreen(
                            propertyId: visit['propertyId'],
                          ),
                        ),
                      );

                      ref.invalidate(
                        visitProvider,
                      ); // 🔥 refresh after reschedule
                    },
                    onCancel: () {
                      ref
                          .read(visitProvider.notifier)
                          .cancelVisit(visit['id'] as int);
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

// ─────────────────────────── VISIT CARD ──────────────────────────────────────

class _VisitCard extends StatelessWidget {
  final Map<String, dynamic> visit;
  final Map<String, dynamic> property;
  final VoidCallback onViewDetails;
  final VoidCallback onReschedule;
  final VoidCallback onCancel;

  const _VisitCard({
    required this.visit,
    required this.property,
    required this.onViewDetails,
    required this.onReschedule,
    required this.onCancel,
  });

  Color _statusColor(String status) {
    switch (status.toLowerCase()) {
      case 'pending':
        return const Color(0xFFFF8C00);
      case 'completed':
        return const Color(0xFF0F766E);
      case 'cancelled':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  IconData _statusIcon(String status) {
    switch (status.toLowerCase()) {
      case 'pending':
        return Icons.access_time;
      case 'completed':
        return Icons.check_circle_outline;
      case 'cancelled':
        return Icons.cancel_outlined;
      default:
        return Icons.info_outline;
    }
  }

  String _capitalize(String s) =>
      s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

  List<dynamic> _parseList(dynamic val) {
    if (val == null) return [];
    if (val is List) return val;
    if (val is String) {
      try {
        final parsed = jsonDecode(val);
        if (parsed is List) return parsed;
        return [parsed];
      } catch (_) {
        return [val];
      }
    }
    return [];
  }

  @override
  Widget build(BuildContext context) {
    final status = (visit['status'] ?? 'pending').toString();
    final title =
        property['propertyName'] ??
        property['propertyType2'] ??
        property['propertyType'] ??
        "Property";
    final address = [
      property['locality'],
      property['city'],
    ].where((e) => e != null && e.toString().isNotEmpty).join(", ");
    final images = _parseList(property['images']);
    final imageUrl = images.isNotEmpty ? images[0].toString() : null;
    String formatDateTime(dynamic dtRaw) {
      if (dtRaw == null) return "Not scheduled";

      try {
        final dt = DateTime.parse(dtRaw.toString());

        final date = "${dt.day}/${dt.month}/${dt.year}";

        final hour = dt.hour > 12 ? dt.hour - 12 : dt.hour;
        final ampm = dt.hour >= 12 ? "PM" : "AM";

        final time = "$hour:${dt.minute.toString().padLeft(2, '0')} $ampm";

        return "$date  •  $time";
      } catch (e) {
        return "Invalid date";
      }
    }

    final dateTimeText = formatDateTime(visit['visitDateTime']);
    final isPending = status.toLowerCase() == 'pending';
    final isCancelled = status.toLowerCase() == 'cancelled';

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.black.withOpacity(0.07)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Status badge
            Row(
              children: [
                Icon(
                  _statusIcon(status),
                  color: _statusColor(status),
                  size: 14,
                ),
                const SizedBox(width: 4),
                Text(
                  _capitalize(status),
                  style: TextStyle(
                    color: _statusColor(status),
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),

            // Property row
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Image
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: imageUrl != null
                      ? Image.network(
                          imageUrl,
                          width: 72,
                          height: 64,
                          fit: BoxFit.cover,
                          errorBuilder: (_, __, ___) => _thumbPlaceholder(),
                        )
                      : _thumbPlaceholder(),
                ),
                const SizedBox(width: 12),

                // Title + address
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      if (address.isNotEmpty)
                        Row(
                          children: [
                            const Icon(
                              Icons.location_on_outlined,
                              size: 12,
                              color: _primary,
                            ),
                            const SizedBox(width: 2),
                            Expanded(
                              child: Text(
                                address,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Colors.grey.shade600,
                                ),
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
            const Divider(height: 1),
            const SizedBox(height: 10),

            // Date & Time
            Row(
              children: [
                const Icon(Icons.access_time, size: 13, color: _primary),
                const SizedBox(width: 4),
                Text(
                  dateTimeText,
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey.shade700,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 12),

            // Action buttons
            if (isPending)
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 38,
                      child: ElevatedButton(
                        onPressed: onViewDetails,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _primary,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        child: const Text(
                          "View Details",
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: SizedBox(
                      height: 38,
                      child: OutlinedButton(
                        onPressed: onReschedule,
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: _primary),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        child: const Text(
                          "Reschedule",
                          style: TextStyle(
                            fontSize: 12,
                            color: _primary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    height: 38,
                    width: 38,
                    child: OutlinedButton(
                      onPressed: onCancel,
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: Colors.grey.shade300),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        padding: EdgeInsets.zero,
                      ),
                      child: const Icon(
                        Icons.cancel_outlined,
                        color: Colors.red,
                        size: 18,
                      ),
                    ),
                  ),
                ],
              )
            else
              SizedBox(
                width: double.infinity,
                height: 38,
                child: OutlinedButton(
                  onPressed: onViewDetails,
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: Colors.grey.shade300),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: const Text(
                    "View Details",
                    style: TextStyle(
                      fontSize: 12,
                      color: Colors.black87,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _thumbPlaceholder() {
    return Container(
      width: 72,
      height: 64,
      decoration: BoxDecoration(
        color: Colors.grey.shade200,
        borderRadius: BorderRadius.circular(10),
      ),
      child: const Icon(Icons.home, size: 28, color: Colors.grey),
    );
  }
}

// ─────────────────────────── PROVIDERS ───────────────────────────────────────

final visitProvider = AsyncNotifierProvider<VisitNotifier, List<dynamic>>(
  VisitNotifier.new,
);

class VisitNotifier extends AsyncNotifier<List<dynamic>> {
  @override
  Future<List<dynamic>> build() async {
    return _fetchVisits();
  }

  Future<List<dynamic>> _fetchVisits() async {
    final token = await _getToken();
    if (token == null) return [];

    final uri = Uri.parse('${ApiConstants.baseUrl}/visit/my');
    final response = await http.get(
      uri,
      headers: {
        'Content-Type': 'application/json',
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
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
    );
    ref.invalidateSelf();
  }

  Future<void> rescheduleVisit(
    int visitId,
    String newDate,
    String newTime,
  ) async {
    final token = await _getToken();
    if (token == null) return;

    await http.patch(
      Uri.parse('${ApiConstants.baseUrl}/visit/$visitId/reschedule'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({'date': newDate, 'time': newTime}),
    );
    ref.invalidateSelf();
  }

  /// Reads the JWT token from SharedPreferences.
  /// Adjust the key to match what your app stores after login.
  Future<String?> _getToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString('token');
  }
}

// ─────────────────────────── EMPTY STATES ────────────────────────────────────

class _EmptyShortlist extends StatelessWidget {
  const _EmptyShortlist();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 80,
            height: 80,
            decoration: const BoxDecoration(
              color: _primaryLight,
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.favorite_border, size: 36, color: _primary),
          ),
          const SizedBox(height: 18),
          const Text(
            "No saved properties",
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Text(
            "Tap the heart on any listing to save it here.",
            style: TextStyle(fontSize: 14, color: Colors.grey.shade500),
          ),
          const SizedBox(height: 24),
          ElevatedButton(
            onPressed: () => Navigator.pop(context),
            style: ElevatedButton.styleFrom(
              backgroundColor: _primary,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: const Text("Browse Properties"),
          ),
        ],
      ),
    );
  }
}

class _EmptyVisits extends StatelessWidget {
  const _EmptyVisits();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 80,
            height: 80,
            decoration: const BoxDecoration(
              color: _primaryLight,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.calendar_today_outlined,
              size: 36,
              color: _primary,
            ),
          ),
          const SizedBox(height: 18),
          const Text(
            "No visits scheduled",
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Text(
            "Schedule a visit from any property listing.",
            style: TextStyle(fontSize: 14, color: Colors.grey.shade500),
          ),
          const SizedBox(height: 24),
          ElevatedButton(
            onPressed: () => Navigator.pop(context),
            style: ElevatedButton.styleFrom(
              backgroundColor: _primary,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            child: const Text("Browse Properties"),
          ),
        ],
      ),
    );
  }
}

// ─────────────────────────── LOADING / ERROR ─────────────────────────────────

class _LoadingList extends StatelessWidget {
  const _LoadingList();

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: 3,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (_, __) => Container(
        height: 100,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            Container(
              width: 90,
              decoration: BoxDecoration(
                color: Colors.grey.shade200,
                borderRadius: const BorderRadius.horizontal(
                  left: Radius.circular(16),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _shimmer(width: 140, height: 14),
                  const SizedBox(height: 8),
                  _shimmer(width: 100, height: 12),
                  const SizedBox(height: 8),
                  _shimmer(width: 80, height: 12),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _shimmer({required double width, required double height}) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: Colors.grey.shade200,
        borderRadius: BorderRadius.circular(6),
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  final String message;
  const _ErrorState({required this.message});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text("😕", style: TextStyle(fontSize: 48)),
            const SizedBox(height: 12),
            const Text(
              "Something went wrong",
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            Text(
              message,
              style: TextStyle(color: Colors.grey.shade500, fontSize: 13),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: () => Navigator.pop(context),
              style: ElevatedButton.styleFrom(
                backgroundColor: _primary,
                foregroundColor: Colors.white,
              ),
              child: const Text("Go back"),
            ),
          ],
        ),
      ),
    );
  }
}
