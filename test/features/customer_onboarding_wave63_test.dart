// Wave 63: customer onboarding. Payload-contract tests capture
// the exact method/path/body the real repository emits (verified
// against the backend onboarding.rs handlers); widget tests prove
// the page fetches/renders only with `customer.onboarding.view`,
// view-only sessions get no mutation controls, the email OTP flow
// works end to end, SMS states stay honest, claiming a lookup
// candidate resends the matching fields, and needs save preserves
// the stored source. Fixture PII is obviously fake.
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/network/api_client.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/storage/secure_cookie_store.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/customer_onboarding/customer_onboarding.dart';
import 'package:leadtend_app/features/customer_onboarding/data/datasources/customer_onboarding_remote_datasource.dart';
import 'package:leadtend_app/features/customer_onboarding/data/repositories/customer_onboarding_repository_impl.dart';
import 'package:material_ui/material_ui.dart';

final class _CaptureAdapter implements HttpClientAdapter {
  final List<(String, String, Object?)> calls = [];
  final List<(int, String)> responses = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    calls.add((options.method, options.path, options.data));
    final (status, body) = responses.isEmpty
        ? (200, '{}')
        : responses.removeAt(0);
    return ResponseBody.fromString(
      body,
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

const _stateJson = <String, Object?>{
  'profile': {
    'user_id': 'user-1',
    'workspace_id': 'ws-1',
    'full_name': 'Fixture Owner',
    'phone': '+15551234567',
    'phone_verified_at': null,
  },
  'email': 'owner@example.com',
  'email_verified': false,
  'phone_verification': 'not_configured',
  'onboarding': {
    'source': 'support_invite',
    'invite_reference': 'inv-1',
    'current_step': 'needs',
    'goals': ['More bookings'],
    'needs': ['website'],
    'timeframe': '30_days',
    'completed_at': null,
  },
  'claim': {
    'id': 'claim-1',
    'lead_id': 'lead-1',
    'business_id': 'biz-1',
    'status': 'pending',
    'match_method': 'phone',
    'matched_fields': ['business_name'],
    'created_at': '2026-12-30T00:00:00Z',
    'updated_at': '2026-12-30T00:00:00Z',
  },
  'engine': {
    'status': 'awaiting_ownership_verification',
    'progress_percent': 60,
    'steps': [
      {'key': 'email_verified', 'done': false},
      {'key': 'phone_added', 'done': true},
      {'key': 'business_claimed', 'done': true},
      {'key': 'needs_captured', 'done': true},
      {'key': 'ownership_verified', 'done': false},
    ],
    'next_actions': ['email_verified', 'ownership_verified'],
    'top_needs': ['website'],
    'offers': [
      {
        'need': 'website',
        'service_slug': 'business-website-design',
        'title': 'Build or upgrade the business website',
        'basis': 'selected_need',
        'price': 'see_pricing_api',
      },
    ],
    'phone_verified': false,
    'claim_status': 'pending',
    'timeframe_estimate': {
      'basis': 'remaining_onboarding_steps',
      'estimated_days': 4,
      'label': 'estimate_only',
    },
  },
  'fast_track': true,
};

OnboardingState _state({
  bool emailVerified = false,
  BusinessClaim? claim,
  List<OnboardingOffer> offers = const [
    OnboardingOffer(
      need: 'website',
      serviceSlug: 'business-website-design',
      title: 'Build or upgrade the business website',
      basis: 'selected_need',
      price: 'see_pricing_api',
    ),
  ],
}) => OnboardingState(
  email: 'owner@example.com',
  emailVerified: emailVerified,
  phone: '+15551234567',
  phoneVerification: 'not_configured',
  source: 'support_invite',
  inviteReference: 'inv-1',
  currentStep: 'needs',
  goals: const ['More bookings'],
  needs: const ['website'],
  timeframe: '30_days',
  claim: claim,
  fastTrack: true,
  engine: OnboardingEngine(
    status: claim == null ? 'in_progress' : 'awaiting_ownership_verification',
    progressPercent: 40,
    steps: [
      EngineStep(key: 'email_verified', done: emailVerified),
      const EngineStep(key: 'phone_added', done: true),
      EngineStep(key: 'business_claimed', done: claim != null),
      const EngineStep(key: 'needs_captured', done: true),
      const EngineStep(key: 'ownership_verified', done: false),
    ],
    nextActions: const ['email_verified'],
    topNeeds: const ['website'],
    offers: offers,
    phoneVerified: false,
    claimStatus: claim?.status ?? 'none',
    timeframeEstimate: const TimeframeEstimate(
      basis: 'remaining_onboarding_steps',
      estimatedDays: 6,
      label: 'estimate_only',
    ),
  ),
);

final class _FakeOnboardingRepository implements CustomerOnboardingRepository {
  final List<Result<OnboardingState>> stateResults = [];
  int stateCalls = 0;
  int emailRequestCalls = 0;
  final List<String> emailVerifyCodes = [];
  final List<String> phoneSaves = [];
  int phoneRequestCalls = 0;
  final List<String> phoneVerifyCodes = [];
  BusinessLookupInput? lookupInput;
  ClaimBusinessInput? claimInput;
  NeedsInput? needsInput;
  OnboardingState? needsResult;

  @override
  Future<Result<OnboardingState>> state() async {
    stateCalls++;
    if (stateResults.isNotEmpty) return stateResults.removeAt(0);
    return Ok(_state());
  }

  @override
  Future<Result<OtpRequestResult>> requestEmailOtp() async {
    emailRequestCalls++;
    return const Ok(
      OtpRequestResult(
        status: 'requested',
        channel: 'email',
        delivery: 'queued',
        expiresInSeconds: 600,
      ),
    );
  }

  @override
  Future<Result<OtpVerifyResult>> verifyEmailOtp(String code) async {
    emailVerifyCodes.add(code);
    return const Ok(OtpVerifyResult(status: 'email_verified'));
  }

  @override
  Future<Result<PhoneUpdateResult>> setPhone(String phone) async {
    phoneSaves.add(phone);
    return const Ok(
      PhoneUpdateResult(
        phone: '+15551234567',
        phoneVerification: 'not_configured',
      ),
    );
  }

  @override
  Future<Result<OtpRequestResult>> requestPhoneOtp() async {
    phoneRequestCalls++;
    return const Ok(
      OtpRequestResult(
        status: 'not_configured',
        channel: 'phone',
        delivery: 'none',
        message:
            'SMS provider is not configured; phone is stored '
            'but not verified.',
      ),
    );
  }

  @override
  Future<Result<OtpVerifyResult>> verifyPhoneOtp(String code) async {
    phoneVerifyCodes.add(code);
    return const Ok(OtpVerifyResult(status: 'phone_verified'));
  }

  @override
  Future<Result<BusinessLookupResult>> lookupBusiness(
    BusinessLookupInput input,
  ) async {
    lookupInput = input;
    return const Ok(
      BusinessLookupResult(
        found: true,
        question: 'Is this your business?',
        candidates: [
          BusinessCandidate(
            id: 'lead-1',
            businessName: 'Fixture Dental',
            category: 'Dentist',
            city: 'Miami',
            countryCode: 'US',
            websiteUrl: 'https://fixture-dental.example.com',
            rating: 4.5,
            reviewCount: 120,
            matchMethod: 'phone',
          ),
        ],
      ),
    );
  }

  @override
  Future<Result<ClaimResult>> claimBusiness(ClaimBusinessInput input) async {
    claimInput = input;
    return const Ok(
      ClaimResult(
        claimId: 'claim-1',
        businessId: 'biz-1',
        leadId: 'lead-1',
        status: 'pending',
        nextStep: 'needs',
        message:
            'Ownership is pending verification; complete '
            'business verification to prove it.',
      ),
    );
  }

  @override
  Future<Result<OnboardingState>> saveNeeds(NeedsInput input) async {
    needsInput = input;
    return Ok(needsResult ?? _state());
  }
}

Capabilities _caps(List<String> keys) => Capabilities(
  roleKey: 'customer',
  roleName: 'Customer',
  permissions: [
    for (final key in keys) GrantedPermission(key: key, scope: 'all'),
  ],
);

Future<void> _pump(
  WidgetTester tester,
  _FakeOnboardingRepository repo,
  List<String> keys,
) async {
  tester.view.physicalSize = const Size(430, 3400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      retry: noProviderRetry,
      overrides: [
        customerOnboardingRepositoryProvider.overrideWithValue(repo),
        capabilitiesProvider.overrideWithValue(_caps(keys)),
      ],
      child: MaterialApp(
        theme: LtTheme.light(),
        home: const Scaffold(body: CustomerOnboardingPage()),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _tap(WidgetTester tester, Key key) async {
  await tester.ensureVisible(find.byKey(key));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(key));
  await tester.pumpAndSettle();
}

void main() {
  group('payload contracts', () {
    late _CaptureAdapter adapter;
    late CustomerOnboardingRepositoryImpl repo;

    setUp(() {
      adapter = _CaptureAdapter();
      final dio = Dio(
        BaseOptions(
          baseUrl: 'https://example.invalid',
          validateStatus: (_) => true,
        ),
      )..httpClientAdapter = adapter;
      repo = CustomerOnboardingRepositoryImpl(
        CustomerOnboardingRemoteDataSource(
          ApiClient(cookieStore: SecureCookieStore(), dio: dio),
        ),
      );
    });

    test('state parses the full flat envelope', () async {
      adapter.responses.add((200, jsonEncode(_stateJson)));
      final result = await repo.state();
      expect(adapter.calls.single.$1, 'GET');
      expect(adapter.calls.single.$2, '/api/v1/customer/onboarding');
      final state = result.valueOrNull!;
      expect(state.email, 'owner@example.com');
      expect(state.emailVerified, isFalse);
      expect(state.phone, '+15551234567');
      expect(state.phoneVerified, isFalse);
      expect(state.smsProviderConfigured, isFalse);
      expect(state.source, 'support_invite');
      expect(state.inviteReference, 'inv-1');
      expect(state.goals, ['More bookings']);
      expect(state.needs, ['website']);
      expect(state.timeframe, '30_days');
      expect(state.fastTrack, isTrue);
      expect(state.claim?.status, 'pending');
      expect(state.claim?.matchMethod, 'phone');
      expect(state.engine.progressPercent, 60);
      expect(state.engine.steps, hasLength(5));
      expect(state.engine.offers.single.serviceSlug, 'business-website-design');
      expect(state.engine.offers.single.price, 'see_pricing_api');
      expect(state.engine.timeframeEstimate?.estimatedDays, 4);
      expect(state.engine.timeframeEstimate?.label, 'estimate_only');
    });

    test('email OTP request/verify exact paths and body', () async {
      adapter.responses.addAll([
        (
          200,
          jsonEncode({
            'status': 'requested',
            'channel': 'email',
            'delivery': 'queued',
            'expires_in_seconds': 600,
          }),
        ),
        (200, jsonEncode({'status': 'already_verified', 'delivery': 'none'})),
        (200, jsonEncode({'status': 'email_verified'})),
      ]);
      final requested = await repo.requestEmailOtp();
      expect(requested.valueOrNull?.requested, isTrue);
      expect(requested.valueOrNull?.expiresInSeconds, 600);
      final already = await repo.requestEmailOtp();
      expect(already.valueOrNull?.alreadyVerified, isTrue);
      final verified = await repo.verifyEmailOtp('123456');
      expect(verified.valueOrNull?.status, 'email_verified');
      expect(adapter.calls[0].$1, 'POST');
      expect(
        adapter.calls[0].$2,
        '/api/v1/customer/onboarding/email-otp/request',
      );
      expect(
        adapter.calls[2].$2,
        '/api/v1/customer/onboarding/email-otp/verify',
      );
      expect(adapter.calls[2].$3, {'code': '123456'});
    });

    test('phone save/request/verify exact paths and bodies', () async {
      adapter.responses.addAll([
        (
          200,
          jsonEncode({
            'phone': '+15551234567',
            'phone_verification': 'not_configured',
          }),
        ),
        (
          200,
          jsonEncode({
            'status': 'not_configured',
            'channel': 'phone',
            'delivery': 'none',
            'message':
                'SMS provider is not configured; phone is '
                'stored but not verified.',
          }),
        ),
        (200, jsonEncode({'status': 'phone_verified'})),
      ]);
      final saved = await repo.setPhone('+1 555 123 4567');
      expect(saved.valueOrNull?.phone, '+15551234567');
      expect(saved.valueOrNull?.smsProviderConfigured, isFalse);
      final requested = await repo.requestPhoneOtp();
      expect(requested.valueOrNull?.smsUnavailable, isTrue);
      expect(requested.valueOrNull?.message, contains('not configured'));
      final verified = await repo.verifyPhoneOtp('654321');
      expect(verified.valueOrNull?.status, 'phone_verified');
      expect(adapter.calls[0].$1, 'PUT');
      expect(adapter.calls[0].$2, '/api/v1/customer/onboarding/phone');
      expect(adapter.calls[0].$3, {'phone': '+1 555 123 4567'});
      expect(
        adapter.calls[1].$2,
        '/api/v1/customer/onboarding/phone-otp/request',
      );
      expect(
        adapter.calls[2].$2,
        '/api/v1/customer/onboarding/phone-otp/verify',
      );
      expect(adapter.calls[2].$3, {'code': '654321'});
    });

    test('lookup omits empty fields, parses candidates', () async {
      adapter.responses.add((
        200,
        jsonEncode({
          'found': true,
          'question': 'Is this your business?',
          'candidates': [
            {
              'id': 'lead-1',
              'business_name': 'Fixture Dental',
              'category': 'Dentist',
              'industry_group': 'Healthcare',
              'city': 'Miami',
              'country_code': 'US',
              'website_url': 'https://fixture-dental.example.com',
              'instagram': null,
              'facebook': null,
              'telegram': null,
              'rating': 4.5,
              'review_count': 120,
              'match_method': 'phone',
            },
          ],
        }),
      ));
      final result = await repo.lookupBusiness(
        const BusinessLookupInput(phone: '+15551234567', website: '  '),
      );
      expect(adapter.calls.single.$1, 'POST');
      expect(
        adapter.calls.single.$2,
        '/api/v1/customer/onboarding/business/lookup',
      );
      expect(adapter.calls.single.$3, {'phone': '+15551234567'});
      final lookup = result.valueOrNull!;
      expect(lookup.found, isTrue);
      expect(lookup.question, 'Is this your business?');
      expect(lookup.candidates.single.businessName, 'Fixture Dental');
      expect(lookup.candidates.single.rating, 4.5);
      expect(lookup.candidates.single.matchMethod, 'phone');
    });

    test('claim resends match fields, parses 201 pending', () async {
      adapter.responses.add((
        201,
        jsonEncode({
          'claim_id': 'claim-1',
          'business_id': 'biz-1',
          'lead_id': 'lead-1',
          'status': 'pending',
          'next_step': 'needs',
          'message':
              'Ownership is pending verification; complete '
              'business verification to prove it.',
        }),
      ));
      final result = await repo.claimBusiness(
        const ClaimBusinessInput(
          leadId: 'lead-1',
          businessName: 'Fixture Dental',
          phone: '+15551234567',
          city: 'Miami',
        ),
      );
      expect(adapter.calls.single.$1, 'POST');
      expect(
        adapter.calls.single.$2,
        '/api/v1/customer/onboarding/business/claim',
      );
      expect(adapter.calls.single.$3, {
        'lead_id': 'lead-1',
        'business_name': 'Fixture Dental',
        'phone': '+15551234567',
        'city': 'Miami',
      });
      expect(result.valueOrNull?.status, 'pending');
      expect(result.valueOrNull?.nextStep, 'needs');
    });

    test('needs save sends arrays + preserved source, parses state', () async {
      adapter.responses.addAll([
        (200, jsonEncode(_stateJson)),
        (200, jsonEncode(_stateJson)),
      ]);
      final result = await repo.saveNeeds(
        const NeedsInput(
          goals: ['More bookings'],
          needs: ['website', 'crm'],
          timeframe: 'immediate',
          source: 'support_invite',
          inviteReference: 'inv-1',
        ),
      );
      expect(adapter.calls[0].$1, 'PUT');
      expect(adapter.calls[0].$2, '/api/v1/customer/onboarding/needs');
      expect(adapter.calls[0].$3, {
        'goals': ['More bookings'],
        'needs': ['website', 'crm'],
        'timeframe': 'immediate',
        'source': 'support_invite',
        'invite_reference': 'inv-1',
      });
      expect(result.valueOrNull?.engine.progressPercent, 60);
      // Unknown/absent source is omitted, never invented.
      await repo.saveNeeds(
        const NeedsInput(goals: [], needs: [], source: 'bogus'),
      );
      expect(adapter.calls[1].$3, {'goals': <String>[], 'needs': <String>[]});
    });

    test('error envelope surfaces verbatim', () async {
      adapter.responses.add((
        422,
        jsonEncode({
          'error': {'code': 'validation', 'message': 'invalid code'},
        }),
      ));
      final result = await repo.verifyEmailOtp('000000');
      expect(result.failureOrNull?.message, 'invalid code');
    });
  });

  group('widgets', () {
    testWidgets('no view permission: no render, zero fetch', (tester) async {
      final repo = _FakeOnboardingRepository();
      await _pump(tester, repo, const [Perm.customerOnboardingManage]);
      expect(find.text('Get set up'), findsNothing);
      expect(find.text('Your setup progress'), findsNothing);
      expect(repo.stateCalls, 0);
    });

    testWidgets('view-only shows state, no mutation controls', (tester) async {
      final repo = _FakeOnboardingRepository();
      await _pump(tester, repo, const [Perm.customerOnboardingView]);
      expect(repo.stateCalls, 1);
      expect(find.text('Get set up'), findsOneWidget);
      expect(find.text('40%'), findsOneWidget);
      expect(find.text('Verify your email'), findsOneWidget);
      expect(find.text('owner@example.com'), findsOneWidget);
      expect(
        find.text('Build or upgrade the business website'),
        findsOneWidget,
      );
      expect(find.text('See pricing'), findsOneWidget);
      for (final key in const [
        Key('onboarding-email-request'),
        Key('onboarding-phone-save'),
        Key('onboarding-phone-request'),
        Key('onboarding-lookup-search'),
        Key('onboarding-manual-claim'),
        Key('onboarding-goal-add'),
        Key('onboarding-needs-save'),
      ]) {
        expect(find.byKey(key), findsNothing, reason: '$key must be hidden');
      }
      final chip = tester.widget<FilterChip>(
        find.byKey(const Key('onboarding-need-website')),
      );
      expect(chip.onSelected, isNull);
      expect(chip.selected, isTrue);
    });

    testWidgets('email OTP flow verifies and refreshes state', (tester) async {
      final repo = _FakeOnboardingRepository()
        ..stateResults.addAll([Ok(_state()), Ok(_state(emailVerified: true))]);
      await _pump(tester, repo, const [
        Perm.customerOnboardingView,
        Perm.customerOnboardingManage,
      ]);
      await _tap(tester, const Key('onboarding-email-request'));
      expect(repo.emailRequestCalls, 1);
      expect(find.textContaining('expires in 10 minutes'), findsOneWidget);
      await tester.enterText(
        find.byKey(const Key('onboarding-email-code')),
        '123456',
      );
      await tester.pumpAndSettle();
      await _tap(tester, const Key('onboarding-email-verify'));
      expect(repo.emailVerifyCodes, ['123456']);
      expect(repo.stateCalls, 2);
      expect(find.text('Email verified'), findsOneWidget);
      expect(find.byKey(const Key('onboarding-email-request')), findsNothing);
    });

    testWidgets('phone SMS not-configured is honest, no code entry', (
      tester,
    ) async {
      final repo = _FakeOnboardingRepository();
      await _pump(tester, repo, const [
        Perm.customerOnboardingView,
        Perm.customerOnboardingManage,
      ]);
      expect(
        find.textContaining('SMS verification is not available yet'),
        findsOneWidget,
      );
      await _tap(tester, const Key('onboarding-phone-request'));
      expect(repo.phoneRequestCalls, 1);
      expect(
        find.textContaining('SMS provider is not configured'),
        findsOneWidget,
      );
      expect(find.byKey(const Key('onboarding-phone-code')), findsNothing);
      expect(find.byKey(const Key('onboarding-phone-verify')), findsNothing);
    });

    testWidgets('lookup + claim resends the matching fields', (tester) async {
      final repo = _FakeOnboardingRepository()
        ..stateResults.addAll([
          Ok(_state()),
          Ok(
            _state(
              claim: const BusinessClaim(
                id: 'claim-1',
                status: 'pending',
                leadId: 'lead-1',
                businessId: 'biz-1',
                matchMethod: 'phone',
              ),
            ),
          ),
        ]);
      await _pump(tester, repo, const [
        Perm.customerOnboardingView,
        Perm.customerOnboardingManage,
      ]);
      await tester.enterText(
        find.byKey(const Key('onboarding-lookup-phone')),
        '+15551234567',
      );
      await tester.enterText(
        find.byKey(const Key('onboarding-lookup-name')),
        'Fixture Dental',
      );
      await tester.enterText(
        find.byKey(const Key('onboarding-lookup-city')),
        'Miami',
      );
      await tester.pumpAndSettle();
      await _tap(tester, const Key('onboarding-lookup-search'));
      expect(repo.lookupInput?.phone, '+15551234567');
      expect(find.text('Is this your business?'), findsOneWidget);
      // Candidate card (the lookup field holds the same text).
      expect(find.text('Fixture Dental'), findsWidgets);
      expect(find.text('Matched by phone'), findsOneWidget);
      await _tap(tester, const Key('onboarding-claim-lead-1'));
      expect(repo.claimInput?.leadId, 'lead-1');
      expect(repo.claimInput?.phone, '+15551234567');
      expect(repo.claimInput?.businessName, 'Fixture Dental');
      expect(repo.claimInput?.city, 'Miami');
      expect(
        find.textContaining('Ownership is pending verification'),
        findsWidgets,
      );
    });

    testWidgets('manual claim sends the entered business', (tester) async {
      final repo = _FakeOnboardingRepository();
      await _pump(tester, repo, const [
        Perm.customerOnboardingView,
        Perm.customerOnboardingManage,
      ]);
      // Claim stays disabled until a business name exists.
      expect(
        tester
            .widget<FilledButton>(
              find.byKey(const Key('onboarding-manual-claim')),
            )
            .onPressed,
        isNull,
      );
      await tester.enterText(
        find.byKey(const Key('onboarding-manual-name')),
        'Fixture Bakery',
      );
      await tester.enterText(
        find.byKey(const Key('onboarding-manual-city')),
        'Austin',
      );
      await tester.pumpAndSettle();
      await _tap(tester, const Key('onboarding-manual-claim'));
      expect(repo.claimInput?.leadId, isNull);
      expect(repo.claimInput?.businessName, 'Fixture Bakery');
      expect(repo.claimInput?.city, 'Austin');
    });

    testWidgets('needs save payload + offers refresh from response', (
      tester,
    ) async {
      final repo = _FakeOnboardingRepository()
        ..needsResult = _state(
          offers: const [
            OnboardingOffer(
              need: 'crm',
              serviceSlug: 'crm-system-development',
              title: 'Set up a customer CRM',
              basis: 'selected_need',
              price: 'see_pricing_api',
            ),
          ],
        );
      await _pump(tester, repo, const [
        Perm.customerOnboardingView,
        Perm.customerOnboardingManage,
      ]);
      await _tap(tester, const Key('onboarding-need-crm'));
      await tester.enterText(
        find.byKey(const Key('onboarding-goal')),
        'Fewer no-shows',
      );
      await tester.pumpAndSettle();
      await _tap(tester, const Key('onboarding-goal-add'));
      await _tap(tester, const Key('onboarding-timeframe-immediate'));
      await _tap(tester, const Key('onboarding-needs-save'));
      expect(repo.needsInput?.needs, ['website', 'crm']);
      expect(repo.needsInput?.goals, ['More bookings', 'Fewer no-shows']);
      expect(repo.needsInput?.timeframe, 'immediate');
      // Stored origin echoed back: fast track survives the save.
      expect(repo.needsInput?.source, 'support_invite');
      expect(repo.needsInput?.inviteReference, 'inv-1');
      expect(find.text('Set up a customer CRM'), findsOneWidget);
    });

    testWidgets('load error is honest with retry', (tester) async {
      final repo = _FakeOnboardingRepository()
        ..stateResults.addAll([
          const Err(ServerFailure('Boom', code: 'internal')),
          Ok(_state()),
        ]);
      await _pump(tester, repo, const [Perm.customerOnboardingView]);
      expect(find.text('Could not load'), findsOneWidget);
      expect(find.text('Boom'), findsOneWidget);
      await tester.tap(find.text('Try again'));
      await tester.pumpAndSettle();
      expect(find.text('Your setup progress'), findsOneWidget);
      expect(repo.stateCalls, 2);
    });
  });
}
