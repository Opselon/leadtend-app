import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/core/bookmarks/bookmark_store.dart';
import 'package:leadtend_app/core/domain/bookmark.dart';

/// Local bookmarks (services + articles). Works signed-out; never
/// synced. Shared by explore, services and customer surfaces, which
/// is why it lives in core rather than a feature.
final bookmarksProvider = NotifierProvider<BookmarksController, List<Bookmark>>(
  BookmarksController.new,
);

final class BookmarksController extends Notifier<List<Bookmark>> {
  @override
  List<Bookmark> build() {
    unawaited(_load());
    return const [];
  }

  Future<void> _load() async {
    final loaded = await ref.read(bookmarkStoreProvider).load();
    if (!ref.mounted) return;
    // Merge a toggle that raced the initial load instead of letting
    // the stale read overwrite it.
    if (state.isEmpty) {
      state = loaded;
    } else {
      final keys = state.map((b) => b.key).toSet();
      state = [...state, ...loaded.where((b) => !keys.contains(b.key))];
      await ref.read(bookmarkStoreProvider).save(state);
    }
  }

  bool contains(String key) => state.any((b) => b.key == key);

  Future<void> toggle(Bookmark bookmark) async {
    state = contains(bookmark.key)
        ? state.where((b) => b.key != bookmark.key).toList()
        : [bookmark, ...state];
    await ref.read(bookmarkStoreProvider).save(state);
  }

  Future<void> clear() async {
    state = const [];
    await ref.read(bookmarkStoreProvider).save(state);
  }
}
