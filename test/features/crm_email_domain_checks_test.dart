// Wave 33: email domain checks (3 backend operations).
// Payload-contract tests capture the exact method/path/body
// the real repository emits; widget tests prove the page
// fetches nothing without email_domain_checks.view, write
// actions render only with email_domain_checks.manage, the
// record/edit/delete flows refresh only after server
// confirmation, server errors are verbatim, and stale
// responses are discarded after a workspace switch.
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/app/shell.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/network/api_client.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/storage/secure_cookie_store.dart';
import 'package:leadtend_app/features/auth/domain/entities/session.dart';
import 'package:leadtend_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:leadtend_app/features/crm_email_domain_checks/data/datasources/email_domain_checks_remote_datasource.dart';
import 'package:leadtend_app/features/crm_email_domain_checks/data/models/email_domain_check_models.dart';
import 'package:leadtend_app/features/crm_email_domain_checks/data/repositories/email_domain_checks_repository_impl.dart';
import 'package:leadtend_app/features/crm_email_domain_checks/domain/entities/email_domain_check.dart';
import 'package:leadtend_app/features/crm_email_domain_checks/domain/repositories/email_domain_checks_repository.dart';
import 'package:leadtend_app/features/crm_email_domain_checks/domain/usecases/email_domain_check_usecases.dart';
import 'package:leadtend_app/features/crm_email_domain_checks/presentation/controllers/email_domain_checks_controller.dart';
import 'package:leadtend_app/features/crm_email_domain_checks/presentation/pages/email_domain_checks_page.dart';
import 'package:material_ui/material_ui.dart' hide Page;

final class _CaptureAdapter implements HttpClientAdapter {
  final List<(String, String, Object?)> calls = [];
  Object? responseBody = const <String, Object?>{};
  int statusCode = 200;

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    calls.add((options.method, options.uri.toString(), options.data));
    return ResponseBody.fromString(
      statusCode == 204 ? '' : jsonEncode(responseBody),
      statusCode,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

EmailDomainChecksRepositoryImpl _repo(_CaptureAdapter adapter) {
  final dio = Dio(
    BaseOptions(
      baseUrl: 'https://api.example.test',
      validateStatus: (_) => true,
    ),
  );
  dio.httpClientAdapter = adapter;
  return EmailDomainChecksRepositoryImpl(
    EmailDomainChecksRemoteDataSource(
      ApiClient(cookieStore: SecureCookieStore(), dio: dio),
    ),
  );
}

const _checkJson = <String, Object?>{
  'id': 'edc-1',
  'workspace_id': 'ws-1',
  'domain': 'example.com',
  'spf_status': 'configured',
  'dkim_status': 'missing',
  'dmarc_status': 'unknown',
  'notes': null,
  'checked_by': 'user-1',
  'checked_at': '2026-12-28T10:00:00Z',
  'configured_count': 1,
  'created_at': '2026-12-27T10:00:00Z',
  'updated_at': '2026-12-28T10:00:00Z',
};

/// In-memory stand-in for the backend contract (test fixture
/// only): upsert by lower-cased domain with full replace,
/// configured_count derived, checked_at set only when a
/// status is not unknown, delete by id.
final class _FakeRepository implements EmailDomainChecksRepository {
  _FakeRepository([List<EmailDomainCheck>? seed]) : checks = [...?seed];

  final List<EmailDomainCheck> checks;
  List<String> checklist = const [];
  int listFetches = 0;
  int recordCalls = 0;
  int deleteCalls = 0;
  EmailDomainCheckInput? lastRecord;
  String? lastDeleteId;
  Failure? listFailure;
  Failure? recordFailure;
  Failure? deleteFailure;
  Completer<void>? firstListGate;
  List<EmailDomainCheck>? firstListResult;
  Completer<void>? recordGate;
  var _seq = 100;

  @override
  Future<Result<EmailDomainCheckList>> list() async {
    listFetches++;
    if (listFetches == 1 && firstListGate != null) {
      await firstListGate!.future;
      return Ok(
        EmailDomainCheckList(
          checks: firstListResult ?? const [],
          checklist: checklist,
        ),
      );
    }
    if (listFailure != null) {
      final failure = listFailure!;
      listFailure = null;
      return Err(failure);
    }
    return Ok(EmailDomainCheckList(checks: [...checks], checklist: checklist));
  }

  @override
  Future<Result<EmailDomainCheck>> record(EmailDomainCheckInput input) async {
    recordCalls++;
    lastRecord = input;
    if (recordGate != null) await recordGate!.future;
    if (recordFailure != null) return Err(recordFailure!);
    final domain = input.domain.trim().toLowerCase();
    final statuses = [input.spfStatus, input.dkimStatus, input.dmarcStatus];
    final notes = (input.notes?.trim().isEmpty ?? true)
        ? null
        : input.notes!.trim();
    final existing = checks.indexWhere((c) => c.domain == domain);
    final saved = EmailDomainCheck(
      id: existing >= 0 ? checks[existing].id : 'edc-${++_seq}',
      workspaceId: 'ws-1',
      domain: domain,
      spfStatus: input.spfStatus,
      dkimStatus: input.dkimStatus,
      dmarcStatus: input.dmarcStatus,
      notes: notes,
      checkedBy: statuses.any((s) => s != 'unknown') ? 'user-1' : null,
      checkedAt: statuses.any((s) => s != 'unknown')
          ? DateTime.utc(2026, 12, 28, 12)
          : null,
      configuredCount: statuses.where((s) => s == 'configured').length,
      updatedAt: DateTime.utc(2026, 12, 28, 12),
    );
    if (existing >= 0) {
      checks[existing] = saved;
    } else {
      checks.add(saved);
    }
    return Ok(saved);
  }

  @override
  Future<Result<void>> delete(String id) async {
    deleteCalls++;
    lastDeleteId = id;
    if (deleteFailure != null) return Err(deleteFailure!);
    checks.removeWhere((c) => c.id == id);
    return const Ok(null);
  }
}

EmailDomainCheck _check({
  String id = 'edc-1',
  String domain = 'example.com',
  String spf = 'configured',
  String dkim = 'missing',
  String dmarc = 'unknown',
  String? notes,
  int configuredCount = 1,
  bool checked = true,
}) => EmailDomainCheck(
  id: id,
  workspaceId: 'ws-1',
  domain: domain,
  spfStatus: spf,
  dkimStatus: dkim,
  dmarcStatus: dmarc,
  notes: notes,
  checkedBy: checked ? 'user-1' : null,
  checkedAt: checked ? DateTime.utc(2026, 12, 28, 10) : null,
  configuredCount: configuredCount,
  updatedAt: DateTime.utc(2026, 12, 28, 10),
);

Widget _harness(_FakeRepository repo, {required List<String> permissions}) {
  final router = GoRouter(
    initialLocation: '/crm/email-domain-checks',
    routes: [
      GoRoute(
        path: '/crm/email-domain-checks',
        builder: (_, _) => const Scaffold(body: EmailDomainChecksPage()),
      ),
    ],
  );
  return ProviderScope(
    retry: noProviderRetry,
    overrides: [
      emailDomainChecksRepositoryProvider.overrideWithValue(repo),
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

Finder _dialogField(int index) => find
    .descendant(of: find.byType(AlertDialog), matching: find.byType(TextField))
    .at(index);

Future<void> _pickStatus(WidgetTester tester, int picker, String label) async {
  await tester.ensureVisible(
    find.byType(DropdownButtonFormField<String>).at(picker),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.byType(DropdownButtonFormField<String>).at(picker));
  await tester.pumpAndSettle();
  await tester.tap(find.text(label).last);
  await tester.pumpAndSettle();
}

void main() {
  group('payload contracts (capturing Dio adapter)', () {
    test('list GETs the endpoint and parses {items, checklist}', () async {
      final adapter = _CaptureAdapter()
        ..responseBody = {
          'items': [_checkJson],
          'checklist': ['Publish an SPF record', 'Publish a DMARC policy'],
        };
      final result = await _repo(adapter).list();
      expect(adapter.calls.single.$1, 'GET');
      expect(
        adapter.calls.single.$2,
        'https://api.example.test/api/v1/email-domain-checks',
      );
      final list = result.fold((v) => v, (f) => throw StateError(f.message));
      expect(list.checks.single.domain, 'example.com');
      expect(list.checks.single.spfStatus, 'configured');
      expect(list.checks.single.notes, isNull);
      expect(list.checks.single.configuredCount, 1);
      expect(list.checklist, [
        'Publish an SPF record',
        'Publish a DMARC policy',
      ]);
    });

    test('record PUTs exact keys, statuses always sent, null notes', () async {
      final adapter = _CaptureAdapter()..responseBody = _checkJson;
      final result = await _repo(adapter).record(
        const EmailDomainCheckInput(
          domain: '  Example.COM ',
          spfStatus: 'configured',
          dkimStatus: 'missing',
          notes: '   ',
        ),
      );
      expect(result.isOk, isTrue);
      expect(adapter.calls.single.$1, 'PUT');
      expect(
        adapter.calls.single.$2,
        'https://api.example.test/api/v1/email-domain-checks',
      );
      final body = adapter.calls.single.$3 as Map;
      expect(body.keys.toSet(), {
        'domain',
        'spf_status',
        'dkim_status',
        'dmarc_status',
        'notes',
      });
      expect(body, {
        'domain': 'Example.COM',
        'spf_status': 'configured',
        'dkim_status': 'missing',
        // Omitted in the input: still sent explicitly so the
        // full replace is never implicit.
        'dmarc_status': 'unknown',
        'notes': null,
      });
    });

    test('record sends trimmed notes when present', () async {
      final adapter = _CaptureAdapter()..responseBody = _checkJson;
      await _repo(adapter).record(
        const EmailDomainCheckInput(
          domain: 'example.com',
          notes: '  selector rotated  ',
        ),
      );
      final body = adapter.calls.single.$3 as Map;
      expect(body['notes'], 'selector rotated');
      expect(body['spf_status'], 'unknown');
    });

    test('delete DELETEs the id path and accepts 204', () async {
      final adapter = _CaptureAdapter()..statusCode = 204;
      final result = await _repo(adapter).delete('edc-1');
      expect(result.isOk, isTrue);
      expect(adapter.calls.single.$1, 'DELETE');
      expect(
        adapter.calls.single.$2,
        'https://api.example.test/api/v1/email-domain-checks/edc-1',
      );
    });

    test('models tolerate missing optional fields', () {
      final check = EmailDomainCheckModels.check(const {
        'id': 'edc-2',
        'domain': 'example.org',
      });
      expect(check.spfStatus, 'unknown');
      expect(check.notes, isNull);
      expect(check.checkedAt, isNull);
      expect(check.configuredCount, 0);
      final list = EmailDomainCheckModels.list(const {});
      expect(list.checks, isEmpty);
      expect(list.checklist, isEmpty);
    });
  });

  group('validation, labels and filtering mirror the contract', () {
    test('empty domain and unknown status are rejected', () {
      expect(
        validateEmailDomainCheckInput(const EmailDomainCheckInput(domain: ' ')),
        'domain must not be empty',
      );
      expect(
        validateEmailDomainCheckInput(
          const EmailDomainCheckInput(domain: 'example.com', spfStatus: 'ok'),
        ),
        'status must be one of: unknown, configured, missing, failed',
      );
      expect(
        validateEmailDomainCheckInput(
          const EmailDomainCheckInput(
            domain: 'example.com',
            spfStatus: 'configured',
          ),
        ),
        isNull,
      );
    });

    test('status labels: known proper, unknown verbatim', () {
      expect(emailDomainCheckStatusLabel('configured'), 'Configured');
      expect(emailDomainCheckStatusLabel('missing'), 'Missing');
      expect(emailDomainCheckStatusLabel('partial'), 'partial');
    });

    test('search matches domain/status label/notes', () {
      final checks = [
        _check(),
        _check(
          id: 'edc-2',
          domain: 'example.org',
          spf: 'failed',
          dkim: 'configured',
          notes: 'Selector rotated',
        ),
      ];
      expect(filterEmailDomainChecks(checks, query: 'example.org'), [
        checks.last,
      ]);
      expect(filterEmailDomainChecks(checks, query: 'failed'), [checks.last]);
      expect(filterEmailDomainChecks(checks, query: 'selector'), [checks.last]);
      expect(filterEmailDomainChecks(checks, query: 'missing'), [checks.first]);
    });

    test('capabilities gate access and shell destination', () {
      Capabilities caps(List<String> keys) => Capabilities(
        roleKey: 'staff',
        roleName: 'Staff',
        permissions: [
          for (final key in keys) GrantedPermission(key: key, scope: 'all'),
        ],
      );
      expect(caps(const []).hasEmailDomainChecksAccess, isFalse);
      expect(
        caps(const [Perm.emailDomainChecksView]).hasEmailDomainChecksAccess,
        isTrue,
      );
      expect(
        caps(const [Perm.emailDomainChecksManage]).hasEmailDomainChecksAccess,
        isTrue,
      );
      expect(
        destinationsFor(caps(const [Perm.emailDomainChecksView]))
            .map((d) => d.path),
        contains('/crm/email-domain-checks'),
      );
      expect(
        destinationsFor(caps(const [])).map((d) => d.path),
        isNot(contains('/crm/email-domain-checks')),
      );
    });
  });

  testWidgets('no keys (customer): no-access, fetches nothing', (tester) async {
    final repo = _FakeRepository([_check()]);
    await tester.pumpWidget(_harness(repo, permissions: const []));
    await tester.pumpAndSettle();
    expect(find.text('No access'), findsOneWidget);
    expect(repo.listFetches, 0);
    expect(repo.recordCalls, 0);
    expect(repo.deleteCalls, 0);
  });

  testWidgets('manage without view: notice, no list fetch, can record', (
    tester,
  ) async {
    final repo = _FakeRepository([_check()]);
    await tester.pumpWidget(
      _harness(repo, permissions: const [Perm.emailDomainChecksManage]),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('cannot view them'), findsOneWidget);
    expect(repo.listFetches, 0);

    await tester.tap(find.widgetWithText(FilledButton, 'Record domain check'));
    await tester.pumpAndSettle();
    expect(find.textContaining('replaces the whole record'), findsOneWidget);
    await tester.enterText(_dialogField(0), 'example.net');
    await _pickStatus(tester, 0, 'Configured');
    await tester.tap(find.widgetWithText(FilledButton, 'Save record'));
    await tester.pumpAndSettle();
    expect(repo.recordCalls, 1);
    expect(repo.lastRecord!.domain, 'example.net');
    expect(repo.lastRecord!.spfStatus, 'configured');
    // Recording must not trigger a list fetch without view.
    expect(repo.listFetches, 0);
    expect(
      find.textContaining('Recorded email domain check for "example.net"'),
      findsOneWidget,
    );
  });

  testWidgets('view-only: read-only cards, checklist verbatim, search', (
    tester,
  ) async {
    final repo = _FakeRepository([
      _check(notes: 'Primary sender'),
      _check(
        id: 'edc-2',
        domain: 'example.org',
        spf: 'unknown',
        dkim: 'unknown',
        configuredCount: 0,
        checked: false,
      ),
    ])..checklist = const ['Publish an SPF record', 'Publish a DMARC policy'];
    await tester.pumpWidget(
      _harness(repo, permissions: const [Perm.emailDomainChecksView]),
    );
    await tester.pumpAndSettle();
    expect(repo.listFetches, 1);
    expect(find.text('example.com'), findsOneWidget);
    expect(find.text('1/3 configured'), findsOneWidget);
    expect(find.text('0/3 configured'), findsOneWidget);
    expect(find.text('SPF: Configured'), findsOneWidget);
    expect(find.text('DKIM: Missing'), findsOneWidget);
    expect(find.text('DMARC: Unknown'), findsWidgets);
    expect(find.text('Primary sender'), findsOneWidget);
    expect(find.text('No notes'), findsOneWidget);
    expect(find.textContaining('Checked '), findsOneWidget);
    expect(find.text('Not checked yet'), findsOneWidget);
    expect(find.text('Publish an SPF record'), findsOneWidget);
    expect(find.text('Publish a DMARC policy'), findsOneWidget);
    expect(find.textContaining('cannot record or delete'), findsOneWidget);
    expect(find.text('Record domain check'), findsNothing);
    expect(find.text('Edit'), findsNothing);
    expect(find.text('Delete'), findsNothing);

    await tester.ensureVisible(find.byType(TextField).first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'example.o');
    await tester.pumpAndSettle();
    expect(find.text('example.com'), findsNothing);
    expect(find.text('example.org'), findsOneWidget);
    expect(repo.recordCalls, 0);
    expect(repo.deleteCalls, 0);
  });

  testWidgets('record flow: validation, pickers, refresh after save', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final repo = _FakeRepository();
    await tester.pumpWidget(
      _harness(
        repo,
        permissions: const [
          Perm.emailDomainChecksView,
          Perm.emailDomainChecksManage,
        ],
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('No email domain checks yet'), findsOneWidget);

    await tester.ensureVisible(
      find.widgetWithText(FilledButton, 'Record domain check').first,
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.widgetWithText(FilledButton, 'Record domain check').first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Save record'));
    await tester.pumpAndSettle();
    expect(find.text('domain must not be empty'), findsOneWidget);
    expect(repo.recordCalls, 0);

    await tester.enterText(_dialogField(0), 'Example.COM');
    await _pickStatus(tester, 0, 'Configured');
    await _pickStatus(tester, 1, 'Failed');
    await _pickStatus(tester, 2, 'Missing');
    await tester.enterText(_dialogField(1), 'Checked with the provider');
    await tester.ensureVisible(
      find.widgetWithText(FilledButton, 'Save record'),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Save record'));
    await tester.pumpAndSettle();
    expect(repo.recordCalls, 1);
    expect(repo.lastRecord!.spfStatus, 'configured');
    expect(repo.lastRecord!.dkimStatus, 'failed');
    expect(repo.lastRecord!.dmarcStatus, 'missing');
    // List reloads after the server confirms the record.
    expect(repo.listFetches, 2);
    expect(find.text('example.com'), findsOneWidget);
    expect(find.text('1/3 configured'), findsOneWidget);
    expect(find.text('Checked with the provider'), findsOneWidget);
  });

  testWidgets('edit prefills domain/statuses/notes, full replace', (
    tester,
  ) async {
    final repo = _FakeRepository([_check(notes: 'Primary sender')]);
    await tester.pumpWidget(
      _harness(
        repo,
        permissions: const [
          Perm.emailDomainChecksView,
          Perm.emailDomainChecksManage,
        ],
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Edit'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    expect(find.text('Edit email domain check'), findsOneWidget);
    expect(
      tester.widget<TextField>(_dialogField(0)).controller!.text,
      'example.com',
    );
    expect(
      tester.widget<TextField>(_dialogField(1)).controller!.text,
      'Primary sender',
    );
    // Clearing notes + resetting a status overwrites the record.
    await tester.enterText(_dialogField(1), '');
    await _pickStatus(tester, 0, 'Unknown');
    await tester.ensureVisible(
      find.widgetWithText(FilledButton, 'Save record'),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Save record'));
    await tester.pumpAndSettle();
    expect(repo.recordCalls, 1);
    expect(repo.checks.single.spfStatus, 'unknown');
    expect(repo.checks.single.notes, isNull);
    expect(find.text('No notes'), findsOneWidget);
    expect(repo.listFetches, 2);
  });

  testWidgets('delete confirm removes only after server confirms', (
    tester,
  ) async {
    final repo = _FakeRepository([_check()]);
    await tester.pumpWidget(
      _harness(
        repo,
        permissions: const [
          Perm.emailDomainChecksView,
          Perm.emailDomainChecksManage,
        ],
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Delete'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect(find.text('Delete email domain check?'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();
    expect(repo.deleteCalls, 1);
    expect(repo.lastDeleteId, 'edc-1');
    expect(repo.listFetches, 2);
    expect(find.text('example.com'), findsNothing);
    expect(find.text('No email domain checks yet'), findsOneWidget);
  });

  testWidgets('server errors verbatim: record and delete keep dialogs', (
    tester,
  ) async {
    final repo = _FakeRepository([_check()])
      ..recordFailure = const ValidationFailure(
        'domain is not a valid hostname',
        code: 'validation',
      )
      ..deleteFailure = const ServerFailure(
        'check is locked by another operator',
        statusCode: 409,
      );
    await tester.pumpWidget(
      _harness(
        repo,
        permissions: const [
          Perm.emailDomainChecksView,
          Perm.emailDomainChecksManage,
        ],
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Record domain check'));
    await tester.pumpAndSettle();
    await tester.enterText(_dialogField(0), 'not a host');
    await tester.tap(find.widgetWithText(FilledButton, 'Save record'));
    await tester.pumpAndSettle();
    expect(find.text('domain is not a valid hostname'), findsOneWidget);
    expect(find.byType(AlertDialog), findsOneWidget);
    // No refresh after a failed write.
    expect(repo.listFetches, 1);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Delete'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
    await tester.pumpAndSettle();
    expect(find.text('check is locked by another operator'), findsOneWidget);
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(repo.listFetches, 1);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('example.com'), findsOneWidget);
  });

  testWidgets('list error shown verbatim with retry', (tester) async {
    final repo = _FakeRepository([_check()])
      ..listFailure = const ServerFailure(
        'domain checks are temporarily unavailable',
        statusCode: 500,
      );
    await tester.pumpWidget(
      _harness(repo, permissions: const [Perm.emailDomainChecksView]),
    );
    await tester.pumpAndSettle();
    expect(
      find.text('domain checks are temporarily unavailable'),
      findsOneWidget,
    );
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('example.com'), findsOneWidget);
    expect(repo.listFetches, 2);
  });

  test('stale list response discarded after workspace switch', () async {
    final repo =
        _FakeRepository([_check(id: 'edc-ws2', domain: 'workspace-two.com')])
          ..firstListGate = Completer<void>()
          ..firstListResult = [_check(domain: 'workspace-one.com')];
    final sessionState = NotifierProvider<_SessionNotifier, Session?>(
      () => _SessionNotifier(_session('ws-1')),
    );
    final container = ProviderContainer(
      overrides: [
        emailDomainChecksRepositoryProvider.overrideWithValue(repo),
        sessionProvider.overrideWith((ref) => ref.watch(sessionState)),
      ],
    );
    addTearDown(container.dispose);
    final subscription = container.listen(emailDomainChecksProvider, (_, _) {});
    addTearDown(subscription.close);
    await Future<void>.delayed(Duration.zero);
    expect(repo.listFetches, 1);

    container.read(sessionState.notifier).set(_session('ws-2'));
    expect(container.read(emailDomainChecksProvider).checks, isEmpty);
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    expect(
      container.read(emailDomainChecksProvider).checks.single.domain,
      'workspace-two.com',
    );

    repo.firstListGate!.complete();
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    expect(
      container.read(emailDomainChecksProvider).checks.single.domain,
      'workspace-two.com',
    );
  });

  test('stale write after workspace switch does not refresh', () async {
    final repo = _FakeRepository([_check()])..recordGate = Completer<void>();
    final sessionState = NotifierProvider<_SessionNotifier, Session?>(
      () => _SessionNotifier(_session('ws-1')),
    );
    final container = ProviderContainer(
      overrides: [
        emailDomainChecksRepositoryProvider.overrideWithValue(repo),
        sessionProvider.overrideWith((ref) => ref.watch(sessionState)),
      ],
    );
    addTearDown(container.dispose);
    final subscription = container.listen(emailDomainChecksProvider, (_, _) {});
    addTearDown(subscription.close);
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    expect(repo.listFetches, 1);

    final pending = container
        .read(emailDomainChecksProvider.notifier)
        .record(const EmailDomainCheckInput(domain: 'example.net'));
    container.read(sessionState.notifier).set(_session('ws-2'));
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    // The switch itself reloads once for the new workspace.
    expect(repo.listFetches, 2);

    repo.recordGate!.complete();
    final result = await pending;
    expect(result.isOk, isTrue);
    await Future<void>.delayed(Duration.zero);
    // The stale write continuation must not refresh again.
    expect(repo.listFetches, 2);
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
