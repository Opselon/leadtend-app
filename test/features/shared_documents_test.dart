// Public shared documents: payload-contract tests capture the
// exact method/path the real datasource emits for the three
// public GETs (token percent-encoded); widget tests prove a
// pasted invoice/analysis link opens the right document, the
// field clears, provider state renders honestly (disabled stays
// disabled, CoinRemitter live), a MoonPay button appears only
// when the server enables it, refusals show verbatim, and an
// empty/malformed paste fetches nothing. Fixtures are labelled
// test data only.
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/network/api_client.dart';
import 'package:leadtend_app/core/storage/secure_cookie_store.dart';
import 'package:leadtend_app/features/shared_documents/data/shared_documents_datasource.dart';
import 'package:leadtend_app/features/shared_documents/domain/shared_documents.dart';
import 'package:leadtend_app/features/shared_documents/domain/shared_documents_repository.dart';
import 'package:leadtend_app/features/shared_documents/presentation/pages/shared_link_page.dart';
import 'package:leadtend_app/features/shared_documents/presentation/widgets/checkout_providers_card.dart';
import 'package:material_ui/material_ui.dart';

final class _CaptureAdapter implements HttpClientAdapter {
  final List<(String, String)> calls = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    calls.add((options.method, options.uri.path));
    return ResponseBody.fromString(
      jsonEncode(const {'brand': 'LeadTend', 'plans': <Object?>[]}),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

final class _FakeSharedDocuments implements SharedDocumentsRepository {
  int invoiceCalls = 0;
  int analysisCalls = 0;
  bool moonpayEnabled = false;
  bool refuse = false;

  @override
  Future<Result<PublicCheckoutConfig>> checkoutConfig() async => const Ok(
    PublicCheckoutConfig({
      'brand': 'LeadTend',
      'plans': [
        {'key': 'fixture-plan'},
      ],
      'paddle': {'enabled': false, 'public_key': 'fixture-key'},
      'moonpay': {'enabled': false},
      'coinremitter': {'enabled': true},
    }),
  );

  @override
  Future<Result<PublicInvoice>> publicInvoice(String token) async {
    invoiceCalls++;
    if (refuse) return const Err(NotFoundFailure('Invoice not found'));
    return Ok(
      PublicInvoice({
        'invoice': {
          'number': 'INV-FIXTURE-1',
          'status': 'sent',
          'customer_name': 'Fixture Customer',
          'currency': 'USD',
          'total_minor': 9000,
          'issue_date': '2026-12-31T00:00:00Z',
          'due_date': '2027-01-15T00:00:00Z',
          'items': [
            {
              'description': 'Fixture service',
              'quantity': 1,
              'unit_amount_minor': 9000,
            },
          ],
        },
        'checkout': {
          'paddle': {'enabled': false},
          'moonpay': {'enabled': moonpayEnabled},
          'payable': {
            'moonpay_paylink_url': 'https://pay.example.test/fixture',
          },
        },
      }),
    );
  }

  @override
  Future<Result<PublicAnalysisReport>> publicAnalysis(String token) async {
    analysisCalls++;
    if (refuse) return const Err(NotFoundFailure('Analysis not found'));
    return const Ok(
      PublicAnalysisReport({
        'business': {
          'name': 'Fixture Bakery',
          'category': 'Bakery',
          'city': 'Fixture City',
          'rating': 4.5,
          'review_count': 42,
        },
        'generated_at': '2026-12-31T00:00:00Z',
        'scores': {'overall': 61, 'reputation': 80},
        'sections': [
          {
            'eyebrow': 'Reputation',
            'title': 'Your strongest asset',
            'summary': 'Fixture summary.',
            'bullets': ['Fixture bullet.'],
            'metrics': [
              {'label': 'Reviews', 'value': '42'},
            ],
          },
        ],
        'services': [
          {'title': 'Fixture Website', 'tagline': 'Fixture tagline'},
        ],
      }),
    );
  }
}

Widget _host(_FakeSharedDocuments fake, Widget child) => ProviderScope(
  overrides: [sharedDocumentsRepositoryProvider.overrideWithValue(fake)],
  child: MaterialApp(home: Scaffold(body: child)),
);

void main() {
  test('datasource emits the three public GET paths', () async {
    final adapter = _CaptureAdapter();
    final dio = Dio(
      BaseOptions(
        baseUrl: 'https://api.example.test',
        validateStatus: (_) => true,
      ),
    )..httpClientAdapter = adapter;
    final source = SharedDocumentsDataSource(
      ApiClient(cookieStore: SecureCookieStore(), dio: dio),
    );
    await source.checkoutConfig();
    await source.publicInvoice('abc/def');
    await source.publicAnalysis('abc def');
    expect(adapter.calls, [
      ('GET', '/api/v1/public/checkout/config'),
      ('GET', '/api/v1/public/invoices/abc%2Fdef'),
      ('GET', '/api/v1/public/analysis/abc%20def'),
    ]);
  });

  test('provider keys are never surfaced by the entities', () {
    const config = PublicCheckoutConfig({
      'paddle': {'enabled': false, 'public_key': 'fixture-key'},
      'coinremitter': {'enabled': true},
    });
    expect(config.providers.map((p) => (p.name, p.enabled)), [
      ('paddle', false),
      ('coinremitter', true),
    ]);
    expect(config.anyProviderEnabled, isTrue);
  });

  testWidgets('checkout card shows honest provider state', (tester) async {
    final fake = _FakeSharedDocuments();
    await tester.pumpWidget(_host(fake, const CheckoutProvidersCard()));
    await tester.pumpAndSettle();
    expect(find.text('Paddle (card)'), findsOneWidget);
    expect(find.text('Not available yet'), findsNWidgets(2));
    expect(find.text('CoinRemitter (Bitcoin)'), findsOneWidget);
    expect(find.text('Available'), findsOneWidget);
    expect(find.textContaining('fixture-key'), findsNothing);
  });

  testWidgets('pasted invoice link opens, field clears, no pay button '
      'while MoonPay disabled', (tester) async {
    final fake = _FakeSharedDocuments();
    await tester.pumpWidget(_host(fake, const SharedLinkPage()));
    await tester.enterText(
      find.byKey(const Key('shared-link-field')),
      'https://leadtend.tech/invoices/${'a' * 64}',
    );
    await tester.tap(find.byKey(const Key('shared-link-open-button')));
    await tester.pumpAndSettle();
    expect(fake.invoiceCalls, 1);
    expect(find.byKey(const Key('shared-invoice-view')), findsOneWidget);
    expect(find.textContaining('INV-FIXTURE-1'), findsOneWidget);
    expect(find.textContaining(r'$90'), findsWidgets);
    expect(
      find.byKey(const Key('shared-invoice-moonpay-button')),
      findsNothing,
    );
    final field = tester.widget<TextField>(
      find.byKey(const Key('shared-link-field')),
    );
    expect(field.controller!.text, isEmpty);
  });

  testWidgets('MoonPay button appears only when server enables it', (
    tester,
  ) async {
    final fake = _FakeSharedDocuments()..moonpayEnabled = true;
    await tester.pumpWidget(_host(fake, const SharedLinkPage()));
    await tester.enterText(
      find.byKey(const Key('shared-link-field')),
      'b' * 64,
    );
    await tester.tap(find.byKey(const Key('shared-link-open-button')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('shared-invoice-moonpay-button')),
      findsOneWidget,
    );
  });

  testWidgets('pasted analysis link opens the report', (tester) async {
    final fake = _FakeSharedDocuments();
    await tester.pumpWidget(_host(fake, const SharedLinkPage()));
    await tester.enterText(
      find.byKey(const Key('shared-link-field')),
      'https://leadtend.tech/analysis/${'c' * 64}',
    );
    await tester.tap(find.byKey(const Key('shared-link-open-button')));
    await tester.pumpAndSettle();
    expect(fake.analysisCalls, 1);
    expect(find.textContaining('Fixture Bakery'), findsOneWidget);
    expect(find.textContaining('Overall 61/100'), findsOneWidget);
    expect(find.textContaining('Your strongest asset'), findsOneWidget);
    expect(find.textContaining('Fixture Website'), findsOneWidget);
  });

  testWidgets('refusal shows verbatim; empty and malformed paste '
      'fetch nothing', (tester) async {
    final fake = _FakeSharedDocuments()..refuse = true;
    await tester.pumpWidget(_host(fake, const SharedLinkPage()));
    await tester.tap(find.byKey(const Key('shared-link-open-button')));
    await tester.pumpAndSettle();
    expect(fake.invoiceCalls + fake.analysisCalls, 0);
    await tester.enterText(
      find.byKey(const Key('shared-link-field')),
      'https://leadtend.tech/invoices/%zz',
    );
    await tester.tap(find.byKey(const Key('shared-link-open-button')));
    await tester.pumpAndSettle();
    expect(fake.invoiceCalls + fake.analysisCalls, 0);
    await tester.enterText(
      find.byKey(const Key('shared-link-field')),
      'd' * 64,
    );
    await tester.tap(find.byKey(const Key('shared-link-open-button')));
    await tester.pumpAndSettle();
    expect(find.text('Invoice not found'), findsOneWidget);
  });
}
