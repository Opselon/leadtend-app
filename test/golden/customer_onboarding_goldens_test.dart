@Tags(['golden'])
library;

// Golden screenshot of the wave 63 customer onboarding page
// (light mobile) with fixture state only: progress header with
// the steps checklist, verified email, phone with the honest
// SMS-not-available note, and a pending business claim. Fixture
// PII is obviously fake.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/customer_onboarding/customer_onboarding.dart';
import 'package:material_ui/material_ui.dart';

import '../support/golden_fonts.dart';

final class _FakeOnboardingRepository implements CustomerOnboardingRepository {
  @override
  Future<Result<OnboardingState>> state() async => const Ok(
    OnboardingState(
      email: 'owner@example.com',
      emailVerified: true,
      phone: '+15551234567',
      phoneVerification: 'not_configured',
      source: 'support_invite',
      inviteReference: 'inv-1',
      currentStep: 'needs',
      goals: ['More bookings'],
      needs: ['website', 'crm'],
      timeframe: '30_days',
      claim: BusinessClaim(
        id: 'claim-1',
        status: 'pending',
        leadId: 'lead-1',
        businessId: 'biz-1',
        matchMethod: 'phone',
      ),
      fastTrack: true,
      engine: OnboardingEngine(
        status: 'awaiting_ownership_verification',
        progressPercent: 80,
        steps: [
          EngineStep(key: 'email_verified', done: true),
          EngineStep(key: 'phone_added', done: true),
          EngineStep(key: 'business_claimed', done: true),
          EngineStep(key: 'needs_captured', done: true),
          EngineStep(key: 'ownership_verified', done: false),
        ],
        nextActions: ['ownership_verified'],
        topNeeds: ['website', 'crm'],
        offers: [
          OnboardingOffer(
            need: 'website',
            serviceSlug: 'business-website-design',
            title: 'Build or upgrade the business website',
            basis: 'selected_need',
            price: 'see_pricing_api',
          ),
          OnboardingOffer(
            need: 'crm',
            serviceSlug: 'crm-system-development',
            title: 'Set up a customer CRM',
            basis: 'selected_need',
            price: 'see_pricing_api',
          ),
        ],
        phoneVerified: false,
        claimStatus: 'pending',
        timeframeEstimate: TimeframeEstimate(
          basis: 'remaining_onboarding_steps',
          estimatedDays: 2,
          label: 'estimate_only',
        ),
      ),
    ),
  );

  @override
  Future<Result<OtpRequestResult>> requestEmailOtp() =>
      throw UnimplementedError();
  @override
  Future<Result<OtpVerifyResult>> verifyEmailOtp(String code) =>
      throw UnimplementedError();
  @override
  Future<Result<PhoneUpdateResult>> setPhone(String phone) =>
      throw UnimplementedError();
  @override
  Future<Result<OtpRequestResult>> requestPhoneOtp() =>
      throw UnimplementedError();
  @override
  Future<Result<OtpVerifyResult>> verifyPhoneOtp(String code) =>
      throw UnimplementedError();
  @override
  Future<Result<BusinessLookupResult>> lookupBusiness(
    BusinessLookupInput input,
  ) => throw UnimplementedError();
  @override
  Future<Result<ClaimResult>> claimBusiness(ClaimBusinessInput input) =>
      throw UnimplementedError();
  @override
  Future<Result<OnboardingState>> saveNeeds(NeedsInput input) =>
      throw UnimplementedError();
}

void main() {
  setUpAll(loadGoldenFonts);

  testWidgets('customer onboarding light mobile', (tester) async {
    tester.view.physicalSize = const Size(430, 1900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final theme = LtTheme.light();
    await tester.pumpWidget(
      ProviderScope(
        retry: noProviderRetry,
        overrides: [
          customerOnboardingRepositoryProvider.overrideWithValue(
            _FakeOnboardingRepository(),
          ),
          capabilitiesProvider.overrideWithValue(
            const Capabilities(
              roleKey: 'customer',
              roleName: 'Test',
              permissions: [
                GrantedPermission(
                  key: Perm.customerOnboardingView,
                  scope: 'all',
                ),
                GrantedPermission(
                  key: Perm.customerOnboardingManage,
                  scope: 'all',
                ),
              ],
            ),
          ),
        ],
        child: MaterialApp(
          theme: theme.copyWith(
            textTheme: theme.textTheme.apply(fontFamily: 'Roboto'),
          ),
          home: const Scaffold(body: CustomerOnboardingPage()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Get set up'), findsOneWidget);
    expect(find.text('80%'), findsOneWidget);
    expect(find.text('Email verified'), findsOneWidget);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/customer-onboarding-mobile-light.png'),
    );
  });
}
