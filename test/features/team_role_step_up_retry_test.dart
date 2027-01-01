// Step-up prompt + one retry for team/role mutations.
//
// Reason: the backend step-up gate covers POST
// /team/invitations, DELETE /team/invitations/{id},
// PATCH/DELETE /team/{user_id} and POST/PATCH/DELETE /roles
// (team.manage / roles.manage + fresh step-up), but only
// direct member add handled the `step_up_required` answer —
// the rest dead-ended. These widget tests prove each
// mutation prompts for proof and retries exactly once, a
// cancelled prompt does not retry, and a non-step-up refusal
// stays verbatim with no prompt. Fixtures are labelled test
// data only.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/crm_operations/domain/entities/operations.dart';
import 'package:leadtend_app/features/crm_operations/presentation/pages/team_admin_tab.dart';
import 'package:material_ui/material_ui.dart' hide Page;

import '../support/fake_operations_repository.dart';

Capabilities _caps() => const Capabilities(
  roleKey: 'admin',
  roleName: 'Admin',
  permissions: [
    GrantedPermission(key: 'team.view', scope: 'all'),
    GrantedPermission(key: 'team.manage', scope: 'all'),
    GrantedPermission(key: 'roles.view', scope: 'all'),
    GrantedPermission(key: 'roles.manage', scope: 'all'),
  ],
);

FakeOperationsRepository _fake() {
  final fake = FakeOperationsRepository()
    ..teamMembers = [
      const JsonRecord({
        'user_id': 'user-1',
        'email': 'member@example.test',
        'display_name': 'Fixture Member',
        'role_id': 'role-sales',
        'role_key': 'sales',
        'role_name': 'Sales',
      }),
    ]
    ..roleItems = [
      const WorkspaceRole(
        JsonRecord({
          'id': 'role-sales',
          'role_key': 'sales',
          'display_name': 'Sales',
          'is_system': true,
          'member_count': 1,
          'permissions': <Object?>[],
        }),
      ),
      const WorkspaceRole(
        JsonRecord({
          'id': 'role-support',
          'role_key': 'support',
          'display_name': 'Support',
          'is_system': false,
          'member_count': 0,
          'permissions': <Object?>[],
        }),
      ),
    ]
    ..invitationItems = [
      const TeamInvitation(
        JsonRecord({
          'id': 'inv-1',
          'email': 'pending@example.test',
          'role_key': 'sales',
          'role_name': 'Sales',
          'status': 'pending',
        }),
      ),
    ];
  return fake;
}

Widget _app(FakeOperationsRepository fake) => ProviderScope(
  overrides: [
    operationsRepositoryProvider.overrideWithValue(fake),
    capabilitiesProvider.overrideWithValue(_caps()),
  ],
  child: MaterialApp(
    theme: LtTheme.light(),
    home: const Scaffold(body: TeamAdminTab()),
  ),
);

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

void main() {
  testWidgets('invite prompts for step-up and retries once', (tester) async {
    final fake = _fake()..teamStepUpOnce = true;
    await tester.pumpWidget(_app(fake));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Invite').first);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Email'),
      'invited@example.test',
    );
    await tester.tap(find.text('Send invitation'));
    await _proveStepUp(tester);
    expect(fake.stepUpCalls, 1);
    expect(fake.invites.length, 2);
    expect(find.text('Invitation created and emailed.'), findsOneWidget);
  });

  testWidgets('change role prompts for step-up and retries once', (
    tester,
  ) async {
    final fake = _fake()..teamStepUpOnce = true;
    await tester.pumpWidget(_app(fake));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Member actions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Change role'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.widgetWithText(DropdownButtonFormField<String>, 'Sales'),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Support').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Change role').last);
    await _proveStepUp(tester);
    expect(fake.stepUpCalls, 1);
    expect(fake.roleChanges, [
      ('user-1', 'role-support'),
      ('user-1', 'role-support'),
    ]);
    expect(find.text('Role updated.'), findsOneWidget);
  });

  testWidgets('remove member prompts for step-up and retries once', (
    tester,
  ) async {
    final fake = _fake()..teamStepUpOnce = true;
    await tester.pumpWidget(_app(fake));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Member actions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove from workspace'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove'));
    await _proveStepUp(tester);
    expect(fake.stepUpCalls, 1);
    expect(fake.removedMembers, ['user-1', 'user-1']);
    expect(find.text('Member removed.'), findsOneWidget);
  });

  testWidgets('revoke invitation prompts for step-up and retries once', (
    tester,
  ) async {
    final fake = _fake()..teamStepUpOnce = true;
    await tester.pumpWidget(_app(fake));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byTooltip('Revoke invitation'));
    await tester.tap(find.byTooltip('Revoke invitation'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Revoke'));
    await _proveStepUp(tester);
    expect(fake.stepUpCalls, 1);
    expect(fake.revokedInvitations, ['inv-1', 'inv-1']);
    expect(find.text('Invitation revoked.'), findsOneWidget);
  });

  testWidgets('create role prompts for step-up and retries once', (
    tester,
  ) async {
    final fake = _fake()..teamStepUpOnce = true;
    await tester.pumpWidget(_app(fake));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('New role'));
    await tester.tap(find.text('New role'));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Role name'),
      'Fixture Role',
    );
    await tester.tap(find.text('Create role'));
    await _proveStepUp(tester);
    expect(fake.stepUpCalls, 1);
    expect(fake.createdRoles.length, 2);
    expect(find.text('Role created.'), findsOneWidget);
  });

  testWidgets('delete role prompts for step-up and retries once', (
    tester,
  ) async {
    final fake = _fake()..teamStepUpOnce = true;
    await tester.pumpWidget(_app(fake));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byTooltip('Role actions'));
    await tester.tap(find.byTooltip('Role actions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete').last);
    await _proveStepUp(tester);
    expect(fake.stepUpCalls, 1);
    expect(fake.deletedRoles, ['role-support', 'role-support']);
    expect(find.text('Role deleted.'), findsOneWidget);
  });

  testWidgets('cancelled step-up prompt does not retry', (tester) async {
    final fake = _fake()..teamStepUpOnce = true;
    await tester.pumpWidget(_app(fake));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Member actions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove from workspace'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byKey(const Key('stepup-password')), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(fake.stepUpCalls, 0);
    expect(fake.removedMembers, ['user-1']);
    expect(find.textContaining('Step up required'), findsOneWidget);
  });

  testWidgets('non-step-up refusal stays verbatim, no prompt', (tester) async {
    final fake = _fake()
      ..writeFailure = const ForbiddenFailure(
        'The last owner cannot be removed',
      );
    await tester.pumpWidget(_app(fake));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Member actions'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove from workspace'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('stepup-password')), findsNothing);
    expect(fake.stepUpCalls, 0);
    expect(fake.removedMembers, ['user-1']);
    expect(find.text('The last owner cannot be removed'), findsOneWidget);
  });
}
