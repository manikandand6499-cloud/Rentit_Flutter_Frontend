import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import '../repo/like_repo.dart';

final likeRepoProvider = Provider((ref) => LikeRepository());

final likeProvider = StateNotifierProvider<LikeNotifier, AsyncValue<List>>(
  (ref) => LikeNotifier(ref.read(likeRepoProvider)),
);

class LikeNotifier extends StateNotifier<AsyncValue<List>> {
  final LikeRepository repo;

  LikeNotifier(this.repo) : super(const AsyncValue.loading()) {
    loadLikes();
  }

  Future<void> loadLikes() async {
    state = const AsyncValue.loading();
    try {
      final data = await repo.fetchLikes();
      state = AsyncValue.data(data);
    } catch (e, st) {
      state = AsyncValue.error(e, st);
    }
  }

  Future<void> toggle(int id) async {
    final current = state.value ?? [];

    try {
      final liked = await repo.toggleLike(id);

      if (!liked) {
        // Unliked — remove from list immediately (optimistic)
        state = AsyncValue.data(
          current.where((l) => l["property"]["id"] != id).toList(),
        );
      } else {
        // Newly liked — reload to get full property data from server
        await loadLikes();
      }
    } catch (e, st) {
      // Restore previous state on failure
      state = AsyncValue.data(current);
      Error.throwWithStackTrace(e, st);
    }
  }
}