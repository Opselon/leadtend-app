import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/dashboard/domain/entities/app_notification.dart';

/// Own unread count for the navigation badge. Errors resolve to
/// null (no badge) rather than breaking the shell; the inbox page
/// itself surfaces failures verbatim.
final unreadNotificationCountProvider = FutureProvider.autoDispose<int?>((
  ref,
) async {
  final result = await ref.watch(notificationsRepositoryProvider).unreadCount();
  return result.valueOrNull;
});

final class NotificationInboxState {
  const NotificationInboxState({
    required this.items,
    required this.total,
    required this.unreadTotal,
    required this.unreadOnly,
    this.loadingMore = false,
  });

  final List<AppNotification> items;
  final int total;
  final int unreadTotal;
  final bool unreadOnly;
  final bool loadingMore;

  bool get hasMore => items.length < total;

  NotificationInboxState copyWith({
    List<AppNotification>? items,
    int? total,
    int? unreadTotal,
    bool? unreadOnly,
    bool? loadingMore,
  }) => NotificationInboxState(
    items: items ?? this.items,
    total: total ?? this.total,
    unreadTotal: unreadTotal ?? this.unreadTotal,
    unreadOnly: unreadOnly ?? this.unreadOnly,
    loadingMore: loadingMore ?? this.loadingMore,
  );
}

/// Inbox list state: All/Unread filter, offset pagination and
/// read actions. Server responses are the source of truth for
/// read state and totals — local state only mirrors them.
final notificationInboxProvider =
    AsyncNotifierProvider.autoDispose<
      NotificationInboxController,
      NotificationInboxState
    >(NotificationInboxController.new);

final class NotificationInboxController
    extends AsyncNotifier<NotificationInboxState> {
  bool _unreadOnly = false;

  @override
  Future<NotificationInboxState> build() => _load(unreadOnly: _unreadOnly);

  Future<NotificationInboxState> _load({required bool unreadOnly}) async {
    final result = await ref
        .read(notificationsRepositoryProvider)
        .inbox(unreadOnly: unreadOnly);
    final inbox = result.valueOrNull;
    if (inbox == null) throw result.failureOrNull!;
    return NotificationInboxState(
      items: inbox.items,
      total: inbox.total,
      unreadTotal: inbox.unreadTotal,
      unreadOnly: unreadOnly,
    );
  }

  Future<void> setUnreadOnly(bool unreadOnly) async {
    if (unreadOnly == _unreadOnly && state.hasValue) return;
    _unreadOnly = unreadOnly;
    state = const AsyncLoading();
    state = await AsyncValue.guard(() => _load(unreadOnly: unreadOnly));
  }

  Future<void> refresh() async {
    state = await AsyncValue.guard(() => _load(unreadOnly: _unreadOnly));
    ref.invalidate(unreadNotificationCountProvider);
  }

  /// Returns the failure, or null on success.
  Future<Failure?> loadMore() async {
    final current = state.value;
    if (current == null || !current.hasMore || current.loadingMore) {
      return null;
    }
    state = AsyncData(current.copyWith(loadingMore: true));
    final result = await ref
        .read(notificationsRepositoryProvider)
        .inbox(unreadOnly: current.unreadOnly, offset: current.items.length);
    final inbox = result.valueOrNull;
    if (inbox == null) {
      state = AsyncData(current.copyWith());
      return result.failureOrNull;
    }
    // De-duplicate by id: rows inserted between pages shift offsets.
    final seen = current.items.map((n) => n.id).toSet();
    state = AsyncData(
      current.copyWith(
        items: [
          ...current.items,
          ...inbox.items.where((n) => !seen.contains(n.id)),
        ],
        total: inbox.total,
        unreadTotal: inbox.unreadTotal,
      ),
    );
    return null;
  }

  /// Marks one notification read; the returned row (with the
  /// server's read_at) replaces the local copy. In the Unread
  /// filter the row leaves the list and totals follow the server.
  Future<Failure?> markRead(AppNotification notification) async {
    if (!notification.isUnread) return null;
    final result = await ref
        .read(notificationsRepositoryProvider)
        .markRead(notification.id);
    final updated = result.valueOrNull;
    if (updated == null) return result.failureOrNull;
    final current = state.value;
    if (current != null) {
      state = AsyncData(
        current.copyWith(
          items: current.unreadOnly
              ? current.items.where((n) => n.id != updated.id).toList()
              : [
                  for (final n in current.items)
                    if (n.id == updated.id) updated else n,
                ],
          total: current.unreadOnly && current.total > 0
              ? current.total - 1
              : current.total,
          unreadTotal: current.unreadTotal > 0
              ? current.unreadTotal - 1
              : current.unreadTotal,
        ),
      );
    }
    ref.invalidate(unreadNotificationCountProvider);
    return null;
  }

  Future<Failure?> markAllRead() async {
    final result = await ref
        .read(notificationsRepositoryProvider)
        .markAllRead();
    if (result.valueOrNull == null) return result.failureOrNull;
    // Reload so per-row read_at values are the server's, never a
    // local clock guess.
    state = await AsyncValue.guard(() => _load(unreadOnly: _unreadOnly));
    ref.invalidate(unreadNotificationCountProvider);
    return null;
  }
}
