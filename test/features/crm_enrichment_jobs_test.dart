import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/app/shell.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/features/auth/domain/entities/session.dart';
import 'package:leadtend_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:leadtend_app/features/crm_enrichment_jobs/data/models/enrichment_job_models.dart';
import 'package:leadtend_app/features/crm_enrichment_jobs/domain/entities/enrichment_job.dart';
import 'package:leadtend_app/features/crm_enrichment_jobs/domain/repositories/enrichment_jobs_repository.dart';
import 'package:leadtend_app/features/crm_enrichment_jobs/domain/usecases/enrichment_job_usecases.dart';
import 'package:leadtend_app/features/crm_enrichment_jobs/presentation/controllers/enrichment_jobs_controller.dart';
import 'package:leadtend_app/features/crm_enrichment_jobs/presentation/pages/enrichment_jobs_page.dart';
import 'package:material_ui/material_ui.dart' hide Page;

const _leadId = '11111111-1111-1111-1111-111111111111';

/// In-memory stand-in for the backend contract (test fixture
/// only): server-side status filter + pagination + total, one
/// in-flight job per kind/lead, COALESCE patch, attempts bump on
/// patch to running, bare-row create/patch (no business_name).
final class _FakeEnrichmentJobsRepository implements EnrichmentJobsRepository {
  _FakeEnrichmentJobsRepository([List<EnrichmentJob>? seed])
    : jobs = [...?seed];

  final List<EnrichmentJob> jobs;
  int listFetches = 0;
  int createCalls = 0;
  int patchCalls = 0;
  String? lastStatus;
  int? lastOffset;
  EnrichmentJobInput? lastCreate;
  EnrichmentJobPatch? lastPatch;
  Failure? listFailure;
  Failure? createFailure;
  Completer<void>? firstListGate;
  List<EnrichmentJob>? firstListResult;
  var _seq = 0;

  @override
  Future<Result<EnrichmentJobPage>> list({
    String? status,
    int limit = 50,
    int offset = 0,
  }) async {
    listFetches++;
    lastStatus = status;
    lastOffset = offset;
    if (listFetches == 1 && firstListGate != null) {
      await firstListGate!.future;
      final items = firstListResult ?? const <EnrichmentJob>[];
      return Ok(EnrichmentJobPage(jobs: items, total: items.length));
    }
    if (listFailure != null) {
      final failure = listFailure!;
      listFailure = null;
      return Err(failure);
    }
    final filtered = [
      for (final job in jobs)
        if (status == null || job.status == status) job,
    ];
    return Ok(
      EnrichmentJobPage(
        jobs: filtered.skip(offset).take(limit).toList(),
        total: filtered.length,
      ),
    );
  }

  @override
  Future<Result<EnrichmentJob>> create(EnrichmentJobInput input) async {
    createCalls++;
    lastCreate = input;
    if (createFailure != null) return Err(createFailure!);
    final inFlight = jobs.any(
      (j) =>
          j.leadId == input.leadId &&
          j.kind == input.kind &&
          (j.status == 'queued' || j.status == 'running'),
    );
    if (inFlight) {
      return const Err(ServerFailure('duplicate in-flight job'));
    }
    final job = EnrichmentJob(
      id: 'job-${++_seq}',
      workspaceId: 'ws-1',
      leadId: input.leadId,
      kind: input.kind,
      status: 'queued',
      priority: input.priority,
      attempts: 0,
      createdAt: DateTime.utc(2026, 12, 28),
      updatedAt: DateTime.utc(2026, 12, 28),
    );
    jobs.insert(0, job);
    return Ok(job);
  }

  @override
  Future<Result<EnrichmentJob>> patch(
    String id,
    EnrichmentJobPatch patch,
  ) async {
    patchCalls++;
    lastPatch = patch;
    final index = jobs.indexWhere((j) => j.id == id);
    if (index < 0) return const Err(ServerFailure('not found'));
    final old = jobs[index];
    final updated = EnrichmentJob(
      id: old.id,
      workspaceId: old.workspaceId,
      leadId: old.leadId,
      kind: old.kind,
      status: patch.status ?? old.status,
      priority: old.priority,
      attempts: old.attempts + (patch.status == 'running' ? 1 : 0),
      lastError: patch.lastError ?? old.lastError,
      createdAt: old.createdAt,
      updatedAt: DateTime.utc(2026, 12, 28, 1),
    );
    // The stored row keeps its joined name for later list calls;
    // the patch response itself is the bare row.
    jobs[index] = updated.withBusinessName(old.businessName);
    return Ok(updated);
  }
}

EnrichmentJob _job({
  String id = 'job-1',
  String? businessName = 'Acme Dental',
  String kind = 'website_audit',
  String status = 'queued',
  int priority = 10,
  int attempts = 0,
  String? lastError,
}) => EnrichmentJob(
  id: id,
  workspaceId: 'ws-1',
  leadId: _leadId,
  businessName: businessName,
  kind: kind,
  status: status,
  priority: priority,
  attempts: attempts,
  lastError: lastError,
  createdAt: DateTime.utc(2026, 12, 28),
  updatedAt: DateTime.utc(2026, 12, 28),
);

Widget _harness(
  _FakeEnrichmentJobsRepository repo, {
  required List<String> permissions,
}) {
  final router = GoRouter(
    initialLocation: '/crm/enrichment-jobs',
    routes: [
      GoRoute(
        path: '/crm/enrichment-jobs',
        builder: (_, _) => const Scaffold(body: EnrichmentJobsPage()),
      ),
    ],
  );
  return ProviderScope(
    retry: noProviderRetry,
    overrides: [
      enrichmentJobsRepositoryProvider.overrideWithValue(repo),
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

Finder _dialogButton(String text) => find.descendant(
  of: find.byType(AlertDialog),
  matching: find.widgetWithText(FilledButton, text),
);

Finder _dialogField(int index) => find
    .descendant(of: find.byType(AlertDialog), matching: find.byType(TextField))
    .at(index);

void main() {
  group('models (backend contract)', () {
    test('page parses {items,total}, joined business_name, nulls', () {
      final page = EnrichmentJobModels.page({
        'items': [
          {
            'id': 'job-1',
            'workspace_id': 'ws-1',
            'lead_id': _leadId,
            'business_name': 'Acme Dental',
            'kind': 'website_audit',
            'status': 'failed',
            'priority': 5,
            'attempts': 2,
            'last_error': 'timeout',
            'requested_by': null,
            'created_at': '2026-12-27T10:00:00Z',
            'updated_at': '2026-12-28T10:00:00Z',
          },
        ],
        'total': 41,
      });
      expect(page.total, 41);
      expect(page.jobs.single.businessName, 'Acme Dental');
      expect(page.jobs.single.lastError, 'timeout');
      expect(page.jobs.single.requestedBy, isNull);
      expect(page.jobs.single.attempts, 2);
    });

    test('dataJob unwraps {data}; bodies send exact keys only', () {
      final job = EnrichmentJobModels.dataJob({
        'data': {
          'id': 'job-9',
          'workspace_id': 'ws-1',
          'lead_id': _leadId,
          'kind': 'analysis',
          'status': 'queued',
          'priority': 0,
          'attempts': 0,
          'last_error': null,
        },
      });
      expect(job.id, 'job-9');
      expect(job.businessName, isNull);
      expect(
        EnrichmentJobModels.createBody(
          const EnrichmentJobInput(
            leadId: ' $_leadId ',
            kind: 'analysis',
            priority: -3,
          ),
        ),
        {'lead_id': _leadId, 'kind': 'analysis', 'priority': -3},
      );
      expect(
        EnrichmentJobModels.patchBody(
          const EnrichmentJobPatch(status: 'cancelled'),
        ),
        {'status': 'cancelled'},
      );
      expect(
        EnrichmentJobModels.patchBody(
          const EnrichmentJobPatch(lastError: 'boom'),
        ),
        {'last_error': 'boom'},
      );
    });
  });

  group('validation and filtering mirror the contract', () {
    test('create validation: uuid, kind, priority range', () {
      expect(
        validateEnrichmentJobInput(
          const EnrichmentJobInput(leadId: 'nope', kind: 'analysis'),
        ),
        'lead_id must be a valid UUID',
      );
      expect(
        validateEnrichmentJobInput(
          const EnrichmentJobInput(leadId: _leadId, kind: 'skipped'),
        ),
        contains('kind must be one of:'),
      );
      expect(
        validateEnrichmentJobInput(
          const EnrichmentJobInput(
            leadId: _leadId,
            kind: 'analysis',
            priority: 101,
          ),
        ),
        'priority must be between -100 and 100',
      );
      expect(
        validateEnrichmentJobInput(
          const EnrichmentJobInput(leadId: _leadId, kind: 'analysis'),
        ),
        isNull,
      );
    });

    test('patch builder sends only changes; skipped not patchable', () {
      final job = _job(status: 'failed', lastError: 'timeout');
      expect(
        buildEnrichmentJobPatch(
          job,
          status: 'failed',
          lastError: 'timeout',
        ).isEmpty,
        isTrue,
      );
      // Clearing the field never clears the stored error.
      expect(
        buildEnrichmentJobPatch(job, status: 'queued', lastError: '').lastError,
        isNull,
      );
      final changed = buildEnrichmentJobPatch(
        job,
        status: 'queued',
        lastError: 'retrying',
      );
      expect(changed.status, 'queued');
      expect(changed.lastError, 'retrying');
      expect(
        validateEnrichmentJobPatch(const EnrichmentJobPatch(status: 'skipped')),
        contains('status must be one of:'),
      );
      expect(validateEnrichmentJobPatch(const EnrichmentJobPatch()), isNotNull);
    });

    test('search matches business/kind/error over loaded jobs', () {
      final jobs = [
        _job(),
        _job(
          id: 'job-2',
          businessName: 'Beta Clinic',
          kind: 'analysis',
          status: 'failed',
          lastError: 'dns timeout',
        ),
      ];
      expect(filterEnrichmentJobs(jobs, query: 'acme'), [jobs.first]);
      expect(filterEnrichmentJobs(jobs, query: 'dns'), [jobs.last]);
      expect(filterEnrichmentJobs(jobs, query: 'analysis'), [jobs.last]);
      expect(filterEnrichmentJobs(jobs), jobs);
    });

    test('capabilities gate access and CRM inclusion', () {
      Capabilities caps(List<String> keys) => Capabilities(
        roleKey: 'staff',
        roleName: 'Staff',
        permissions: [
          for (final key in keys) GrantedPermission(key: key, scope: 'all'),
        ],
      );
      expect(caps(const []).hasEnrichmentJobsAccess, isFalse);
      expect(
        caps(const [Perm.enrichmentJobsView]).hasEnrichmentJobsAccess,
        isTrue,
      );
      expect(
        caps(const [Perm.enrichmentJobsManage]).hasEnrichmentJobsAccess,
        isTrue,
      );
      expect(caps(const [Perm.enrichmentJobsView]).hasCrmAccess, isTrue);
      expect(
        destinationsFor(caps(const [Perm.enrichmentJobsView]))
            .map((d) => d.path),
        contains('/crm/enrichment-jobs'),
      );
      expect(
        destinationsFor(caps(const [])).map((d) => d.path),
        isNot(contains('/crm/enrichment-jobs')),
      );
    });
  });

  testWidgets('no job keys: renders no-access, fetches nothing', (
    tester,
  ) async {
    final repo = _FakeEnrichmentJobsRepository([_job()]);
    await tester.pumpWidget(_harness(repo, permissions: const []));
    await tester.pumpAndSettle();
    expect(find.text('No access'), findsOneWidget);
    expect(repo.listFetches, 0);
  });

  testWidgets('manage without view: fetches nothing, can queue', (
    tester,
  ) async {
    final repo = _FakeEnrichmentJobsRepository([_job()]);
    await tester.pumpWidget(
      _harness(repo, permissions: const [Perm.enrichmentJobsManage]),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('cannot view the queue'), findsOneWidget);
    expect(repo.listFetches, 0);
    await tester.tap(find.text('Queue job'));
    await tester.pumpAndSettle();
    await tester.enterText(_dialogField(0), _leadId);
    await tester.tap(_dialogButton('Queue job'));
    await tester.pumpAndSettle();
    expect(repo.createCalls, 1);
    expect(repo.listFetches, 0);
  });

  testWidgets('view only: read-only list, no write actions', (tester) async {
    final repo = _FakeEnrichmentJobsRepository([
      _job(),
      _job(
        id: 'job-2',
        businessName: 'Beta Clinic',
        status: 'failed',
        lastError: 'dns timeout',
      ),
    ]);
    await tester.pumpWidget(
      _harness(repo, permissions: const [Perm.enrichmentJobsView]),
    );
    await tester.pumpAndSettle();
    expect(find.text('Acme Dental'), findsOneWidget);
    expect(find.textContaining('cannot queue'), findsOneWidget);
    expect(find.text('Queue job'), findsNothing);
    expect(find.text('Update status'), findsNothing);
    expect(find.textContaining('Last error: dns timeout'), findsOneWidget);
    expect(repo.listFetches, 1);
  });

  testWidgets('status filter is server-side with honest total', (tester) async {
    final repo = _FakeEnrichmentJobsRepository([
      _job(),
      _job(id: 'job-2', businessName: 'Beta Clinic', status: 'failed'),
    ]);
    await tester.pumpWidget(
      _harness(
        repo,
        permissions: const [Perm.enrichmentJobsView, Perm.enrichmentJobsManage],
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Jobs (2)'), findsOneWidget);
    await tester.tap(find.widgetWithText(ChoiceChip, 'Failed'));
    await tester.pumpAndSettle();
    expect(repo.lastStatus, 'failed');
    expect(find.text('Jobs (1)'), findsOneWidget);
    expect(find.text('Beta Clinic'), findsOneWidget);
    expect(find.text('Acme Dental'), findsNothing);
  });

  testWidgets('queue job validates UUID, then reloads page one', (
    tester,
  ) async {
    final repo = _FakeEnrichmentJobsRepository([_job(kind: 'analysis')]);
    await tester.pumpWidget(
      _harness(
        repo,
        permissions: const [Perm.enrichmentJobsView, Perm.enrichmentJobsManage],
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Queue job'));
    await tester.pumpAndSettle();
    await tester.enterText(_dialogField(0), 'not-a-uuid');
    await tester.tap(_dialogButton('Queue job'));
    await tester.pumpAndSettle();
    expect(find.text('lead_id must be a valid UUID'), findsOneWidget);
    expect(repo.createCalls, 0);
    await tester.enterText(_dialogField(0), _leadId);
    await tester.enterText(_dialogField(1), '25');
    await tester.tap(_dialogButton('Queue job'));
    await tester.pumpAndSettle();
    expect(repo.createCalls, 1);
    expect(repo.lastCreate?.priority, 25);
    // Create reloads the first page for server order/total.
    expect(repo.listFetches, 2);
    expect(repo.lastOffset, 0);
    expect(find.text('Jobs (2)'), findsOneWidget);
  });

  testWidgets('duplicate in-flight job error shown verbatim', (tester) async {
    final repo = _FakeEnrichmentJobsRepository([_job()]);
    await tester.pumpWidget(
      _harness(
        repo,
        permissions: const [Perm.enrichmentJobsView, Perm.enrichmentJobsManage],
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Queue job'));
    await tester.pumpAndSettle();
    await tester.enterText(_dialogField(0), _leadId);
    // Default kind is provenance_verification; switch to the
    // in-flight website_audit via the dropdown.
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Website audit').last);
    await tester.pumpAndSettle();
    await tester.tap(_dialogButton('Queue job'));
    await tester.pumpAndSettle();
    expect(find.text('duplicate in-flight job'), findsOneWidget);
  });

  testWidgets('patch to running bumps attempts, keeps business name', (
    tester,
  ) async {
    final repo = _FakeEnrichmentJobsRepository([_job(attempts: 1)]);
    await tester.pumpWidget(
      _harness(
        repo,
        permissions: const [Perm.enrichmentJobsView, Perm.enrichmentJobsManage],
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Update status'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(OutlinedButton, 'Update status'));
    await tester.pumpAndSettle();
    expect(find.text('Update enrichment job'), findsOneWidget);
    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Running').last);
    await tester.pumpAndSettle();
    await tester.tap(_dialogButton('Save'));
    await tester.pumpAndSettle();
    expect(repo.patchCalls, 1);
    expect(repo.lastPatch?.status, 'running');
    expect(repo.lastPatch?.lastError, isNull);
    expect(find.text('Acme Dental'), findsOneWidget);
    expect(find.textContaining('2 attempts'), findsOneWidget);
  });

  testWidgets('empty queue state is honest', (tester) async {
    final repo = _FakeEnrichmentJobsRepository();
    await tester.pumpWidget(
      _harness(
        repo,
        permissions: const [Perm.enrichmentJobsView, Perm.enrichmentJobsManage],
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('No enrichment jobs yet'), findsOneWidget);
    expect(find.text('Jobs (0)'), findsOneWidget);
  });

  testWidgets('list failure shows verbatim error and retry recovers', (
    tester,
  ) async {
    final repo = _FakeEnrichmentJobsRepository([_job()])
      ..listFailure = const ServerFailure('queue is temporarily unavailable');
    await tester.pumpWidget(
      _harness(repo, permissions: const [Perm.enrichmentJobsView]),
    );
    await tester.pumpAndSettle();
    expect(find.text('queue is temporarily unavailable'), findsOneWidget);
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('Acme Dental'), findsOneWidget);
    expect(repo.listFetches, 2);
  });

  test('load-more appends without duplicates, honest hasMore', () async {
    final repo = _FakeEnrichmentJobsRepository([
      for (var i = 0; i < 60; i++)
        _job(id: 'job-$i', businessName: 'Business $i'),
    ]);
    final container = ProviderContainer(
      overrides: [
        enrichmentJobsRepositoryProvider.overrideWithValue(repo),
        sessionProvider.overrideWithValue(null),
      ],
    );
    addTearDown(container.dispose);
    final subscription = container.listen(enrichmentJobsProvider, (_, _) {});
    addTearDown(subscription.close);
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    var state = container.read(enrichmentJobsProvider);
    expect(state.jobs, hasLength(50));
    expect(state.total, 60);
    expect(state.hasMore, isTrue);
    await container.read(enrichmentJobsProvider.notifier).loadMore();
    state = container.read(enrichmentJobsProvider);
    expect(state.jobs, hasLength(60));
    expect(state.jobs.map((j) => j.id).toSet(), hasLength(60));
    expect(state.hasMore, isFalse);
    expect(repo.lastOffset, 50);
  });

  test('stale list response discarded after workspace switch', () async {
    final repo =
        _FakeEnrichmentJobsRepository([
            _job(id: 'job-ws2', businessName: 'Workspace two job'),
          ])
          ..firstListGate = Completer<void>()
          ..firstListResult = [
            _job(id: 'job-ws1', businessName: 'Workspace one job'),
          ];
    final sessionState = NotifierProvider<_SessionNotifier, Session?>(
      () => _SessionNotifier(_session('ws-1')),
    );
    final container = ProviderContainer(
      overrides: [
        enrichmentJobsRepositoryProvider.overrideWithValue(repo),
        sessionProvider.overrideWith((ref) => ref.watch(sessionState)),
      ],
    );
    addTearDown(container.dispose);
    final subscription = container.listen(enrichmentJobsProvider, (_, _) {});
    addTearDown(subscription.close);
    await Future<void>.delayed(Duration.zero);
    expect(repo.listFetches, 1);

    container.read(sessionState.notifier).set(_session('ws-2'));
    expect(container.read(enrichmentJobsProvider).jobs, isEmpty);
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    expect(
      container.read(enrichmentJobsProvider).jobs.single.businessName,
      'Workspace two job',
    );

    repo.firstListGate!.complete();
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    expect(
      container.read(enrichmentJobsProvider).jobs.single.businessName,
      'Workspace two job',
    );
  });
}

Session _session(String ws) => Session(
  user: const AppUser(id: 'u1', email: 'a@b.c', displayName: 'A'),
  workspace: Workspace(id: ws, name: ws, slug: ws),
  role: 'admin',
  roleKey: 'admin',
  roleName: 'Admin',
  capabilities: const Capabilities.none(),
);

final class _SessionNotifier extends Notifier<Session?> {
  _SessionNotifier(this._initial);
  final Session? _initial;
  @override
  Session? build() => _initial;
  void set(Session? value) => state = value;
}
