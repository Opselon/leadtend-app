import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/core/domain/bookmark.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Local bookmark persistence port. Bookmarks work signed-out, stay on
/// this device and are never sent to the server.
abstract interface class BookmarkStore {
  Future<List<Bookmark>> load();
  Future<void> save(List<Bookmark> bookmarks);
}

/// SharedPreferences store. The key/format are the original explore
/// ones, so bookmarks saved by older app versions keep loading.
final class SharedPreferencesBookmarkStore implements BookmarkStore {
  const SharedPreferencesBookmarkStore();

  static const storageKey = 'explore.bookmarks.v1';

  @override
  Future<List<Bookmark>> load() async {
    final SharedPreferences prefs;
    try {
      prefs = await SharedPreferences.getInstance();
    } on Object {
      // No storage plugin (tests/web embed): bookmarks degrade to an
      // honest empty list instead of crashing the surface.
      return const [];
    }
    final raw = prefs.getStringList(storageKey) ?? const [];
    final bookmarks = <Bookmark>[];
    for (final entry in raw) {
      try {
        final decoded = jsonDecode(entry);
        if (decoded is Map) {
          final bookmark = Bookmark.fromJson(decoded.cast<String, Object?>());
          if (bookmark != null) bookmarks.add(bookmark);
        }
      } on FormatException {
        // Skip a corrupted entry; never lose the whole list to it.
      }
    }
    return bookmarks;
  }

  @override
  Future<void> save(List<Bookmark> bookmarks) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(storageKey, [
      for (final b in bookmarks) jsonEncode(b.toJson()),
    ]);
  }
}

final bookmarkStoreProvider = Provider<BookmarkStore>(
  (ref) => const SharedPreferencesBookmarkStore(),
);
