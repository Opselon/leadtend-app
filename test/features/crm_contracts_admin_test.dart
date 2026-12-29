// Wave 41: staff contracts (create + patch complete the group
// 3/3; list arrived wave 40). Payload-contract tests capture the
// exact method/path/body; widget tests prove customers fetch
// zero contract calls, view-only has no write buttons, manage
// can create/edit, and load-more passes page 1.
import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/network/api_client.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/storage/secure_cookie_store.dart';
import 'package:leadtend_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:leadtend_app/features/crm_operations/data/datasources/operations_remote_datasource.dart';
import 'package:leadtend_app/features/crm_operations/data/repositories/operations_repository_impl.dart';
import 'package:leadtend_app/features/crm_operations/domain/entities/operations.dart';
import 'package:leadtend_app/features/crm_operations/presentation/pages/contracts_admin_tab.dart';
import 'package:leadtend_app/features/crm_operations/presentation/pages/operations_page.dart';
import 'package:material_ui/material_ui.dart' hide Page;

import '../support/fake_operations_repository.dart';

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
      jsonEncode(responseBody),
      statusCode,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

OperationsRepositoryImpl _repo(_CaptureAdapter adapter) {
  final dio = Dio(
    BaseOptions(
      baseUrl: 'https://api.example.test',
      validateStatus: (_) => true,
    ),
  );
  dio.httpClientAdapter = adapter;
  return OperationsRepositoryImpl(
    OperationsRemoteDataSource(
      ApiClient(cookieStore: SecureCookieStore(), dio: dio),
    ),
  );
}

const _contractJson = <String, Object?>{
  'id': 'contract-1',
  'workspace_id': 'ws-1',
  'opportunity_id': 'opp-1',
  'proposal_id': null,
  'lead_id': null,
  'account_id': null,
  'service_code': 'leadtend-pro',
  'title': 'Pro retainer',
  'status': 'active',
  'contract_value_usd': 3160,
  'pricing_model': 'retainer',
  'starts_on': '2026-12-01',
  'ends_on': null,
  'signed_at': null,
  'notes': null,
  'created_at': '2026-12-28T10:00:00Z',
};

AdminContract _contract({String id = 'contract-1', String status = 'active'}) =>
    AdminContract(JsonRecord({..._contractJson, 'id': id, 'status': status}));

Widget _harness(
  FakeOperationsRepository repo, {
  required List<String> permissions,
  bool operationsPage = false,
  String roleKey = 'staff',
}) {
  return ProviderScope(
    retry: noProviderRetry,
    overrides: [
      operationsRepositoryProvider.overrideWithValue(repo),
      sessionProvider.overrideWithValue(null),
      capabilitiesProvider.overrideWithValue(
        Capabilities(
          roleKey: roleKey,
          roleName: roleKey,
          permissions: [
            for (final key in permissions)
              GrantedPermission(key: key, scope: 'all'),
          ],
        ),
      ),
    ],
    child: MaterialApp(
      home: Scaffold(
        body: operationsPage
            ? const OperationsPage()
            : const ContractsAdminTab(),
      ),
    ),
  );
}

void main() {
  group('payload contracts (capturing Dio adapter)', () {
    test('create POST sends CreateContractRequest, omits nulls', () async {
      final adapter = _CaptureAdapter()
        ..statusCode = 201
        ..responseBody = {'data': _contractJson};
      final result = await _repo(adapter).createAdminContract(
        const ContractInput(
          title: ' Pro retainer ',
          contractValueUsd: 3160,
          status: 'active',
          pricingModel: 'retainer',
          opportunityId: 'opp-1',
          startsOn: '2026-12-01',
        ),
      );
      expect(result.valueOrNull!.title, 'Pro retainer');
      final (method, url, data) = adapter.calls.single;
      expect(method, 'POST');
      expect(url, endsWith('/api/v1/contracts'));
      expect(data, {
        'title': 'Pro retainer',
        'contract_value_usd': 3160,
        'status': 'active',
        'pricing_model': 'retainer',
        'starts_on': '2026-12-01',
        'opportunity_id': 'opp-1',
      });
    });

    test('patch PATCH never sends create-only link ids', () async {
      final adapter = _CaptureAdapter()..responseBody = {'data': _contractJson};
      await _repo(adapter).patchAdminContract(
        'contract-1',
        const ContractInput(
          title: 'Pro retainer',
          contractValueUsd: 3160,
          status: 'completed',
          leadId: 'lead-9',
          accountId: 'acc-9',
        ),
      );
      final (method, url, data) = adapter.calls.single;
      expect(method, 'PATCH');
      expect(url, endsWith('/api/v1/contracts/contract-1'));
      expect(data, {
        'title': 'Pro retainer',
        'contract_value_usd': 3160,
        'status': 'completed',
      });
    });

    test('validation mirrors the schema', () {
      expect(
        const ContractInput(
          contractValueUsd: 1,
          leadId: 'l',
        ).validate(create: true),
        contains('Title'),
      );
      expect(
        const ContractInput(
          title: 'T',
          contractValueUsd: 1,
        ).validate(create: true),
        contains('opportunity, lead or account'),
      );
      expect(
        const ContractInput(
          title: 'T',
          contractValueUsd: -1,
          leadId: 'l',
        ).validate(create: true),
        contains('negative'),
      );
      expect(
        const ContractInput(
          title: 'T',
          contractValueUsd: 1,
          leadId: 'l',
          startsOn: '01/12/2026',
        ).validate(create: true),
        contains('YYYY-MM-DD'),
      );
      expect(
        const ContractInput(
          title: 'T',
          contractValueUsd: 1,
          leadId: 'l',
          startsOn: '2026-12-02',
          endsOn: '2026-12-01',
        ).validate(create: true),
        contains('before'),
      );
      expect(const ContractInput(title: 'T').validate(create: false), isNull);
    });
  });

  group('widget gating and flows', () {
    testWidgets('customer fetches zero contract calls', (tester) async {
      final repo = FakeOperationsRepository()..contractItems = [_contract()];
      await tester.pumpWidget(
        _harness(
          repo,
          permissions: const ['customer.billing.view'],
          operationsPage: true,
          roleKey: 'customer',
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Contracts'), findsNothing);
      expect(repo.contractListCalls, 0);
      expect(repo.createdContracts, isEmpty);
      expect(repo.patchedContracts, isEmpty);
    });

    testWidgets('view-only: list renders, no write buttons', (tester) async {
      final repo = FakeOperationsRepository()..contractItems = [_contract()];
      await tester.pumpWidget(
        _harness(repo, permissions: const [Perm.contractsView]),
      );
      await tester.pumpAndSettle();
      expect(repo.contractListCalls, 1);
      expect(find.textContaining('Pro retainer'), findsOneWidget);
      expect(find.text('New contract'), findsNothing);
      expect(find.byTooltip('Edit contract'), findsNothing);
    });

    testWidgets('empty state is honest', (tester) async {
      final repo = FakeOperationsRepository();
      await tester.pumpWidget(
        _harness(repo, permissions: const [Perm.contractsView]),
      );
      await tester.pumpAndSettle();
      expect(find.text('No contracts'), findsOneWidget);
    });

    testWidgets('status chip refilters through the server query', (
      tester,
    ) async {
      final repo = FakeOperationsRepository()
        ..contractItems = [
          _contract(),
          _contract(id: 'contract-2', status: 'draft'),
        ];
      await tester.pumpWidget(
        _harness(repo, permissions: const [Perm.contractsView]),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ChoiceChip, 'Draft'));
      await tester.pumpAndSettle();
      expect(repo.contractListCalls, 2);
      expect(find.text('Draft'), findsWidgets);
    });

    testWidgets('load more reaches contracts past page 1', (tester) async {
      final repo = FakeOperationsRepository()
        ..contractItems = [
          for (var i = 0; i < 55; i++) _contract(id: 'contract-$i'),
        ];
      await tester.pumpWidget(
        _harness(repo, permissions: const [Perm.contractsView]),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Load more contracts'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(find.text('Load more contracts'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Load more contracts'));
      await tester.pumpAndSettle();
      expect(repo.contractListCalls, 2);
      expect(find.text('Load more contracts'), findsNothing);
    });

    testWidgets('manage: create validates link, then creates', (tester) async {
      final repo = FakeOperationsRepository();
      await tester.pumpWidget(
        _harness(
          repo,
          permissions: const [Perm.contractsView, Perm.contractsManage],
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('New contract'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'Title *'),
        'Growth retainer',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'Contract value (whole USD) *'),
        '1200',
      );
      await tester.tap(find.text('Create contract'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('opportunity, lead or account'),
        findsOneWidget,
      );
      expect(repo.createdContracts, isEmpty);
      await tester.enterText(
        find.widgetWithText(TextField, 'Lead ID'),
        'lead-1',
      );
      await tester.tap(find.text('Create contract'));
      await tester.pumpAndSettle();
      expect(repo.createdContracts.single.title, 'Growth retainer');
      expect(repo.createdContracts.single.leadId, 'lead-1');
      expect(find.textContaining('Growth retainer'), findsOneWidget);
    });

    testWidgets('manage: edit patches the contract', (tester) async {
      final repo = FakeOperationsRepository()..contractItems = [_contract()];
      await tester.pumpWidget(
        _harness(
          repo,
          permissions: const [Perm.contractsView, Perm.contractsManage],
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Edit contract'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.widgetWithText(TextField, 'Title *'),
        'Pro retainer v2',
      );
      await tester.tap(find.text('Save contract'));
      await tester.pumpAndSettle();
      expect(repo.patchedContracts.single.$1, 'contract-1');
      expect(repo.patchedContracts.single.$2.title, 'Pro retainer v2');
      expect(find.textContaining('Pro retainer v2'), findsOneWidget);
    });
  });
}
