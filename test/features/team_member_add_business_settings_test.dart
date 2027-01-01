// Direct team-member add (POST /api/v1/team, team.manage +
// fresh step-up) and business settings
// (PUT /api/v1/customer/businesses/{id}/settings,
// customer.businesses.manage + owner/admin membership).
// Payload-contract tests capture the exact method/path/body
// the real repositories emit; widget tests prove the add
// dialog (validation, step-up prompt + one retry, verbatim
// refusal), view-only sessions get no add affordance, the
// settings dialog sends only allowlisted keys, and a plain
// member role gets no settings affordance. Fixtures are
// labelled test data only.
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/network/api_client.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/storage/secure_cookie_store.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/content_business/data/content_business_datasource.dart';
import 'package:leadtend_app/features/content_business/domain/content_business_repository.dart';
import 'package:leadtend_app/features/content_business/presentation/pages/businesses_page.dart';
import 'package:leadtend_app/features/crm_operations/data/datasources/operations_remote_datasource.dart';
import 'package:leadtend_app/features/crm_operations/data/repositories/operations_repository_impl.dart';
import 'package:leadtend_app/features/crm_operations/presentation/pages/team_admin_tab.dart';
import 'package:material_ui/material_ui.dart' hide Page;

import '../support/fake_operations_repository.dart';

final class _CaptureAdapter implements HttpClientAdapter {
  final List<(String, String, Object?)> calls = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    calls.add((options.method, options.uri.path, options.data));
    return ResponseBody.fromString(
      jsonEncode(const <String, Object?>{}),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

ApiClient _api(_CaptureAdapter adapter) {
  final dio = Dio(
    BaseOptions(
      baseUrl: 'https://api.example.test',
      validateStatus: (_) => true,
    ),
  )..httpClientAdapter = adapter;
  return ApiClient(cookieStore: SecureCookieStore(), dio: dio);
}

Capabilities _caps(List<String> permissions) => Capabilities(
  roleKey: 'admin',
  roleName: 'Admin',
  permissions: [
    for (final key in permissions) GrantedPermission(key: key, scope: 'all'),
  ],
);

final class _BusinessRepo extends Fake implements ContentBusinessRepository {
  _BusinessRepo(this.myRole);
  final String myRole;
  final List<(String, JsonMap)> settingsCalls = [];

  @override
  Future<Result<JsonMap>> businesses({String? q, String? status}) async => Ok({
    'items': [
      {
        'id': 'biz-1',
        'name': 'Fixture Trading',
        'status': 'verified',
        'onboarding_percent': 100,
        'member_count': 2,
        'document_count': 1,
        'my_role': myRole,
        'settings': {'timezone': 'Europe/Berlin', 'currency': 'EUR'},
      },
    ],
    'total': 1,
  });

  @override
  Future<Result<JsonMap>> myInvitations() async =>
      const Ok({'items': <Object?>[], 'total': 0});

  @override
  Future<Result<JsonMap>> businessStats() async => const Ok({
    'businesses_total': 1,
    'businesses_verified': 1,
    'businesses_pending_verification': 0,
    'businesses_draft': 0,
    'businesses_rejected': 0,
    'businesses_suspended': 0,
    'documents_pending': 0,
    'invitations_pending': 0,
    'onboarding_complete': 1,
  });

  @override
  Future<Result<JsonMap>> updateBusinessSettings(
    String id,
    JsonMap body,
  ) async {
    settingsCalls.add((id, body));
    return const Ok({});
  }
}

Widget _teamApp(FakeOperationsRepository fake, List<String> grants) {
  return ProviderScope(
    overrides: [
      operationsRepositoryProvider.overrideWithValue(fake),
      capabilitiesProvider.overrideWithValue(_caps(grants)),
    ],
    child: MaterialApp(
      theme: LtTheme.light(),
      home: const Scaffold(body: TeamAdminTab()),
    ),
  );
}

Widget _businessApp(_BusinessRepo repo) {
  return ProviderScope(
    overrides: [
      contentBusinessRepositoryProvider.overrideWithValue(repo),
      capabilitiesProvider.overrideWithValue(
        _caps(['customer.businesses.view', 'customer.businesses.manage']),
      ),
    ],
    child: MaterialApp(
      theme: LtTheme.light(),
      home: const Scaffold(body: BusinessesPage()),
    ),
  );
}

void main() {
  group('payload contracts', () {
    test('addTeamMember posts exact body, password only when set', () async {
      final adapter = _CaptureAdapter();
      final repo = OperationsRepositoryImpl(
        OperationsRemoteDataSource(_api(adapter)),
      );
      await repo.addTeamMember(
        email: ' new@example.test ',
        displayName: ' New Person ',
        temporaryPassword: 'fixture-password-1',
        roleId: 'role-1',
      );
      await repo.addTeamMember(
        email: 'existing@example.test',
        displayName: 'Existing Person',
      );
      expect(
        jsonEncode(adapter.calls.map((c) => [c.$1, c.$2, c.$3]).toList()),
        jsonEncode([
          [
            'POST',
            '/api/v1/team',
            <String, Object?>{
              'email': 'new@example.test',
              'display_name': 'New Person',
              'password': 'fixture-password-1',
              'role_id': 'role-1',
            },
          ],
          [
            'POST',
            '/api/v1/team',
            {
              'email': 'existing@example.test',
              'display_name': 'Existing Person',
            },
          ],
        ]),
      );
    });

    test('updateBusinessSettings puts settings envelope', () async {
      final adapter = _CaptureAdapter();
      final ds = ContentBusinessDataSource(_api(adapter));
      await ds.updateBusinessSettings('biz-1', {
        'settings': {'timezone': 'Asia/Tehran', 'currency': 'EUR'},
      });
      expect(
        jsonEncode(adapter.calls.map((c) => [c.$1, c.$2, c.$3]).toList()),
        jsonEncode([
          [
            'PUT',
            '/api/v1/customer/businesses/biz-1/settings',
            <String, Object?>{
              'settings': {'timezone': 'Asia/Tehran', 'currency': 'EUR'},
            },
          ],
        ]),
      );
    });
  });

  group('team add dialog', () {
    testWidgets('adds member after step-up prompt and one retry', (
      tester,
    ) async {
      final fake = FakeOperationsRepository()..addMemberStepUpOnce = true;
      await tester.pumpWidget(
        _teamApp(fake, ['team.view', 'team.manage', 'roles.view']),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('team-add-member')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('team-add-email')),
        'new@example.test',
      );
      await tester.enterText(
        find.byKey(const Key('team-add-name')),
        'New Person',
      );
      await tester.enterText(
        find.byKey(const Key('team-add-password')),
        'fixture-password-1',
      );
      await tester.tap(find.text('Add member').last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      // Step-up prompt appears; proof retries exactly once.
      expect(find.byKey(const Key('stepup-password')), findsOneWidget);
      await tester.enterText(
        find.byKey(const Key('stepup-password')),
        'fixture-proof',
      );
      await tester.tap(find.byKey(const Key('stepup-confirm')));
      await tester.pumpAndSettle();
      expect(fake.stepUpCalls, 1);
      expect(fake.addedMembers.length, 2);
      expect(fake.addedMembers.last, (
        'new@example.test',
        'New Person',
        true,
        null,
      ));
      expect(find.text('Team member added.'), findsOneWidget);
    });

    testWidgets('view-only session sees no add affordance', (tester) async {
      final fake = FakeOperationsRepository();
      await tester.pumpWidget(_teamApp(fake, ['team.view']));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('team-add-member')), findsNothing);
      expect(fake.addedMembers, isEmpty);
    });

    testWidgets('team.manage without team.view can still add', (tester) async {
      final fake = FakeOperationsRepository();
      await tester.pumpWidget(_teamApp(fake, ['team.manage']));
      await tester.pumpAndSettle();
      // Members list is not fetched without team.view, but the
      // add action (team.manage only server-side) is reachable.
      expect(fake.teamCalls, 0);
      expect(find.byKey(const Key('team-add-member')), findsOneWidget);
      await tester.tap(find.byKey(const Key('team-add-member')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('team-add-email')),
        'direct@example.test',
      );
      await tester.enterText(
        find.byKey(const Key('team-add-name')),
        'Direct Person',
      );
      await tester.tap(find.text('Add member').last);
      await tester.pumpAndSettle();
      expect(fake.addedMembers, [
        ('direct@example.test', 'Direct Person', false, null),
      ]);
    });

    testWidgets('server refusal shows verbatim and dialog stays', (
      tester,
    ) async {
      final fake = FakeOperationsRepository()
        ..writeFailure = const ForbiddenFailure(
          'Adding an existing account directly requires a workspace '
          'owner or admin; send an invitation instead',
        );
      await tester.pumpWidget(_teamApp(fake, ['team.view', 'team.manage']));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('team-add-member')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('team-add-email')),
        'existing@example.test',
      );
      await tester.enterText(
        find.byKey(const Key('team-add-name')),
        'Existing Person',
      );
      await tester.tap(find.text('Add member').last);
      await tester.pumpAndSettle();
      expect(
        find.textContaining('requires a workspace owner or admin'),
        findsOneWidget,
      );
    });
  });

  group('business settings dialog', () {
    testWidgets('owner saves allowlisted settings only', (tester) async {
      final repo = _BusinessRepo('owner');
      await tester.pumpWidget(_businessApp(repo));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('business-settings')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('business-settings')));
      await tester.pumpAndSettle();
      // Prefilled from the record's settings object.
      expect(find.text('Europe/Berlin'), findsOneWidget);
      await tester.enterText(
        find.byKey(const Key('business-settings-timezone')),
        'Asia/Tehran',
      );
      await tester.tap(
        find.byKey(const Key('business-settings-email-notifications')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('business-settings-save')));
      await tester.pumpAndSettle();
      expect(
        jsonEncode(repo.settingsCalls.map((c) => [c.$1, c.$2]).toList()),
        jsonEncode([
          [
            'biz-1',
            <String, Object?>{
              'settings': {
                'timezone': 'Asia/Tehran',
                'currency': 'EUR',
                'email_notifications': true,
              },
            },
          ],
        ]),
      );
      expect(find.text('Business settings updated.'), findsOneWidget);
    });

    testWidgets('plain member role sees no settings affordance', (
      tester,
    ) async {
      final repo = _BusinessRepo('member');
      await tester.pumpWidget(_businessApp(repo));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('business-settings')), findsNothing);
      expect(repo.settingsCalls, isEmpty);
    });

    testWidgets('invalid currency blocks save with guidance', (tester) async {
      final repo = _BusinessRepo('admin');
      await tester.pumpWidget(_businessApp(repo));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('business-settings')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('business-settings')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('business-settings-currency')),
        'EURO',
      );
      await tester.tap(find.byKey(const Key('business-settings-save')));
      await tester.pumpAndSettle();
      expect(
        find.text('Currency must be a 3-letter ISO code.'),
        findsOneWidget,
      );
      expect(repo.settingsCalls, isEmpty);
    });
  });
}
