import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart';
import '../repo/like_repo.dart';

final likeRepoProvider = Provider((ref) => LikeRepository());

final likeProvider =
    StateNotifierProvider<LikeNotifier, AsyncValue<List<dynamic>>>(
  (ref) => LikeNotifier(ref.read(likeRepoProvider)),
);

class LikeNotifier
    extends StateNotifier<AsyncValue<List<dynamic>>> {
  final LikeRepository repo;

  LikeNotifier(this.repo)
      : super(const AsyncValue.loading()) {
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
    final current =
        List<Map<String, dynamic>>.from(
      (state.value ?? []).map(
        (e) => Map<String, dynamic>.from(e),
      ),
    );

    try {
      final liked = await repo.toggleLike(id);

      // ✅ If newly liked, reload from server
      if (liked) {
        await loadLikes();
        return;
      }

      // ✅ If unliked, remove safely from local state
      final updated = current.where((item) {
        final property = item['property'];
        final flatmate = item['flatmate'];
        final apartment = item['apartment'];

        // PG property like
        if (property is Map<String, dynamic>) {
          if (property['id'] == id) return false;
        }

        // Flatmate like
        if (flatmate is Map<String, dynamic>) {
          if (flatmate['id'] == id) return false;
        }

        // Apartment like
        if (apartment is Map<String, dynamic>) {
          if (apartment['id'] == id) return false;
        }

        // Direct fallback IDs
        if (item['propertyId'] == id) return false;
        if (item['flatmateId'] == id) return false;
        if (item['apartmentId'] == id) return false;

        return true;
      }).toList();

      state = AsyncValue.data(updated);
    } catch (e, st) {
      // Restore previous state
      state = AsyncValue.data(current);
      Error.throwWithStackTrace(e, st);
    }
  }

  bool isLiked(int id) {
    return state.when(
      data: (likes) {
        for (final raw in likes) {
          final item = Map<String, dynamic>.from(raw);

          final property = item['property'];
          if (property is Map<String, dynamic> &&
              property['id'] == id) {
            return true;
          }

          final flatmate = item['flatmate'];
          if (flatmate is Map<String, dynamic> &&
              flatmate['id'] == id) {
            return true;
          }

          final apartment = item['apartment'];
          if (apartment is Map<String, dynamic> &&
              apartment['id'] == id) {
            return true;
          }

          if (item['propertyId'] == id) return true;
          if (item['flatmateId'] == id) return true;
          if (item['apartmentId'] == id) return true;
        }

        return false;
      },
      loading: () => false,
      error: (_, __) => false,
    );
  }
}