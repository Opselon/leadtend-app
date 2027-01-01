// Step-up prompt + one retry for commerce mutations.
//
// Reason: the backend step-up gate (middleware
// `requires_step_up`) covers invoices, payments, pricing,
// order invoice/cancel/refund/status and credential
// unlinking, but those call sites dead-ended on
// `step_up_required`. These widget tests prove the shared
// core helper prompts and retries exactly once, a
// cancelled prompt does not retry, a non-step-up refusal
// stays verbatim with no prompt, and representative
// invoice/order/unlink flows recover after proof.
// Fixtures are labelled test data only.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/step_up_retry.dart';
import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/crm_operations/domain/entities/operations.dart';
import 'package:leadtend_app/features/crm_operations/presentation/pages/invoices_admin_tab.dart';
import 'package:leadtend_app/features/orders/domain/entities/order.dart';
import 'package:leadtend_app/features/orders/domain/repositories/orders_repository.dart';
import 'package:leadtend_app/features/orders/presentation/pages/order_detail_page.dart';
import 'package:leadtend_app/features/profile/domain/entities/account_security.dart';
import 'package:leadtend_app/features/profile/domain/repositories/profile_repository.dart';
import 'package:leadtend_app/features/profile/presentation/widgets/account_privacy_section.dart';
import 'package:material_ui/material_ui.dart' hide Page;

import '../support/fake_operations_repository.dart';

Future<void> _proveStepUp(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
  expect(find.byKey(const Key('stepup-password')), findsOneWidget);
  await tester.enterText(
    find.byKey(const Key('stepup-password')),
    'fixture-proof',
  );
  await tester.tap(find.byKey(const Key('stepup-confirm')));
  await tester.pumpAndSettle();
}

Capabilities _caps(List<String> keys) => Capabilities(
  roleKey: 'staff',
  roleName: 'Staff',
  permissions: [
    for (final key in keys) GrantedPermission(key: key, scope: 'all'),
  ],
);

void main() {
  group('shared core helper', () {
    Widget harness({
      required Future<Result<String>> Function() action,
      required Future<Result<void>> Function({String? password, String? code})
      stepUp,
      required void Function(Result<String>) onDone,
    }) {
      return MaterialApp(
        theme: LtTheme.light(),
        home: Scaffold(
          body: Builder(
            builder: (context) => FilledButton(
              onPressed: () async {
                final result = await runWithStepUpRetry<String>(
                  context,
                  reason: 'Doing the thing',
                  stepUp: stepUp,
                  action: action,
                );
                onDone(result);
              },
              child: const Text('Go'),
            ),
          ),
        ),
      );
    }

    testWidgets('prompts and retries exactly once', (tester) async {
      var calls = 0;
      var proofs = 0;
      Result<String>? done;
      await tester.pumpWidget(
        harness(
          action: () async {
            calls++;
            return calls == 1
                ? const Err(
                    ForbiddenFailure('step up', code: 'step_up_required'),
                  )
                : const Ok('done');
          },
          stepUp: ({password, code}) async {
            proofs++;
            expect(password, 'fixture-proof');
            return const Ok(null);
          },
          onDone: (r) => done = r,
        ),
      );
      await tester.tap(find.text('Go'));
      await _proveStepUp(tester);
      expect(calls, 2);
      expect(proofs, 1);
      expect(done?.valueOrNull, 'done');
    });

    testWidgets('cancelled prompt does not retry', (tester) async {
      var calls = 0;
      Result<String>? done;
      await tester.pumpWidget(
        harness(
          action: () async {
            calls++;
            return const Err(
              ForbiddenFailure('step up', code: 'step_up_required'),
            );
          },
          stepUp: ({password, code}) async => const Ok(null),
          onDone: (r) => done = r,
        ),
      );
      await tester.tap(find.text('Go'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byKey(const Key('stepup-password')), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(calls, 1);
      expect(done?.failureOrNull?.code, 'step_up_required');
    });

    testWidgets('other refusal stays verbatim, no prompt', (tester) async {
      var calls = 0;
      Result<String>? done;
      await tester.pumpWidget(
        harness(
          action: () async {
            calls++;
            return const Err(ForbiddenFailure('Nope, verbatim.'));
          },
          stepUp: ({password, code}) async => const Ok(null),
          onDone: (r) => done = r,
        ),
      );
      await tester.tap(find.text('Go'));
      await tester.pumpAndSettle();
      expect(calls, 1);
      expect(find.byKey(const Key('stepup-password')), findsNothing);
      expect(done?.failureOrNull?.message, 'Nope, verbatim.');
    });
  });

  testWidgets('invoice send prompts and retries once', (tester) async {
    final repo = FakeOperationsRepository()
      ..commerceStepUpOnce = true
      ..invoiceItems = [
        const AdminInvoice(
          JsonRecord({
            'id': 'inv-1',
            'number': 'INV-2026-001',
            'customer_name': 'Example Customer',
            'customer_email': 'customer@example.test',
            'status': 'draft',
            'total_minor': 9000,
            'items': <Object?>[],
          }),
        ),
      ];
    await tester.pumpWidget(
      ProviderScope(
        retry: noProviderRetry,
        overrides: [
          operationsRepositoryProvider.overrideWithValue(repo),
          sessionProvider.overrideWithValue(null),
          capabilitiesProvider.overrideWithValue(
            _caps(const [Perm.paymentsView, Perm.paymentsManage]),
          ),
        ],
        child: const MaterialApp(home: Scaffold(body: InvoicesAdminTab())),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('INV-2026-001'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Send to customer'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Send to customer'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Send invoice'));
    await _proveStepUp(tester);
    expect(repo.sentInvoices, ['inv-1']);
    expect(repo.stepUpCalls, 1);
    expect(find.textContaining('Email status:'), findsOneWidget);
  });

  testWidgets('order cancel prompts and retries once', (tester) async {
    tester.view.physicalSize = const Size(900, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final orders = _FakeOrdersRepository();
    final profile = _FakeProfileRepository();
    await tester.pumpWidget(
      ProviderScope(
        retry: noProviderRetry,
        overrides: [
          ordersRepositoryProvider.overrideWithValue(orders),
          profileRepositoryProvider.overrideWithValue(profile),
          capabilitiesProvider.overrideWithValue(_caps(const [])),
          sessionProvider.overrideWithValue(
            Session(
              user: const AppUser(id: 'u1', email: 'a@b.c', displayName: 'A'),
              workspace: const Workspace(id: 'w1', name: 'W', slug: 'w'),
              role: 'customer',
              roleKey: 'customer',
              roleName: 'Customer',
              capabilities: _caps(const []),
            ),
          ),
        ],
        child: MaterialApp.router(
          theme: LtTheme.light(),
          routerConfig: GoRouter(
            routes: [
              GoRoute(
                path: '/',
                builder: (_, _) => const OrderDetailPage(orderId: 'order-1'),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Cancel order'));
    await tester.tap(find.text('Cancel order'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel order').last);
    await _proveStepUp(tester);
    expect(orders.cancelCalls, 2);
    expect(profile.stepUpCalls, 1);
    expect(find.text('Order cancelled.'), findsOneWidget);
  });

  testWidgets('unlink identity prompts and retries once', (tester) async {
    final profile = _FakeProfileRepository()
      ..identityList = const IdentityList(
        identities: [
          LinkedIdentity(
            id: 'id-1',
            provider: 'google',
            issuer: 'https://accounts.google.com',
            email: 'ada@example.test',
          ),
        ],
        hasPassword: true,
      );
    await tester.pumpWidget(
      ProviderScope(
        retry: noProviderRetry,
        overrides: [
          profileRepositoryProvider.overrideWithValue(profile),
          capabilitiesProvider.overrideWithValue(_caps(const [])),
        ],
        child: MaterialApp(
          theme: LtTheme.light(),
          home: const Scaffold(
            body: SingleChildScrollView(child: AccountPrivacySection()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('unlink-google')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Unlink').last);
    await _proveStepUp(tester);
    expect(profile.unlinkCalls, 2);
    expect(profile.stepUpCalls, 1);
  });
}

final class _FakeOrdersRepository implements OrdersRepository {
  int cancelCalls = 0;

  static const _json = <String, Object?>{
    'id': 'order-1',
    'client_user_id': 'u1',
    'service_code': 'website-build',
    'service_name': 'Website Build',
    'tier_key': 'basic',
    'status': 'draft',
    'currency': 'USD',
    'total_minor': 250000,
    'subtotal_minor': 250000,
  };

  @override
  Future<Result<Order>> get(String id) async =>
      const Ok(Order(JsonRecord(_json)));

  @override
  Future<Result<Order>> cancel(String id) async {
    cancelCalls++;
    if (cancelCalls == 1) {
      return const Err(ForbiddenFailure('step up', code: 'step_up_required'));
    }
    return const Ok(
      Order(
        JsonRecord({
          'id': 'order-1',
          'client_user_id': 'u1',
          'service_code': 'website-build',
          'service_name': 'Website Build',
          'tier_key': 'basic',
          'status': 'cancelled',
          'currency': 'USD',
          'total_minor': 250000,
          'subtotal_minor': 250000,
        }),
      ),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

final class _FakeProfileRepository implements ProfileRepository {
  int stepUpCalls = 0;
  int unlinkCalls = 0;
  IdentityList identityList = const IdentityList(
    identities: [],
    hasPassword: true,
  );

  @override
  Future<Result<IdentityList>> identities() async => Ok(identityList);

  @override
  Future<Result<void>> unlinkIdentity(String provider) async {
    unlinkCalls++;
    if (unlinkCalls == 1) {
      return const Err(ForbiddenFailure('step up', code: 'step_up_required'));
    }
    return const Ok(null);
  }

  @override
  Future<Result<void>> stepUp({String? password, String? code}) async {
    stepUpCalls++;
    return const Ok(null);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}
