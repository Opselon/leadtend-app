// Large-text layout on the customer profile and identity-proof
// dialogs — API keys, webhooks, two-factor authentication, data
// rights, linked sign-in methods and legal consent, including
// the one-time secret dialogs and the step-up proof prompts:
// each is opened through its real production button and must
// render without overflow at accessibility text sizes on a
// narrow phone and on desktop, in both themes, and pass the
// tap-target and labeled-target guidelines. Long key, webhook
// and account names prove text wraps in full, never clamped.
//
// Fixture rows are test-only (example.com people and endpoints,
// labelled fixture secrets that authenticate nothing); no real
// customer data and no network. Dependencies: the profile
// sections under test plus their providers/repository,
// overridden here; permission keys mirror the backend
// (developer.view/manage, data.export, legal.consent.*).
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:leadtend_app/features/profile/domain/entities/account_security.dart';
import 'package:leadtend_app/features/profile/domain/entities/api_keys.dart';
import 'package:leadtend_app/features/profile/domain/entities/data_rights.dart';
import 'package:leadtend_app/features/profile/domain/entities/mfa.dart';
import 'package:leadtend_app/features/profile/domain/entities/webhooks.dart';
import 'package:leadtend_app/features/profile/domain/repositories/profile_repository.dart';
import 'package:leadtend_app/features/profile/presentation/controllers/profile_controller.dart';
import 'package:leadtend_app/features/profile/presentation/widgets/account_privacy_section.dart';
import 'package:leadtend_app/features/profile/presentation/widgets/api_keys_section.dart';
import 'package:leadtend_app/features/profile/presentation/widgets/data_rights_section.dart';
import 'package:leadtend_app/features/profile/presentation/widgets/mfa_section.dart';
import 'package:leadtend_app/features/profile/presentation/widgets/webhooks_section.dart';
import 'package:material_ui/material_ui.dart' hide Page;

import '../support/golden_fonts.dart';

const _keyName =
    'Production website lead form integration for the Berlin '
    'marketing site and partner landing pages';
const _webhookName =
    'Customer relationship management synchronisation endpoint '
    'for new and updated workspace leads';

ApiKeyInfo _key() => const ApiKeyInfo(
  id: 'key-1',
  name: _keyName,
  keyPrefix: 'lt_live_fixtureprefix',
  scopes: ['leads:read', 'leads:write', 'accounts:read', 'contacts:read'],
  rateLimitPerMinute: 600,
  status: 'active',
);

WebhookEndpoint _endpoint() => const WebhookEndpoint(
  id: 'hook-1',
  name: _webhookName,
  url: 'https://hooks.example.com/leadtend/events/inbound',
  eventTypes: ['lead.created', 'lead.updated', 'lead.status_changed'],
  enabled: true,
  secretVersion: 3,
  consecutiveFailures: 0,
);

DataRightsStatus _dataRights({required bool pending}) => DataRightsStatus(
  canOwn: true,
  canWorkspace: true,
  formats: const ['json', 'csv'],
  canRequestAccount: true,
  canRequestWorkspace: true,
  accountBlockedOwnsSharedWorkspace: false,
  accountLegalHold: const LegalHoldCounts(invoicesPreserved: 2),
  workspaceLegalHold: const LegalHoldCounts(),
  workspaceSlug: 'example-international-business-services',
  coolingOffDays: 14,
  pendingRequest: pending
      ? ErasureRequest(
          id: 'erasure-1',
          kind: 'account',
          status: 'pending',
          reason: 'Closing the example workspace after migration',
          coolingOffUntil: DateTime.utc(2026, 12),
        )
      : null,
);

/// Which fixture state the section under test renders.
enum _Fixture {
  standard,
  mfaEnabled,
  erasurePending,
  stepUpOnApiKeyCreate,
  stepUpOnExport,
  stepUpOnMfaEnroll,
}

Widget _app(
  Widget section, {
  required bool light,
  required double scale,
  _Fixture fixture = _Fixture.standard,
}) {
  return ProviderScope(
    retry: noProviderRetry,
    overrides: [
      capabilitiesProvider.overrideWithValue(
        const Capabilities(
          roleKey: 'customer',
          roleName: 'Customer',
          permissions: [
            GrantedPermission(key: 'developer.view', scope: 'own'),
            GrantedPermission(key: 'developer.manage', scope: 'own'),
            GrantedPermission(key: 'data.export', scope: 'own'),
            GrantedPermission(key: 'legal.consent.view', scope: 'own'),
            GrantedPermission(key: 'legal.consent.record', scope: 'own'),
          ],
        ),
      ),
      profileRepositoryProvider.overrideWithValue(
        _FixtureProfileRepository(fixture),
      ),
      identitiesProvider.overrideWith(
        (ref) async => const IdentityList(
          identities: [
            LinkedIdentity(
              id: 'identity-1',
              provider: 'google',
              issuer: 'https://accounts.google.com',
              email: 'customer.with.a.long.address@example.com',
              displayName: 'Example Customer With A Long Display Name',
            ),
          ],
          hasPassword: true,
        ),
      ),
      consentProvider.overrideWith(
        (ref) async => const ConsentStatus(
          currentVersion: '2026-12',
          mandatoryDocuments: ['terms_of_service', 'privacy_policy'],
          missing: ['privacy_policy'],
          consentCurrent: false,
          acceptances: [],
          marketingGranted: false,
        ),
      ),
      apiKeysProvider.overrideWith(
        (ref) async => ApiKeyList(items: [_key()], total: 1),
      ),
      webhookEndpointsProvider.overrideWith(
        (ref) async => WebhookEndpointList(items: [_endpoint()], total: 1),
      ),
      mfaStatusProvider.overrideWith(
        (ref) async => MfaStatus(
          configured: true,
          enabled: fixture == _Fixture.mfaEnabled,
          pending: false,
          recoveryCodesRemaining: 8,
          enabledAt: DateTime.utc(2026, 12),
        ),
      ),
      dataRightsStatusProvider.overrideWith(
        (ref) async => _dataRights(pending: fixture == _Fixture.erasurePending),
      ),
    ],
    child: MaterialApp(
      theme: withGoldenFont(light ? LtTheme.light() : LtTheme.dark()),
      home: Scaffold(
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: section,
        ),
      ),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
    ),
  );
}

final class _FixtureProfileRepository extends Fake
    implements ProfileRepository {
  _FixtureProfileRepository(this.fixture);

  final _Fixture fixture;

  static const _stepUp = ForbiddenFailure(
    'Confirm it is you to continue.',
    code: 'step_up_required',
  );

  @override
  Future<Result<ApiKeySecret>> createApiKey(CreateApiKeyInput input) async =>
      fixture == _Fixture.stepUpOnApiKeyCreate
      ? const Err(_stepUp)
      : Ok(
          ApiKeySecret(
            key: _key(),
            secret: 'lt_live_fixture_secret_shown_once_in_tests_only',
          ),
        );

  @override
  Future<Result<ApiKeySecret>> rotateApiKey(String id, int grace) async => Ok(
    ApiKeySecret(
      key: _key(),
      secret: 'lt_live_fixture_secret_shown_once_in_tests_only',
    ),
  );

  @override
  Future<Result<WebhookEndpointSecret>> rotateWebhookSecret(
    String id,
    int grace,
  ) async => Ok(
    WebhookEndpointSecret(
      endpoint: _endpoint(),
      signingSecret: 'whsec_fixture_secret_shown_once_in_tests_only',
    ),
  );

  @override
  Future<Result<MfaEnrollment>> mfaEnroll() async =>
      fixture == _Fixture.stepUpOnMfaEnroll
      ? const Err(_stepUp)
      : Ok(
          MfaEnrollment(
            secret: 'FIXTUREBASE32SECRET',
            otpauthUri:
                'otpauth://totp/LeadTend:customer@example.com'
                '?secret=FIXTUREBASE32SECRET&issuer=LeadTend',
            expiresAt: DateTime.utc(2027, 1, 2),
          ),
        );

  @override
  Future<Result<List<String>>> mfaRegenerateRecoveryCodes({
    String? password,
    String? code,
  }) async => const Ok(['FIXTU-REONE', 'FIXTU-RETWO', 'FIXTU-RETHR']);

  @override
  Future<Result<List<int>>> exportData(String scope, String format) async =>
      fixture == _Fixture.stepUpOnExport
      ? const Err(_stepUp)
      : const Ok([123, 125]);
}

/// One dialog probe: the section it opens from, the real opener
/// label, any in-dialog steps needed to reach it, and a content
/// marker proving the target dialog itself rendered.
typedef _DialogProbe = ({
  String name,
  Widget Function() section,
  _Fixture fixture,
  String opener,
  List<Future<void> Function(WidgetTester)> steps,
  String marker,
});

Future<void> _tapText(WidgetTester tester, String label) async {
  final finder = find.text(label).last;
  await tester.ensureVisible(finder);
  await tester.pump(const Duration(milliseconds: 300));
  await tester.tap(finder);
  await tester.pump(const Duration(milliseconds: 600));
  await tester.pump(const Duration(milliseconds: 600));
}

Future<void> _fillApiKeyForm(WidgetTester tester) async {
  await tester.enterText(find.byKey(const Key('api-key-name')), _keyName);
  await tester.pump(const Duration(milliseconds: 300));
  final scope = find.byKey(const Key('api-key-scope-leads:read'));
  await tester.ensureVisible(scope);
  await tester.pump(const Duration(milliseconds: 300));
  await tester.tap(scope);
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  setUpAll(loadGoldenFonts);

  final probes = <_DialogProbe>[
    (
      name: 'create API key',
      section: ApiKeysSection.new,
      fixture: _Fixture.standard,
      opener: 'Create API key',
      steps: const [],
      marker: 'The key can only do what its scopes allow.',
    ),
    (
      name: 'API key secret shown once',
      section: ApiKeysSection.new,
      fixture: _Fixture.standard,
      opener: 'Create API key',
      steps: [_fillApiKeyForm, (tester) => _tapText(tester, 'Create key')],
      marker: 'Copy your API key now',
    ),
    (
      name: 'API key step-up proof',
      section: ApiKeysSection.new,
      fixture: _Fixture.stepUpOnApiKeyCreate,
      opener: 'Create API key',
      steps: [_fillApiKeyForm, (tester) => _tapText(tester, 'Create key')],
      marker: 'Confirm it is you',
    ),
    (
      name: 'rotate API key',
      section: ApiKeysSection.new,
      fixture: _Fixture.standard,
      opener: 'Rotate',
      steps: const [],
      marker: 'Rotate “$_keyName”?',
    ),
    (
      name: 'revoke API key confirm',
      section: ApiKeysSection.new,
      fixture: _Fixture.standard,
      opener: 'Revoke',
      steps: const [],
      marker: 'Revoke “$_keyName”?',
    ),
    (
      name: 'delete API key confirm',
      section: ApiKeysSection.new,
      fixture: _Fixture.standard,
      opener: 'Delete',
      steps: const [],
      marker: 'Delete “$_keyName”?',
    ),
    (
      name: 'create webhook',
      section: WebhooksSection.new,
      fixture: _Fixture.standard,
      opener: 'Create webhook',
      steps: const [],
      marker: 'Signed deliveries are sent for these events.',
    ),
    (
      name: 'edit webhook',
      section: WebhooksSection.new,
      fixture: _Fixture.standard,
      opener: 'Edit',
      steps: const [],
      marker: 'Edit webhook',
    ),
    (
      name: 'rotate webhook secret',
      section: WebhooksSection.new,
      fixture: _Fixture.standard,
      opener: 'Rotate secret',
      steps: const [],
      marker: 'Rotate secret for “$_webhookName”?',
    ),
    (
      name: 'webhook secret shown once',
      section: WebhooksSection.new,
      fixture: _Fixture.standard,
      opener: 'Rotate secret',
      steps: [(tester) => _tapText(tester, 'Rotate secret')],
      marker: 'signing secret',
    ),
    (
      name: 'delete webhook confirm',
      section: WebhooksSection.new,
      fixture: _Fixture.standard,
      opener: 'Delete',
      steps: const [],
      marker: 'Delete “$_webhookName”?',
    ),
    (
      name: 'two-factor enrollment',
      section: MfaSection.new,
      fixture: _Fixture.standard,
      opener: 'Set up two-factor authentication',
      steps: const [],
      marker: 'Set up your authenticator',
    ),
    (
      name: 'two-factor step-up proof',
      section: MfaSection.new,
      fixture: _Fixture.stepUpOnMfaEnroll,
      opener: 'Set up two-factor authentication',
      steps: const [],
      marker: 'Confirm it is you',
    ),
    (
      name: 'new recovery codes proof',
      section: MfaSection.new,
      fixture: _Fixture.mfaEnabled,
      opener: 'New recovery codes',
      steps: const [],
      marker: 'New recovery codes?',
    ),
    (
      name: 'recovery codes shown once',
      section: MfaSection.new,
      fixture: _Fixture.mfaEnabled,
      opener: 'New recovery codes',
      steps: [
        (tester) async {
          await tester.enterText(
            find.byKey(const Key('mfa-proof-password')),
            'fixture-password',
          );
          await tester.pump(const Duration(milliseconds: 300));
        },
        (tester) => _tapText(tester, 'Issue new codes'),
      ],
      marker: 'Save your recovery codes',
    ),
    (
      name: 'turn off two-factor proof',
      section: MfaSection.new,
      fixture: _Fixture.mfaEnabled,
      opener: 'Turn off',
      steps: const [],
      marker: 'Turn off two-factor authentication?',
    ),
    (
      name: 'delete my account erasure',
      section: DataRightsSection.new,
      fixture: _Fixture.standard,
      opener: 'Delete my account',
      steps: const [],
      marker: 'Delete account?',
    ),
    (
      name: 'delete workspace erasure',
      section: DataRightsSection.new,
      fixture: _Fixture.standard,
      opener: 'Delete workspace',
      steps: const [],
      marker: 'Delete workspace?',
    ),
    (
      name: 'cancel erasure confirm',
      section: DataRightsSection.new,
      fixture: _Fixture.erasurePending,
      opener: 'Cancel request',
      steps: const [],
      marker: 'Cancel erasure request?',
    ),
    (
      name: 'erase now confirm',
      section: DataRightsSection.new,
      fixture: _Fixture.erasurePending,
      opener: 'Erase now',
      steps: const [],
      marker: 'Erase account now?',
    ),
    (
      name: 'data export step-up proof',
      section: DataRightsSection.new,
      fixture: _Fixture.stepUpOnExport,
      opener: 'Export data',
      steps: const [],
      marker: 'Confirm it is you',
    ),
    (
      name: 'unlink sign-in method confirm',
      section: AccountPrivacySection.new,
      fixture: _Fixture.standard,
      opener: 'Unlink',
      steps: const [],
      marker: 'Unlink Google?',
    ),
    (
      name: 'accept current documents confirm',
      section: AccountPrivacySection.new,
      fixture: _Fixture.standard,
      opener: 'Accept current documents',
      steps: const [],
      marker: 'Accept current documents?',
    ),
  ];

  for (final probe in probes) {
    group('${probe.name} dialog at large text', () {
      Future<void> pumpDialog(
        WidgetTester tester, {
        required bool light,
        required double scale,
        Size size = const Size(360, 4000),
      }) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          _app(
            probe.section(),
            light: light,
            scale: scale,
            fixture: probe.fixture,
          ),
        );
        await tester.pump(const Duration(milliseconds: 600));
        await tester.pump(const Duration(milliseconds: 600));
        await _tapText(tester, probe.opener);
        for (final step in probe.steps) {
          await step(tester);
        }
        expect(
          find.byWidgetPredicate(
            (widget) => widget is AlertDialog || widget is SimpleDialog,
          ),
          findsOneWidget,
          reason: '${probe.name} dialog did not open',
        );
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
              await pumpDialog(tester, light: light, scale: scale);
              expect(
                tester.takeException(),
                isNull,
                reason: '${probe.name} dialog overflow at ${scale}x',
              );
            },
          );
        }
      }
      testWidgets('1280dp no overflow at 2.0x dark', (tester) async {
        await pumpDialog(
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
        await pumpDialog(tester, light: true, scale: 1.3);
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        handle.dispose();
      });
    });
  }
}
