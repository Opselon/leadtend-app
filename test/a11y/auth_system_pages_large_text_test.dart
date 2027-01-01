// Large-text layout on the auth and system pages — splash,
// welcome, sign-in (including the Google website-fallback
// dialog), register, accept invitation signed out and signed
// in, forgot/reset password, verify email, forbidden, legal
// document and the shared-link page with an opened invoice
// and an opened analysis report: each page is rendered
// through its real production widget and must not overflow
// at accessibility text sizes on a narrow phone and on
// desktop, in both themes, and pass the tap-target and
// labeled-target guidelines.
//
// Denominator (grep GoRoute over lib/app/router.dart for the
// auth/system routes): 11 routes — /splash, /welcome,
// /login, /register, /accept-invitation, /forgot-password,
// /reset-password, /verify-email, /forbidden/:permission,
// /legal/:key, /shared-link — serving 15 surfaces here (the
// invitation page signed out and signed in, the Google
// fallback dialog on sign-in, and the shared-link page with
// an opened invoice and an opened analysis report). Because
// those surfaces were clean, the probe continues to the
// remaining customer order-detail dialogs (agreement,
// payment-not-available, refund, save confirm, staff status
// transition confirm; edit/cancel were probed with the
// customer dialogs) and the intelligence save-view dialog.
//
// Fixture rows are test-only (example.com account, long names
// and titles so wrapping is exercised); no real customer
// data and no network. Dependencies: the auth, welcome,
// shell, support legal, shared-documents, order-detail and
// intelligence pages, with their repositories and providers
// overridden here.
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/app/shell.dart';
import 'package:leadtend_app/app/welcome_page.dart';
import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/features/auth/domain/entities/session.dart';
import 'package:leadtend_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:leadtend_app/features/auth/presentation/pages/invitation_page.dart';
import 'package:leadtend_app/features/auth/presentation/pages/login_page.dart';
import 'package:leadtend_app/features/auth/presentation/pages/password_pages.dart';
import 'package:leadtend_app/features/auth/presentation/pages/register_page.dart';
import 'package:leadtend_app/features/crm_analytics/domain/entities/analytics.dart';
import 'package:leadtend_app/features/crm_analytics/presentation/controllers/analytics_controller.dart';
import 'package:leadtend_app/features/intelligence/presentation/pages/intelligence_page.dart';
import 'package:leadtend_app/features/orders/domain/entities/order.dart';
import 'package:leadtend_app/features/orders/domain/repositories/orders_repository.dart';
import 'package:leadtend_app/features/orders/presentation/controllers/orders_controller.dart';
import 'package:leadtend_app/features/orders/presentation/pages/order_detail_page.dart';
import 'package:leadtend_app/features/shared_documents/domain/shared_documents.dart';
import 'package:leadtend_app/features/shared_documents/domain/shared_documents_repository.dart';
import 'package:leadtend_app/features/shared_documents/presentation/pages/shared_link_page.dart';
import 'package:leadtend_app/features/support/domain/entities/support.dart';
import 'package:leadtend_app/features/support/domain/repositories/support_repository.dart';
import 'package:leadtend_app/features/support/presentation/pages/support_page.dart';
import 'package:material_ui/material_ui.dart' hide Page;

import '../support/golden_fonts.dart';

const _longService =
    'Managed website, CRM and international lead generation '
    'for growing businesses';

Session _session(List<String> permissions) => Session(
  user: const AppUser(
    id: 'user-1',
    email: 'customer.with.a.long.address@example.com',
    displayName: 'Example Customer With A Long Display Name',
    emailVerified: true,
  ),
  workspace: const Workspace(
    id: 'workspace-1',
    name: 'Example International Business Services Limited',
    slug: 'example-international-business-services',
  ),
  role: 'sales_member',
  roleKey: 'customer',
  roleName: 'Customer',
  capabilities: Capabilities(
    roleKey: 'customer',
    roleName: 'Customer',
    permissions: [
      for (final key in permissions) GrantedPermission(key: key, scope: 'own'),
    ],
  ),
);

Order _order(String status, {String paymentStatus = 'unpaid'}) => Order(
  JsonRecord({
    'id': 'order-1',
    'service_code': 'managed-presence',
    'service_name': _longService,
    'tier_key': 'growth',
    'status': status,
    'payment_status': paymentStatus,
    'payment_provider': 'paddle',
    'billing_period': 'monthly',
    'currency': 'USD',
    'subtotal_minor': 49000,
    'total_minor': 49000,
    'contract_version': '2027-01',
    'requirements':
        'English, German and Persian pages with full '
        'localisation review before launch',
    'client_user_id': 'user-1',
    'created_at': '2026-12-01T00:00:00Z',
    'updated_at': '2026-12-02T00:00:00Z',
  }),
);

final class _FixtureSupportRepository extends Fake
    implements SupportRepository {
  @override
  Future<Result<LegalDocument>> legalDocument(String key) async => const Ok(
    LegalDocument({
      'key': 'terms',
      'title': 'Terms of Service for international business customers',
      'version': '2027-01',
      'body_markdown':
          '# Using LeadTend\n'
          'These terms describe the service LeadTend provides to '
          'small businesses, what customers can expect from the '
          'team, and how purchases, bookings and billing work.\n'
          '## Payments and refunds\n'
          '- Card billing is not activated yet; LeadTend confirms '
          'how to pay before any charge.\n'
          '- Refund requests are reviewed by a person and answered '
          'in writing.\n'
          '## Your data\n'
          'Customers see only their own records. Staff access is '
          'decided by role and enforced by the server on every '
          'request.',
    }),
  );
}

final class _FixtureSharedDocumentsRepository extends Fake
    implements SharedDocumentsRepository {
  @override
  Future<Result<PublicInvoice>> publicInvoice(String token) async => const Ok(
    PublicInvoice({
      'invoice': {
        'number': 'INV-2027-0001',
        'status': 'sent',
        'customer_name': 'Example Customer With A Long Display Name',
        'customer_company': 'Example International Business Services Limited',
        'currency': 'USD',
        'total_minor': 49000,
        'issue_date': '2027-01-01T00:00:00Z',
        'due_date': '2027-01-15T00:00:00Z',
        'notes':
            'Thank you for choosing LeadTend for your '
            'international website and CRM project.',
        'items': [
          {
            'description': _longService,
            'quantity': 1,
            'unit_amount_minor': 49000,
          },
        ],
      },
      'checkout': {
        'paddle': {'enabled': false},
        'moonpay': {'enabled': false},
        'coinremitter': {'enabled': false},
      },
    }),
  );

  @override
  Future<Result<PublicAnalysisReport>> publicAnalysis(String token) async =>
      const Ok(
        PublicAnalysisReport({
          'business': {
            'name': 'Example International Business Services Limited',
            'category': 'Professional business services and consulting',
            'city': 'Berlin',
            'country_code': 'DE',
            'rating': 4.6,
            'review_count': 128,
          },
          'scores': {'website': 72, 'search_visibility': 58, 'trust': 81},
          'generated_at': '2027-01-01T00:00:00Z',
          'expires_at': '2027-02-01T00:00:00Z',
          'sections': [
            {
              'eyebrow': 'Online presence',
              'title': 'How customers find this business online',
              'summary':
                  'The business is visible in local search, but '
                  'international customers cannot yet book or buy '
                  'in their own language.',
              'bullets': [
                'Add English and German service pages with clear '
                    'published pricing.',
                'Answer reviews in the language the customer used.',
              ],
              'metrics': [
                {'label': 'Profile completeness', 'value': '72%'},
              ],
            },
          ],
          'services': [
            {
              'title': _longService,
              'tagline':
                  'A managed website and CRM that turns search '
                  'visitors into booked meetings.',
            },
          ],
        }),
      );
}

final class _FixtureOrdersRepository extends Fake implements OrdersRepository {
  @override
  Future<Result<JsonMap>> contract(String id) async => const Ok({
    'contract_hash': 'fixture-contract-hash',
    'body_markdown':
        'LeadTend provides the managed website, CRM and '
        'international lead generation service described in '
        'this order. Card billing is not activated yet, so '
        'LeadTend confirms how to pay before any charge. '
        'Either side may end the agreement in writing; work '
        'already delivered stays delivered.',
  });

  @override
  Future<Result<CheckoutInfo>> checkout(String id) async => const Ok(
    CheckoutInfo({
      'amount_minor': 49000,
      'currency': 'USD',
      'paddle_enabled': false,
      'moonpay_enabled': false,
      'confirmation':
          'LeadTend will confirm how to pay; your order and '
          'agreement are saved.',
    }),
  );
}

Widget _app(
  Widget page, {
  required bool light,
  required double scale,
  Session? session,
  Order? order,
}) {
  return ProviderScope(
    retry: noProviderRetry,
    overrides: [
      sessionProvider.overrideWithValue(session),
      capabilitiesProvider.overrideWithValue(
        session?.capabilities ?? const Capabilities.none(),
      ),
      authProvidersProvider.overrideWith(
        (ref) async => const AuthProviders(
          passwordEnabled: true,
          googleEnabled: true,
          registrationEnabled: true,
          emailVerificationRequired: true,
          mailConfigured: true,
        ),
      ),
      supportRepositoryProvider.overrideWithValue(_FixtureSupportRepository()),
      sharedDocumentsRepositoryProvider.overrideWithValue(
        _FixtureSharedDocumentsRepository(),
      ),
      ordersRepositoryProvider.overrideWithValue(_FixtureOrdersRepository()),
      orderDetailProvider.overrideWith(
        (ref, id) async => order ?? _order('draft'),
      ),
      funnelProvider.overrideWith(
        (ref, dimension) async => const [
          FunnelRow({'key': 'new_lead', 'count': 42}),
          FunnelRow({'key': 'qualified_for_proposal', 'count': 17}),
        ],
      ),
    ],
    child: MaterialApp(
      theme: withGoldenFont(light ? LtTheme.light() : LtTheme.dark()),
      home: Scaffold(body: page),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
    ),
  );
}

typedef _Probe = ({
  String name,
  String marker,
  Future<void> Function(WidgetTester tester, bool light, double scale) open,
});

Future<void> _pump(WidgetTester tester, Widget app) async {
  await tester.pumpWidget(app);
  await tester.pump(const Duration(milliseconds: 600));
  await tester.pump(const Duration(milliseconds: 600));
}

Future<void> _tapText(WidgetTester tester, String text) async {
  final finder = find.text(text).last;
  await tester.ensureVisible(finder);
  await tester.pump(const Duration(milliseconds: 300));
  await tester.tap(finder);
  await tester.pump(const Duration(milliseconds: 600));
  await tester.pump(const Duration(milliseconds: 600));
}

Future<void> _tapKey(WidgetTester tester, String key) async {
  final finder = find.byKey(Key(key));
  await tester.ensureVisible(finder);
  await tester.pump(const Duration(milliseconds: 300));
  await tester.tap(finder);
  await tester.pump(const Duration(milliseconds: 600));
  await tester.pump(const Duration(milliseconds: 600));
}

void main() {
  setUpAll(loadGoldenFonts);

  _Probe pageProbe({
    required String name,
    required String marker,
    required Widget Function() page,
    Future<void> Function(WidgetTester tester)? act,
    Session? session,
    Order? order,
  }) => (
    name: name,
    marker: marker,
    open: (tester, light, scale) async {
      await _pump(
        tester,
        _app(
          page(),
          light: light,
          scale: scale,
          session: session,
          order: order,
        ),
      );
      if (act != null) await act(tester);
    },
  );

  final probes = <_Probe>[
    pageProbe(
      name: 'splash page',
      marker: 'Business growth, tended.',
      page: SplashPage.new,
    ),
    pageProbe(
      name: 'welcome page',
      marker: 'Create account',
      page: WelcomePage.new,
    ),
    pageProbe(
      name: 'sign-in page',
      marker: 'Continue with Google',
      page: LoginPage.new,
    ),
    pageProbe(
      name: 'google sign-in fallback dialog',
      marker: 'Stay here',
      page: LoginPage.new,
      // The fallback dialog is the desktop (Windows) path; the
      // test binding otherwise reports Android, where the tap
      // starts the native browser flow instead.
      act: (tester) async {
        debugDefaultTargetPlatformOverride = TargetPlatform.windows;
        addTearDown(() => debugDefaultTargetPlatformOverride = null);
        await _tapKey(tester, 'login-google');
      },
    ),
    pageProbe(
      name: 'register page',
      marker: 'Start with LeadTend',
      page: RegisterPage.new,
    ),
    pageProbe(
      name: 'accept invitation signed out',
      marker: 'Join the workspace',
      page: AcceptInvitationPage.new,
    ),
    pageProbe(
      name: 'accept invitation signed in',
      marker: 'customer.with.a.long.address@example.com',
      page: AcceptInvitationPage.new,
      session: _session(const []),
    ),
    pageProbe(
      name: 'forgot password page',
      marker: 'Forgot your password?',
      page: ForgotPasswordPage.new,
    ),
    pageProbe(
      name: 'reset password page',
      marker: 'Set a new password',
      page: () => const ResetPasswordPage(
        initialToken: 'fixture-reset-token-from-the-email-link',
      ),
    ),
    pageProbe(
      name: 'verify email page',
      marker: 'Verify your email',
      page: () => const VerifyEmailPage(
        initialToken: 'fixture-verification-token-from-the-email-link',
      ),
    ),
    pageProbe(
      name: 'forbidden page',
      marker: 'No access to this section',
      page: () => const ForbiddenPage(
        permission: 'crm.leads.intelligence.exports.manage',
      ),
    ),
    pageProbe(
      name: 'legal document page',
      marker: 'Terms of Service for international business customers',
      page: () => const LegalDocumentPage(documentKey: 'terms'),
    ),
    pageProbe(
      name: 'shared link page',
      marker: 'Open a shared link',
      page: SharedLinkPage.new,
    ),
    pageProbe(
      name: 'shared invoice opened',
      marker: 'Invoice INV-2027-0001',
      page: SharedLinkPage.new,
      act: (tester) async {
        await tester.enterText(
          find.byKey(const Key('shared-link-field')),
          'https://leadtend.tech/invoices/fixture-token',
        );
        await _tapKey(tester, 'shared-link-open-button');
      },
    ),
    pageProbe(
      name: 'shared analysis opened',
      marker: 'Example International Business Services Limited',
      page: SharedLinkPage.new,
      act: (tester) async {
        await tester.enterText(
          find.byKey(const Key('shared-link-field')),
          'https://leadtend.tech/analysis/fixture-token',
        );
        await _tapKey(tester, 'shared-link-open-button');
      },
    ),
    // Remaining customer order-detail dialogs and the
    // intelligence save-view dialog.
    pageProbe(
      name: 'order detail page',
      marker: _longService,
      page: () => const OrderDetailPage(orderId: 'order-1'),
      session: _session(const [Perm.ordersUpdate]),
    ),
    pageProbe(
      name: 'service agreement dialog',
      marker: 'I accept the service agreement',
      page: () => const OrderDetailPage(orderId: 'order-1'),
      session: _session(const [Perm.ordersUpdate]),
      act: (tester) => _tapText(tester, 'Review & accept agreement'),
    ),
    pageProbe(
      name: 'payment not available dialog',
      marker: 'Payment not available yet',
      page: () => const OrderDetailPage(orderId: 'order-1'),
      session: _session(const [Perm.ordersUpdate]),
      act: (tester) => _tapText(tester, 'Pay now'),
    ),
    pageProbe(
      name: 'refund request dialog',
      marker: 'Request a refund',
      page: () => const OrderDetailPage(orderId: 'order-1'),
      session: _session(const [Perm.ordersUpdate]),
      order: _order('paid', paymentStatus: 'paid'),
      act: (tester) => _tapText(tester, 'Request refund'),
    ),
    pageProbe(
      name: 'save order changes confirm',
      marker: 'Save order changes?',
      page: () => const OrderDetailPage(orderId: 'order-1'),
      session: _session(const [Perm.ordersUpdate]),
      act: (tester) async {
        await _tapText(tester, 'Edit order');
        await _tapText(tester, 'Review & save');
      },
    ),
    pageProbe(
      name: 'staff order status transition confirm',
      marker: 'Move order to Paid?',
      page: () => const OrderDetailPage(orderId: 'order-1'),
      session: _session(const [Perm.ordersManage]),
      order: _order('pending_payment'),
      act: (tester) => _tapText(tester, 'Move to Paid'),
    ),
    pageProbe(
      name: 'intelligence save view dialog',
      marker: 'Save view on this device',
      page: IntelligencePage.new,
      session: _session(const []),
      act: (tester) => _tapText(tester, 'Save view'),
    ),
  ];

  for (final probe in probes) {
    group('${probe.name} at large text', () {
      Future<void> openProbe(
        WidgetTester tester, {
        required bool light,
        required double scale,
        Size size = const Size(360, 4000),
      }) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await probe.open(tester, light, scale);
        expect(
          find.textContaining(probe.marker),
          findsWidgets,
          reason: '${probe.name} marker "${probe.marker}" missing',
        );
      }

      for (final scale in [1.3, 2.0]) {
        for (final light in [true, false]) {
          testWidgets(
            '360dp no overflow at ${scale}x ${light ? 'light' : 'dark'}',
            (tester) async {
              await openProbe(tester, light: light, scale: scale);
              expect(
                tester.takeException(),
                isNull,
                reason: '${probe.name} overflow at ${scale}x',
              );
            },
          );
        }
      }
      testWidgets('1280dp no overflow at 2.0x dark', (tester) async {
        await openProbe(
          tester,
          light: false,
          scale: 2,
          size: const Size(1280, 4000),
        );
        expect(tester.takeException(), isNull);
      });
      testWidgets('tap and labeled target guidelines at 360dp 1.3x', (
        tester,
      ) async {
        final handle = tester.ensureSemantics();
        await openProbe(tester, light: true, scale: 1.3);
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        handle.dispose();
      });
    });
  }
}
