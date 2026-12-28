import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/crm_enrichment_jobs/domain/entities/enrichment_job.dart';

/// The provider is only watched after the page's
/// `enrichment_jobs.view` check, so a session without that key (a
/// customer, or manage-without-view) fetches nothing. It is keyed
/// to the active workspace and autoDispose: switching
/// workspace/account rebuilds it and leaving the page drops the
/// staff data entirely. Jobs are never cached offline.
String? _workspaceId(Ref ref) =>
    ref.watch(sessionProvider.select((s) => s?.workspace.id));

const enrichmentJobsPageSize = 50;

final class EnrichmentJobsState {
  const EnrichmentJobsState({
    this.jobs = const [],
    this.total = 0,
    this.statusFilter,
    this.loading = false,
    this.loadingMore = false,
    this.loaded = false,
    this.failure,
  });
  final List<EnrichmentJob> jobs;

  /// Unpaginated server total for the active status filter.
  final int total;

  /// Server-side status filter; null means all statuses.
  final String? statusFilter;
  final bool loading;
  final bool loadingMore;

  /// True once a list load has succeeded in this workspace; a
  /// later refresh failure keeps the loaded jobs visible.
  final bool loaded;
  final Failure? failure;

  bool get hasMore => jobs.length < total;
}

final class EnrichmentJobsNotifier extends Notifier<EnrichmentJobsState> {
  /// Bumped on every rebuild (workspace/account switch), so an
  /// in-flight load or create/patch continuation from the
  /// previous workspace is discarded instead of repopulating the
  /// page with another tenant's jobs.
  int _workspaceGeneration = 0;

  /// Bumped on every list request, so a superseded load (e.g. a
  /// status-filter change racing a load-more) cannot overwrite a
  /// newer one.
  int _loadSequence = 0;

  @override
  EnrichmentJobsState build() {
    _workspaceId(ref);
    _workspaceGeneration++;
    // Lazy: build only runs when the gated page watches this
    // provider. Deferred so the load does not set state during
    // the provider build itself.
    scheduleMicrotask(load);
    return const EnrichmentJobsState(loading: true);
  }

  Future<void> load() => _fetch(append: false);

  Future<void> setStatusFilter(String? status) async {
    if (status == state.statusFilter && state.loaded) return;
    state = EnrichmentJobsState(
      jobs: state.jobs,
      total: state.total,
      statusFilter: status,
      loading: true,
      loaded: state.loaded,
    );
    await _fetch(append: false);
  }

  Future<void> loadMore() async {
    if (state.loading || state.loadingMore || !state.hasMore) return;
    await _fetch(append: true);
  }

  Future<void> _fetch({required bool append}) async {
    final offset = append ? state.jobs.length : 0;
    if (!ref.mounted) return;
    final generation = _workspaceGeneration;
    final sequence = ++_loadSequence;
    final status = state.statusFilter;
    state = EnrichmentJobsState(
      jobs: state.jobs,
      total: state.total,
      statusFilter: status,
      loading: !append,
      loadingMore: append,
      loaded: state.loaded,
    );
    final result = await ref
        .read(enrichmentJobsRepositoryProvider)
        .list(status: status, offset: offset);
    if (!ref.mounted ||
        generation != _workspaceGeneration ||
        sequence != _loadSequence) {
      return;
    }
    result.fold(
      (page) {
        final jobs = append
            ? [
                ...state.jobs,
                for (final job in page.jobs)
                  if (!state.jobs.any((existing) => existing.id == job.id)) job,
              ]
            : page.jobs;
        state = EnrichmentJobsState(
          jobs: jobs,
          total: page.total,
          statusFilter: status,
          loaded: true,
        );
      },
      (failure) => state = EnrichmentJobsState(
        jobs: state.jobs,
        total: state.total,
        statusFilter: status,
        loaded: state.loaded,
        failure: failure,
      ),
    );
  }

  /// Queues a job. On success the first page reloads so the list
  /// keeps the server's priority/created order and total; a
  /// manage-without-view session never watches this provider and
  /// calls the repository directly instead.
  Future<Result<EnrichmentJob>> create(EnrichmentJobInput input) async {
    final generation = _workspaceGeneration;
    final result = await ref
        .read(enrichmentJobsRepositoryProvider)
        .create(input);
    if (!ref.mounted || generation != _workspaceGeneration) return result;
    if (result.isOk) await load();
    return result;
  }

  Future<Result<EnrichmentJob>> patch(
    String id,
    EnrichmentJobPatch patch,
  ) async {
    final generation = _workspaceGeneration;
    final result = await ref
        .read(enrichmentJobsRepositoryProvider)
        .patch(id, patch);
    if (!ref.mounted || generation != _workspaceGeneration) return result;
    result.fold((updated) {
      // The patch response has no joined business_name; keep the
      // one the list already showed. A job patched out of the
      // active status filter leaves the list and the total.
      final leavesFilter =
          state.statusFilter != null && updated.status != state.statusFilter;
      state = EnrichmentJobsState(
        jobs: [
          for (final existing in state.jobs)
            if (existing.id != updated.id)
              existing
            else if (!leavesFilter)
              updated.withBusinessName(existing.businessName),
        ],
        total: leavesFilter && state.total > 0 ? state.total - 1 : state.total,
        statusFilter: state.statusFilter,
        loaded: state.loaded,
        failure: state.failure,
      );
    }, (_) {});
    return result;
  }
}

final enrichmentJobsProvider =
    NotifierProvider.autoDispose<EnrichmentJobsNotifier, EnrichmentJobsState>(
      EnrichmentJobsNotifier.new,
    );
