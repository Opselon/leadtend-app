import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/bookings/bookings.dart';
import 'package:leadtend_app/features/crm_operations/domain/entities/observability_summary.dart';
import 'package:leadtend_app/features/crm_operations/domain/entities/operations.dart';
import 'package:leadtend_app/features/crm_operations/domain/usecases/operations_usecases.dart';

/// Approval-center queue state: loaded pages, server kind filter,
/// client-side status/search over loaded items, and bulk selection.
final class ApprovalQueueState {
  const ApprovalQueueState({
    this.items = const [],
    this.total = 0,
    this.kindFilter,
    this.statusFilter,
    this.query = '',
    this.selection = const {},
    this.loadingMore = false,
    this.loadMoreFailure,
    this.refreshFailure,
  });

  final List<ApprovalItem> items;
  final int total;

  /// Server-side `kind` query parameter (null = all kinds).
  final String? kindFilter;

  /// Client-side only: the API has no status/search parameters.
  final String? statusFilter;
  final String query;
  final Set<ApprovalRef> selection;
  final bool loadingMore;
  final Failure? loadMoreFailure;

  /// Set when a refresh after a confirmed decision failed: the
  /// loaded rows are stale and decisions pause until a retry
  /// refresh succeeds (stale pattern).
  final Failure? refreshFailure;

  bool get hasMore => items.length < total;

  List<ApprovalItem> get visible =>
      filterApprovals(items, status: statusFilter, query: query);

  ApprovalQueueState copyWith({
    List<ApprovalItem>? items,
    int? total,
    String? kindFilter,
    bool clearKindFilter = false,
    String? statusFilter,
    bool clearStatusFilter = false,
    String? query,
    Set<ApprovalRef>? selection,
    bool? loadingMore,
    Failure? loadMoreFailure,
    bool clearLoadMoreFailure = false,
    Failure? refreshFailure,
    bool clearRefreshFailure = false,
  }) => ApprovalQueueState(
    items: items ?? this.items,
    total: total ?? this.total,
    kindFilter: clearKindFilter ? null : kindFilter ?? this.kindFilter,
    statusFilter: clearStatusFilter ? null : statusFilter ?? this.statusFilter,
    query: query ?? this.query,
    selection: selection ?? this.selection,
    loadingMore: loadingMore ?? this.loadingMore,
    loadMoreFailure: clearLoadMoreFailure
        ? null
        : loadMoreFailure ?? this.loadMoreFailure,
    refreshFailure: clearRefreshFailure
        ? null
        : refreshFailure ?? this.refreshFailure,
  );
}

final class ApprovalQueueController
    extends Notifier<AsyncValue<ApprovalQueueState>> {
  int _generation = 0;

  @override
  AsyncValue<ApprovalQueueState> build() {
    // Deferred: refresh() reads `state`, which Riverpod 3 only
    // initializes once build() has returned.
    unawaited(Future.microtask(refresh));
    return const AsyncValue.loading();
  }

  Future<void> refresh() async {
    final generation = ++_generation;
    final previous = state.value;
    if (previous == null) state = const AsyncValue.loading();
    final result = await ref
        .read(operationsRepositoryProvider)
        .approvalQueue(kind: previous?.kindFilter);
    if (generation != _generation || !ref.mounted) return;
    state = result.fold(
      (page) => AsyncValue.data(
        (previous ?? const ApprovalQueueState()).copyWith(
          items: page.items,
          total: page.total,
          // Drop selections that are no longer in the queue (decided
          // elsewhere); keep the rest across pull-to-refresh.
          selection: (previous?.selection ?? const <ApprovalRef>{})
              .where((ref) => page.items.any((item) => item.ref == ref))
              .toSet(),
          loadingMore: false,
          clearLoadMoreFailure: true,
          clearRefreshFailure: true,
        ),
      ),
      // A failed refresh keeps the loaded rows visible but
      // stale (decisions pause in the UI) instead of dropping
      // them; only a first load with nothing to show errors.
      (failure) => previous == null
          ? AsyncValue.error(failure, StackTrace.current)
          : AsyncValue.data(previous.copyWith(refreshFailure: failure)),
    );
  }

  Future<void> setKindFilter(String? kind) async {
    final previous = state.value ?? const ApprovalQueueState();
    if (previous.kindFilter == kind) return;
    state = AsyncValue.data(
      previous.copyWith(
        kindFilter: kind,
        clearKindFilter: kind == null,
        clearStatusFilter: true,
        selection: const {},
      ),
    );
    await refresh();
  }

  void setStatusFilter(String? status) {
    final current = state.value;
    if (current == null) return;
    state = AsyncValue.data(
      current.copyWith(statusFilter: status, clearStatusFilter: status == null),
    );
  }

  void setQuery(String query) {
    final current = state.value;
    if (current == null) return;
    state = AsyncValue.data(current.copyWith(query: query));
  }

  Future<void> loadMore() async {
    final current = state.value;
    if (current == null || current.loadingMore || !current.hasMore) return;
    final generation = _generation;
    state = AsyncValue.data(
      current.copyWith(loadingMore: true, clearLoadMoreFailure: true),
    );
    final result = await ref
        .read(operationsRepositoryProvider)
        .approvalQueue(kind: current.kindFilter, offset: current.items.length);
    if (generation != _generation || !ref.mounted) return;
    final latest = state.value ?? current;
    state = result.fold(
      (page) => AsyncValue.data(
        latest.copyWith(
          items: [...latest.items, ...page.items],
          total: page.total,
          loadingMore: false,
        ),
      ),
      (failure) => AsyncValue.data(
        latest.copyWith(loadingMore: false, loadMoreFailure: failure),
      ),
    );
  }

  void toggleSelection(ApprovalRef ref) {
    final current = state.value;
    if (current == null) return;
    final next = {...current.selection};
    if (!next.remove(ref)) next.add(ref);
    state = AsyncValue.data(current.copyWith(selection: next));
  }

  void selectVisible() {
    final current = state.value;
    if (current == null) return;
    state = AsyncValue.data(
      current.copyWith(
        selection: {
          for (final item in current.visible)
            if (item.isDecidable) item.ref,
        },
      ),
    );
  }

  void clearSelection() {
    final current = state.value;
    if (current == null) return;
    state = AsyncValue.data(current.copyWith(selection: const {}));
  }

  void applyBulkResult(BulkApprovalResult result) {
    final current = state.value;
    if (current == null) return;
    state = AsyncValue.data(
      current.copyWith(
        selection: selectionAfterBulk(current.selection, result),
      ),
    );
  }
}

final approvalQueueProvider =
    NotifierProvider.autoDispose<
      ApprovalQueueController,
      AsyncValue<ApprovalQueueState>
    >(ApprovalQueueController.new);

/// Full review payload for one item, keyed by (kind, id).
final approvalReviewProvider = FutureProvider.autoDispose
    .family<ApprovalReview, ApprovalRef>((ref, item) async {
      final result = await ref
          .watch(operationsRepositoryProvider)
          .approvalReview(item.kind, item.id);
      final review = result.valueOrNull;
      if (review == null) throw result.failureOrNull!;
      return review;
    });

/// Append-only decision history for one item, keyed by (kind, id).
final approvalHistoryProvider = FutureProvider.autoDispose
    .family<List<ApprovalEvent>, ApprovalRef>((ref, item) async {
      final result = await ref
          .watch(operationsRepositoryProvider)
          .approvalHistory(item.kind, item.id);
      final history = result.valueOrNull;
      if (history == null) throw result.failureOrNull!;
      return history;
    });

/// Queue aging summary. Only watched when the session holds
/// `analytics.view`; the endpoint is analytics-scoped.
final approvalAgingProvider = FutureProvider.autoDispose<ApprovalAging>((
  ref,
) async {
  final result = await ref.watch(operationsRepositoryProvider).approvalAging();
  final aging = result.valueOrNull;
  if (aging == null) throw result.failureOrNull!;
  return aging;
});

final tasksProvider = FutureProvider.autoDispose<Page<CrmTask>>((ref) async {
  final result = await ref.watch(operationsRepositoryProvider).tasks();
  final page = result.valueOrNull;
  if (page == null) throw result.failureOrNull!;
  return page;
});

/// Fresh task detail, keyed by id. Watched only by the task
/// detail page, which itself renders only with `tasks.view`.
final taskDetailProvider = FutureProvider.autoDispose.family<CrmTask, String>((
  ref,
  id,
) async {
  final result = await ref.watch(operationsRepositoryProvider).taskDetail(id);
  final task = result.valueOrNull;
  if (task == null) throw result.failureOrNull!;
  return task;
});

/// Trash list state: loaded items, server entity-type filter,
/// and the server-reported restore window (never hardcoded).
final class TrashState {
  const TrashState({
    this.items = const [],
    this.total = 0,
    this.entityType,
    this.restoreWindowDays,
    this.loadingMore = false,
    this.loadMoreFailure,
  });

  final List<TrashItem> items;
  final int total;

  /// Server-side `entity_type` query parameter (null = all types).
  final String? entityType;
  final int? restoreWindowDays;
  final bool loadingMore;
  final Failure? loadMoreFailure;

  bool get hasMore => items.length < total;

  TrashState copyWith({
    List<TrashItem>? items,
    int? total,
    String? entityType,
    bool clearEntityType = false,
    int? restoreWindowDays,
    bool? loadingMore,
    Failure? loadMoreFailure,
    bool clearLoadMoreFailure = false,
  }) => TrashState(
    items: items ?? this.items,
    total: total ?? this.total,
    entityType: clearEntityType ? null : entityType ?? this.entityType,
    restoreWindowDays: restoreWindowDays ?? this.restoreWindowDays,
    loadingMore: loadingMore ?? this.loadingMore,
    loadMoreFailure: clearLoadMoreFailure
        ? null
        : loadMoreFailure ?? this.loadMoreFailure,
  );
}

final class TrashController extends Notifier<AsyncValue<TrashState>> {
  int _generation = 0;

  @override
  AsyncValue<TrashState> build() {
    unawaited(Future.microtask(refresh));
    return const AsyncValue.loading();
  }

  Future<void> refresh() async {
    final generation = ++_generation;
    final previous = state.value;
    if (previous == null) state = const AsyncValue.loading();
    final result = await ref
        .read(operationsRepositoryProvider)
        .trash(entityType: previous?.entityType);
    if (generation != _generation || !ref.mounted) return;
    state = result.fold(
      (page) => AsyncValue.data(
        (previous ?? const TrashState()).copyWith(
          items: page.items,
          total: page.total,
          restoreWindowDays: page.restoreWindowDays,
          loadingMore: false,
          clearLoadMoreFailure: true,
        ),
      ),
      (failure) => AsyncValue.error(failure, StackTrace.current),
    );
  }

  Future<void> setEntityType(String? entityType) async {
    final previous = state.value ?? const TrashState();
    if (previous.entityType == entityType) return;
    state = AsyncValue.data(
      previous.copyWith(
        entityType: entityType,
        clearEntityType: entityType == null,
        items: const [],
        total: 0,
      ),
    );
    await refresh();
  }

  Future<void> loadMore() async {
    final current = state.value;
    if (current == null || current.loadingMore || !current.hasMore) return;
    final generation = _generation;
    state = AsyncValue.data(
      current.copyWith(loadingMore: true, clearLoadMoreFailure: true),
    );
    final result = await ref
        .read(operationsRepositoryProvider)
        .trash(entityType: current.entityType, offset: current.items.length);
    if (generation != _generation || !ref.mounted) return;
    final latest = state.value ?? current;
    state = result.fold(
      (page) => AsyncValue.data(
        latest.copyWith(
          items: [...latest.items, ...page.items],
          total: page.total,
          restoreWindowDays: page.restoreWindowDays,
          loadingMore: false,
        ),
      ),
      (failure) => AsyncValue.data(
        latest.copyWith(loadingMore: false, loadMoreFailure: failure),
      ),
    );
  }

  /// Drops a restored item locally; total follows the server count
  /// minus the one record that just left the trash.
  void removeRestored(TrashItem item) {
    final current = state.value;
    if (current == null) return;
    state = AsyncValue.data(
      current.copyWith(
        items: [
          for (final entry in current.items)
            if (!(entry.id == item.id && entry.entityType == item.entityType))
              entry,
        ],
        total: current.total > 0 ? current.total - 1 : 0,
      ),
    );
  }
}

/// Watched only by the Trash tab (`trash.view`); a session
/// without that permission never builds it and fetches nothing.
final trashProvider =
    NotifierProvider.autoDispose<TrashController, AsyncValue<TrashState>>(
      TrashController.new,
    );

final teamProvider = FutureProvider.autoDispose<List<JsonRecord>>((ref) async {
  final result = await ref.watch(operationsRepositoryProvider).team();
  final team = result.valueOrNull;
  if (team == null) throw result.failureOrNull!;
  return team;
});

final auditLogsProvider = FutureProvider.autoDispose<Page<JsonRecord>>((
  ref,
) async {
  final result = await ref.watch(operationsRepositoryProvider).auditLogs();
  final page = result.valueOrNull;
  if (page == null) throw result.failureOrNull!;
  return page;
});

final aiEngineStatusProvider = FutureProvider.autoDispose<JsonMap>((ref) async {
  final result = await ref.watch(operationsRepositoryProvider).aiEngineStatus();
  final status = result.valueOrNull;
  if (status == null) throw result.failureOrNull!;
  return status;
});

final adminBookingsProvider = FutureProvider.autoDispose<Page<Booking>>((
  ref,
) async {
  final result = await ref.watch(operationsRepositoryProvider).adminBookings();
  final page = result.valueOrNull;
  if (page == null) throw result.failureOrNull!;
  return page;
});

/// Booking availability settings; watched only by the bookings tab
/// (bookings.view), so no fetch happens without the permission.
final bookingSettingsProvider = FutureProvider.autoDispose<BookingSettings>((
  ref,
) async {
  final result = await ref
      .watch(operationsRepositoryProvider)
      .bookingSettings();
  final settings = result.valueOrNull;
  if (settings == null) throw result.failureOrNull!;
  return settings;
});

/// Booking catalog depth; watched only by the bookings
/// tab's Catalog segment (bookings.view), so customers and the
/// default Bookings segment trigger zero catalog fetches.
final bookingStatsProvider = FutureProvider.autoDispose<BookingStats>((
  ref,
) async {
  final result = await ref.watch(operationsRepositoryProvider).bookingStats();
  final stats = result.valueOrNull;
  if (stats == null) throw result.failureOrNull!;
  return stats;
});

final bookingHostsProvider = FutureProvider.autoDispose<List<BookingHost>>((
  ref,
) async {
  final result = await ref.watch(operationsRepositoryProvider).bookingHosts();
  final hosts = result.valueOrNull;
  if (hosts == null) throw result.failureOrNull!;
  return hosts;
});

final bookingEventTypesProvider =
    FutureProvider.autoDispose<List<BookingEventType>>((ref) async {
      final result = await ref
          .watch(operationsRepositoryProvider)
          .bookingEventTypes();
      final eventTypes = result.valueOrNull;
      if (eventTypes == null) throw result.failureOrNull!;
      return eventTypes;
    });

/// Staff invoices; watched only by the invoices tab
/// (payments.view), so customers trigger zero invoice-admin calls.
final adminInvoicesProvider = FutureProvider.autoDispose<Page<AdminInvoice>>((
  ref,
) async {
  final result = await ref.watch(operationsRepositoryProvider).adminInvoices();
  final page = result.valueOrNull;
  if (page == null) throw result.failureOrNull!;
  return page;
});

final pricingAdminProvider = FutureProvider.autoDispose<Page<JsonRecord>>((
  ref,
) async {
  final result = await ref.watch(operationsRepositoryProvider).pricingAdmin();
  final page = result.valueOrNull;
  if (page == null) throw result.failureOrNull!;
  return page;
});

/// Team invitations (`GET /api/v1/team/invitations`, team.manage).
/// Watched only inside the permission-gated section, so read-only
/// staff and customers trigger zero extra fetches.
final invitationsProvider = FutureProvider.autoDispose<List<TeamInvitation>>((
  ref,
) async {
  final result = await ref.watch(operationsRepositoryProvider).invitations();
  final value = result.valueOrNull;
  if (value == null) throw result.failureOrNull!;
  return value;
});

/// Workspace roles (`GET /api/v1/roles`, roles.view).
final rolesProvider = FutureProvider.autoDispose<List<WorkspaceRole>>((
  ref,
) async {
  final result = await ref.watch(operationsRepositoryProvider).roles();
  final value = result.valueOrNull;
  if (value == null) throw result.failureOrNull!;
  return value;
});

/// Plan tiers (`GET /api/v1/pricing-tiers`, pricing.view). One page of
/// 500 covers every marketed service's tiers (server max limit 1000).
final pricingTiersProvider = FutureProvider.autoDispose<Page<JsonRecord>>((
  ref,
) async {
  final result = await ref.watch(operationsRepositoryProvider).pricingTiers();
  final value = result.valueOrNull;
  if (value == null) throw result.failureOrNull!;
  return value;
});

/// Add-on catalog (`GET /api/v1/pricing-addons`, pricing.view).
final pricingAddonsProvider = FutureProvider.autoDispose<Page<JsonRecord>>((
  ref,
) async {
  final result = await ref.watch(operationsRepositoryProvider).pricingAddons();
  final value = result.valueOrNull;
  if (value == null) throw result.failureOrNull!;
  return value;
});

/// Approved pricing ranges (`GET /api/v1/pricing-ranges`, pricing.view).
final pricingRangesProvider = FutureProvider.autoDispose<List<PricingRange>>((
  ref,
) async {
  final result = await ref.watch(operationsRepositoryProvider).pricingRanges();
  final value = result.valueOrNull;
  if (value == null) throw result.failureOrNull!;
  return value;
});

/// One service price, fresh (`GET /api/v1/service-prices/{id}`,
/// pricing.view). Watched only by the detail page after its
/// pricing.view gate, so no-view staff (manage-only included)
/// trigger zero fetches. Live-only, never cached.
final servicePriceDetailProvider = FutureProvider.autoDispose
    .family<JsonRecord, String>((ref, id) async {
      final result = await ref
          .watch(operationsRepositoryProvider)
          .servicePrice(id);
      final value = result.valueOrNull;
      if (value == null) throw result.failureOrNull!;
      return value;
    });

/// One approved pricing range, fresh
/// (`GET /api/v1/pricing-ranges/{id}`, pricing.view). Same
/// gating and live-only rule as [servicePriceDetailProvider].
final pricingRangeDetailProvider = FutureProvider.autoDispose
    .family<PricingRange, String>((ref, id) async {
      final result = await ref
          .watch(operationsRepositoryProvider)
          .pricingRange(id);
      final value = result.valueOrNull;
      if (value == null) throw result.failureOrNull!;
      return value;
    });

/// Recorded staff payments, keyed by status filter ('' = all).
/// Watched only by the payments tab's recorded segment
/// (payments.view), so other segments/customers fetch nothing.
final adminPaymentsProvider = FutureProvider.autoDispose
    .family<Page<AdminPayment>, String>((ref, status) async {
      final result = await ref
          .watch(operationsRepositoryProvider)
          .adminPayments(status: status.isEmpty ? null : status);
      final value = result.valueOrNull;
      if (value == null) throw result.failureOrNull!;
      return value;
    });

/// Staff contracts, keyed by status filter ('' = all). Watched
/// only by the contracts tab (contracts.view).
final adminContractsProvider = FutureProvider.autoDispose
    .family<Page<AdminContract>, String>((ref, status) async {
      final result = await ref
          .watch(operationsRepositoryProvider)
          .adminContracts(status: status.isEmpty ? null : status);
      final value = result.valueOrNull;
      if (value == null) throw result.failureOrNull!;
      return value;
    });

/// Staff conversations, keyed by status filter ('' = all).
/// Watched only by the conversations tab (conversations.view).
final conversationsProvider = FutureProvider.autoDispose
    .family<Page<AdminConversation>, String>((ref, status) async {
      final result = await ref
          .watch(operationsRepositoryProvider)
          .conversations(status: status.isEmpty ? null : status);
      final value = result.valueOrNull;
      if (value == null) throw result.failureOrNull!;
      return value;
    });

/// Recorded messages of one conversation, newest first.
/// Watched only by the conversation detail page.
final conversationMessagesProvider = FutureProvider.autoDispose
    .family<Page<ConversationMessage>, String>((ref, conversationId) async {
      final result = await ref
          .watch(operationsRepositoryProvider)
          .conversationMessages(conversationId);
      final value = result.valueOrNull;
      if (value == null) throw result.failureOrNull!;
      return value;
    });

/// Staff meetings, keyed by status filter ('' = all). Watched
/// only by the meetings tab (meetings.view).
final meetingsProvider = FutureProvider.autoDispose
    .family<Page<AdminMeeting>, String>((ref, status) async {
      final result = await ref
          .watch(operationsRepositoryProvider)
          .meetings(status: status.isEmpty ? null : status);
      final value = result.valueOrNull;
      if (value == null) throw result.failureOrNull!;
      return value;
    });

/// Staff proposals, keyed by status filter ('' = all).
/// Watched only by the proposals tab (proposals.view).
final proposalsProvider = FutureProvider.autoDispose
    .family<Page<AdminProposal>, String>((ref, status) async {
      final result = await ref
          .watch(operationsRepositoryProvider)
          .proposals(status: status.isEmpty ? null : status);
      final value = result.valueOrNull;
      if (value == null) throw result.failureOrNull!;
      return value;
    });

/// Checkout ledger (payments.view + platform admin server-side).
/// Watched only when that segment is selected; a 403 for
/// non-platform staff surfaces as the honest error state.
final checkoutLedgerProvider = FutureProvider.autoDispose<CheckoutLedger>((
  ref,
) async {
  final result = await ref.watch(operationsRepositoryProvider).checkoutLedger();
  final value = result.valueOrNull;
  if (value == null) throw result.failureOrNull!;
  return value;
});

/// Unreconciled webhook events (payments.view + platform admin).
/// Watched only when that segment is selected.
final unreconciledEventsProvider =
    FutureProvider.autoDispose<Page<UnreconciledEvent>>((ref) async {
      final result = await ref
          .watch(operationsRepositoryProvider)
          .unreconciledEvents();
      final value = result.valueOrNull;
      if (value == null) throw result.failureOrNull!;
      return value;
    });

/// Marketed-services catalog (`GET /api/v1/services`,
/// services.view). Watched only by the catalog section,
/// which renders only with that exact key.
final servicesCatalogProvider =
    FutureProvider.autoDispose<List<CatalogService>>((ref) async {
      final result = await ref
          .watch(operationsRepositoryProvider)
          .servicesCatalog();
      final value = result.valueOrNull;
      if (value == null) throw result.failureOrNull!;
      return value;
    });

/// Mail delivery ledger page, keyed by status filter ('' = all).
/// Watched only by the mail tab, which renders only with
/// `mail.view`; a customer or staff session without that key
/// fetches nothing. Live-only, never cached (recipient PII).
final mailOutboxProvider = FutureProvider.autoDispose
    .family<MailOutboxPage, String>((ref, status) async {
      final result = await ref
          .watch(operationsRepositoryProvider)
          .mailOutbox(status: status.isEmpty ? null : status);
      final value = result.valueOrNull;
      if (value == null) throw result.failureOrNull!;
      return value;
    });

/// Platform-admin erasure requests. Watched only by
/// the platform-admin tab section gated on `data.erasure.admin`;
/// without that key nothing is fetched. Live-only, never cached
/// (subject ids and reasons are staff PII).
final adminErasureRequestsProvider =
    FutureProvider.autoDispose<List<AdminErasureRequest>>((ref) async {
      final result = await ref
          .watch(operationsRepositoryProvider)
          .adminErasureRequests();
      final value = result.valueOrNull;
      if (value == null) throw result.failureOrNull!;
      return value;
    });

/// Dead-letter failed-work counts. Watched only by
/// the section gated on `usage.view`; without that key nothing
/// is fetched.
final deadLetterProvider = FutureProvider.autoDispose<DeadLetterSummary>((
  ref,
) async {
  final result = await ref.watch(operationsRepositoryProvider).deadLetter();
  final value = result.valueOrNull;
  if (value == null) throw result.failureOrNull!;
  return value;
});

/// Platform usage totals, keyed by window days.
/// Watched only by the platform-admin section gated on
/// `usage.view`; without that key nothing is fetched.
final platformUsageProvider = FutureProvider.autoDispose
    .family<PlatformUsage, int>((ref, days) async {
      final result = await ref
          .watch(operationsRepositoryProvider)
          .platformUsage(days: days);
      final value = result.valueOrNull;
      if (value == null) throw result.failureOrNull!;
      return value;
    });

/// Observability summary (SLO, error budget, RED rows, gauges,
/// alerts). Watched only by the tab gated on `observability.view`;
/// without that key nothing is fetched. Live-only, never cached.
final observabilitySummaryProvider =
    FutureProvider.autoDispose<ObservabilitySummary>((ref) async {
      final result = await ref
          .watch(operationsRepositoryProvider)
          .observabilitySummary();
      final value = result.valueOrNull;
      if (value == null) throw result.failureOrNull!;
      return value;
    });
