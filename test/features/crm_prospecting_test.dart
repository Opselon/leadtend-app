import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/features/auth/domain/entities/session.dart';
import 'package:leadtend_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:leadtend_app/features/crm_prospecting/data/models/prospecting_models.dart';
import 'package:leadtend_app/features/crm_prospecting/domain/entities/prospecting.dart';
import 'package:leadtend_app/features/crm_prospecting/domain/repositories/prospecting_repository.dart';
import 'package:leadtend_app/features/crm_prospecting/domain/usecases/prospecting_usecases.dart';
import 'package:leadtend_app/features/crm_prospecting/presentation/controllers/prospecting_controller.dart';
import 'package:leadtend_app/features/crm_prospecting/presentation/pages/prospecting_page.dart';
import 'package:material_ui/material_ui.dart' hide Page;

final class _FakeProspectingRepository implements ProspectingRepository {
  int providerFetches = 0;
  int searchCalls = 0;
  int detailsCalls = 0;
  int saveCalls = 0;
  int historyFetches = 0;
  bool providerAvailable = true;
  Failure? saveFailure;
  ProspectingSearchInput? lastSearch;
  Completer<void>? searchGate;

  static const place = PlaceSummary(
    placeId: 'place-1',
    name: 'Acme Dental',
    category: 'dentist',
    city: 'Berlin',
    countryCode: 'DE',
    rating: 4.5,
    reviewCount: 120,
    hasWebsite: false,
  );

  @override
  Future<Result<ProviderStatus>> providerStatus() async {
    providerFetches++;
    return Ok(
      providerAvailable
          ? const ProviderStatus(
              provider: 'geoapify',
              attribution: 'Powered by Geoapify',
            )
          : const ProviderStatus(provider: 'unavailable'),
    );
  }

  @override
  Future<Result<ProspectingSearchPage>> search(
    ProspectingSearchInput input,
  ) async {
    searchCalls++;
    lastSearch = input;
    await searchGate?.future;
    return const Ok(
      ProspectingSearchPage(
        results: [place],
        provider: 'geoapify',
        attribution: 'Powered by Geoapify',
      ),
    );
  }

  @override
  Future<Result<PlaceSummary>> placeDetails(String placeId) async {
    detailsCalls++;
    return const Ok(place);
  }

  @override
  Future<Result<SavedProspectLead>> save(
    PlaceSummary place, {
    required String provider,
    String? segment,
    String? notes,
  }) async {
    saveCalls++;
    if (saveFailure != null) return Err(saveFailure!);
    return Ok(
      SavedProspectLead(
        id: 'lead-1',
        businessName: place.name,
        segment: segment ?? place.derivedSegment,
        status: 'new',
        placeId: place.placeId,
      ),
    );
  }

  @override
  Future<Result<List<SearchHistoryEntry>>> history({int limit = 50}) async {
    historyFetches++;
    return Ok([
      SearchHistoryEntry(
        id: 'h1',
        queryText: 'dentist',
        city: 'Berlin',
        country: 'DE',
        provider: 'geoapify',
        resultCount: 7,
        createdAt: DateTime.utc(2026, 12, 28),
      ),
    ]);
  }
}

Widget _harness(
  _FakeProspectingRepository repo, {
  required List<String> permissions,
}) {
  final router = GoRouter(
    initialLocation: '/crm/prospecting',
    routes: [
      GoRoute(
        path: '/crm/prospecting',
        builder: (_, _) => const Scaffold(body: ProspectingPage()),
      ),
    ],
  );
  return ProviderScope(
    retry: noProviderRetry,
    overrides: [
      prospectingRepositoryProvider.overrideWithValue(repo),
      sessionProvider.overrideWithValue(null),
      capabilitiesProvider.overrideWithValue(
        Capabilities(
          roleKey: 'staff',
          roleName: 'Staff',
          permissions: [
            for (final key in permissions)
              GrantedPermission(key: key, scope: 'all'),
          ],
        ),
      ),
    ],
    child: MaterialApp.router(routerConfig: router),
  );
}

void main() {
  group('models (backend contract)', () {
    test('search page, place, provider parse bare objects', () {
      final page = ProspectingModels.searchPage({
        'results': [
          {
            'place_id': 'p1',
            'name': 'Acme',
            'rating': 4.5,
            'review_count': 10,
            'has_website': true,
            'website_url': 'https://example.com',
          },
        ],
        'next_page_token': 'tok',
        'provider': 'google_places',
        'attribution': 'Powered by Google',
      });
      expect(page.results.single.derivedSegment, 'website_upgrade');
      expect(page.nextPageToken, 'tok');
      expect(
        ProspectingModels.providerStatus({'provider': 'unavailable'})
            .isAvailable,
        isFalse,
      );
    });

    test('history entry reads stored request JSON', () {
      final entries = ProspectingModels.history({
        'items': [
          {
            'id': 'h1',
            'query': {
              'query': 'dentist',
              'country': 'DE',
              'city': 'Berlin',
              'category': null,
              'page_token': null,
            },
            'provider': 'geoapify',
            'result_count': 7,
            'created_at': '2026-12-28T00:00:00Z',
          },
        ],
      });
      expect(entries.single.queryText, 'dentist');
      expect(entries.single.city, 'Berlin');
      expect(entries.single.resultCount, 7);
    });

    test('bodies omit empties, uppercase country, never send assignee', () {
      final body = ProspectingModels.searchBody(
        const ProspectingSearchInput(query: ' dentist ', country: 'de'),
      );
      expect(body, {'query': 'dentist', 'country': 'DE'});
      final save = ProspectingModels.saveBody(
        _FakeProspectingRepository.place,
        provider: 'geoapify',
      );
      expect(save.containsKey('assigned_to'), isFalse);
      expect(save.containsKey('notes'), isFalse);
      expect(save['has_website'], isFalse);
    });
  });

  group('validation mirrors backend', () {
    test('empty composed query rejected, category+city accepted', () {
      expect(
        validateProspectingSearch(const ProspectingSearchInput()),
        isNotNull,
      );
      expect(
        validateProspectingSearch(
          const ProspectingSearchInput(category: 'dentist', city: 'Berlin'),
        ),
        isNull,
      );
      expect(
        validateProspectingSearch(
          const ProspectingSearchInput(query: 'x', country: 'DEU'),
        ),
        isNotNull,
      );
    });
  });

  testWidgets('no prospecting keys: renders no-access, fetches nothing', (
    tester,
  ) async {
    final repo = _FakeProspectingRepository();
    await tester.pumpWidget(_harness(repo, permissions: const []));
    await tester.pumpAndSettle();
    expect(find.text('No access'), findsOneWidget);
    expect(repo.providerFetches, 0);
    expect(repo.historyFetches, 0);
    expect(repo.searchCalls, 0);
  });

  testWidgets('history-only: history lazy, no search tab, no search call', (
    tester,
  ) async {
    final repo = _FakeProspectingRepository();
    await tester.pumpWidget(
      _harness(repo, permissions: const [Perm.prospectingHistoryView]),
    );
    await tester.pumpAndSettle();
    expect(find.text('Search history (1)'), findsOneWidget);
    expect(find.text('dentist'), findsOneWidget);
    expect(repo.historyFetches, 1);
    expect(repo.searchCalls, 0);
  });

  testWidgets('search + save flow with exact keys', (tester) async {
    final repo = _FakeProspectingRepository();
    await tester.pumpWidget(
      _harness(
        repo,
        permissions: const [Perm.prospectingSearch, Perm.prospectingSave],
      ),
    );
    await tester.pumpAndSettle();
    expect(repo.historyFetches, 0, reason: 'history tab not opened');
    await tester.enterText(find.byType(TextField).first, 'dentist');
    await tester.ensureVisible(find.widgetWithText(FilledButton, 'Search'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Search'));
    await tester.pumpAndSettle();
    expect(repo.searchCalls, 1);
    expect(find.text('Acme Dental'), findsOneWidget);
    expect(find.text('Powered by Geoapify'), findsWidgets);
    await tester.ensureVisible(find.text('Save as lead').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save as lead').first);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Save as lead').last);
    await tester.pumpAndSettle();
    expect(repo.saveCalls, 1);
    expect(find.text('Saved as lead'), findsOneWidget);
  });

  testWidgets('search without save key offers no save action', (tester) async {
    final repo = _FakeProspectingRepository();
    await tester.pumpWidget(
      _harness(repo, permissions: const [Perm.prospectingSearch]),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'dentist');
    await tester.ensureVisible(find.widgetWithText(FilledButton, 'Search'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Search'));
    await tester.pumpAndSettle();
    expect(find.text('Acme Dental'), findsOneWidget);
    expect(find.text('Save as lead'), findsNothing);
    expect(repo.saveCalls, 0);
  });

  testWidgets('unavailable provider disables search honestly', (tester) async {
    final repo = _FakeProspectingRepository()..providerAvailable = false;
    await tester.pumpWidget(
      _harness(repo, permissions: const [Perm.prospectingSearch]),
    );
    await tester.pumpAndSettle();
    expect(
      find.textContaining('No places provider is configured'),
      findsWidgets,
    );
    final button = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Search'),
    );
    expect(button.onPressed, isNull);
    expect(repo.searchCalls, 0);
  });

  testWidgets('duplicate save error shown verbatim, dialog stays open', (
    tester,
  ) async {
    final repo = _FakeProspectingRepository()
      ..saveFailure = const ServerFailure(
        'This place is already saved in the workspace',
        statusCode: 409,
      );
    await tester.pumpWidget(
      _harness(
        repo,
        permissions: const [Perm.prospectingSearch, Perm.prospectingSave],
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'dentist');
    await tester.ensureVisible(find.widgetWithText(FilledButton, 'Search'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Search'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Save as lead').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save as lead').first);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Save as lead').last);
    await tester.pumpAndSettle();
    expect(
      find.text('This place is already saved in the workspace'),
      findsOneWidget,
    );
    expect(find.text('Saved as lead'), findsNothing);
  });

  test('in-flight search response discarded after workspace switch', () async {
    Session session(String ws) => Session(
      user: const AppUser(id: 'u1', email: 'a@b.c', displayName: 'A'),
      workspace: Workspace(id: ws, name: ws, slug: ws),
      role: 'admin',
      roleKey: 'admin',
      roleName: 'Admin',
      capabilities: const Capabilities.none(),
    );
    final sessionState = NotifierProvider<_SessionNotifier, Session?>(
      () => _SessionNotifier(session('ws-1')),
    );
    final repo = _FakeProspectingRepository()..searchGate = Completer<void>();
    final container = ProviderContainer(
      overrides: [
        prospectingRepositoryProvider.overrideWithValue(repo),
        sessionProvider.overrideWith((ref) => ref.watch(sessionState)),
      ],
    );
    addTearDown(container.dispose);
    final pending = container
        .read(prospectingSearchProvider.notifier)
        .search(const ProspectingSearchInput(query: 'dentist'));
    container.read(sessionState.notifier).set(session('ws-2'));
    repo.searchGate!.complete();
    await pending;
    final state = container.read(prospectingSearchProvider);
    expect(state.results, isEmpty);
    expect(state.searched, isFalse);
  });
}

final class _SessionNotifier extends Notifier<Session?> {
  _SessionNotifier(this._initial);
  final Session? _initial;
  @override
  Session? build() => _initial;
  void set(Session? value) => state = value;
}
