import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rentit/feature/visit/VisitRepository.dart';

final visitRepoProvider = Provider((ref) => VisitRepository());

final visitProvider = AsyncNotifierProvider<VisitNotifier, List<dynamic>>(
  VisitNotifier.new,
);

class VisitNotifier extends AsyncNotifier<List<dynamic>> {
  // ✅ CLEAN GETTER (BEST PRACTICE)
  VisitRepository get repo => ref.read(visitRepoProvider);

  @override
  Future<List<dynamic>> build() async {
    return repo.fetchVisits(); // ✅ no late variable
  }

  // 🔄 REFRESH
  Future<void> refreshVisits() async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() => repo.fetchVisits());
  }

  // ❌ CANCEL VISIT
  Future<void> cancelVisit(int id) async {
    await repo.cancelVisit(id);
    await refreshVisits();
  }
}
