import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/crm_prospecting/domain/entities/prospecting.dart';

/// Providers are only watched after the prospecting permission
/// check, and each tab watches only its own, so a session without
/// the keys fetches nothing and tabs fetch lazily. Search is a
/// user-triggered POST — nothing searches on page open.
///
/// Every provider is keyed to the active workspace: switching
/// workspace or account rebuilds them, so one tenant's prospecting
/// data can never render under another. Data providers are also
/// autoDispose, so leaving the page drops staff data entirely.
String? _workspaceId(Ref ref) =>
    ref.watch(sessionProvider.select((s) => s?.workspace.id));

final providerStatusProvider = FutureProvider.autoDispose<ProviderStatus>((
  ref,
) async {
  _workspaceId(ref);
  final result = await ref
      .watch(prospectingRepositoryProvider)
      .providerStatus();
  return result.fold((status) => status, (failure) => throw failure);
});

final class HistoryLimitNotifier extends Notifier<int> {
  @override
  int build() {
    _workspaceId(ref);
    return 50;
  }

  /// Server clamps to 200; stop asking beyond it.
  void loadMore() {
    if (state < 200) state = (state + 50).clamp(50, 200);
  }
}

final historyLimitProvider = NotifierProvider<HistoryLimitNotifier, int>(
  HistoryLimitNotifier.new,
);

final searchHistoryProvider =
    FutureProvider.autoDispose<List<SearchHistoryEntry>>((ref) async {
      _workspaceId(ref);
      final limit = ref.watch(historyLimitProvider);
      final result = await ref
          .watch(prospectingRepositoryProvider)
          .history(limit: limit);
      return result.fold((entries) => entries, (failure) => throw failure);
    });

/// Search session state: the last input, accumulated results across
/// pages, and the server's next-page token. Reset on workspace
/// switch; never persisted.
final class ProspectingSearchState {
  const ProspectingSearchState({
    this.input,
    this.results = const [],
    this.nextPageToken,
    this.provider = '',
    this.attribution,
    this.loading = false,
    this.failure,
    this.searched = false,
  });
  final ProspectingSearchInput? input;
  final List<PlaceSummary> results;
  final String? nextPageToken;
  final String provider;
  final String? attribution;
  final bool loading;
  final Failure? failure;
  final bool searched;
}

final class ProspectingSearchNotifier extends Notifier<ProspectingSearchState> {
  /// Bumped on every rebuild (workspace/account switch) and every
  /// new request, so an in-flight response from the previous
  /// workspace (or a superseded search) is discarded instead of
  /// repopulating the page with another tenant's results.
  int _generation = 0;

  @override
  ProspectingSearchState build() {
    _workspaceId(ref);
    _generation++;
    return const ProspectingSearchState();
  }

  Future<void> search(ProspectingSearchInput input) async {
    final generation = ++_generation;
    state = ProspectingSearchState(input: input, loading: true);
    final result = await ref.read(prospectingRepositoryProvider).search(input);
    if (generation != _generation) return;
    result.fold(
      (page) => state = ProspectingSearchState(
        input: input,
        results: page.results,
        nextPageToken: page.nextPageToken,
        provider: page.provider,
        attribution: page.attribution,
        searched: true,
      ),
      (failure) => state = ProspectingSearchState(
        input: input,
        failure: failure,
        searched: true,
      ),
    );
  }

  Future<void> loadNextPage() async {
    final current = state;
    final input = current.input;
    final token = current.nextPageToken;
    if (input == null || token == null || current.loading) return;
    final generation = ++_generation;
    state = ProspectingSearchState(
      input: input,
      results: current.results,
      nextPageToken: token,
      provider: current.provider,
      attribution: current.attribution,
      loading: true,
      searched: true,
    );
    final result = await ref
        .read(prospectingRepositoryProvider)
        .search(input.withPageToken(token));
    if (generation != _generation) return;
    result.fold(
      (page) => state = ProspectingSearchState(
        input: input,
        results: [...current.results, ...page.results],
        nextPageToken: page.nextPageToken,
        provider: page.provider,
        attribution: page.attribution ?? current.attribution,
        searched: true,
      ),
      // Keep the results already shown; surface the page failure.
      (failure) => state = ProspectingSearchState(
        input: input,
        results: current.results,
        nextPageToken: token,
        provider: current.provider,
        attribution: current.attribution,
        failure: failure,
        searched: true,
      ),
    );
  }
}

final prospectingSearchProvider =
    NotifierProvider<ProspectingSearchNotifier, ProspectingSearchState>(
      ProspectingSearchNotifier.new,
    );

/// Place ids saved as leads this session (workspace-scoped), so a
/// saved prospect is marked instead of offered again. The server
/// remains the duplicate authority (409).
final class SavedPlacesNotifier extends Notifier<Set<String>> {
  @override
  Set<String> build() {
    _workspaceId(ref);
    return const {};
  }

  void mark(String placeId) => state = {...state, placeId};
}

final savedPlacesProvider = NotifierProvider<SavedPlacesNotifier, Set<String>>(
  SavedPlacesNotifier.new,
);

Failure prospectingFailure(Object error) => error is Failure
    ? error
    : const ServerFailure('Something went wrong. Please try again.');
