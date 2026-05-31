import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rentit/feature/visit/VisitRepository.dart';

final visitRepoProvider = Provider((ref) => VisitRepository());

// ── Tenant: visits the logged-in user booked ─────────────────────────────

final visitProvider = AsyncNotifierProvider<VisitNotifier, List<dynamic>>(
  VisitNotifier.new,
);

class VisitNotifier extends AsyncNotifier<List<dynamic>> {
  VisitRepository get _repo => ref.read(visitRepoProvider);

  @override
  Future<List<dynamic>> build() => _repo.fetchVisits();

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() => _repo.fetchVisits());
  }

  Future<void> cancelVisit(int id) async {
    await _repo.cancelVisit(id);
    await refresh();
  }
}

// ── Owner: visits booked on the owner's properties ───────────────────────

final ownerVisitProvider = AsyncNotifierProvider<OwnerVisitNotifier, List<dynamic>>(
  OwnerVisitNotifier.new,
);

class OwnerVisitNotifier extends AsyncNotifier<List<dynamic>> {
  VisitRepository get _repo => ref.read(visitRepoProvider);

  @override
  Future<List<dynamic>> build() => _repo.fetchOwnerVisits();

  Future<void> refresh() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() => _repo.fetchOwnerVisits());
  }
}