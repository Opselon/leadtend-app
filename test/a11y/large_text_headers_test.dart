// Large-text header layout: title-plus-actions headers (PageHeader,
// SectionCard, SectionHeader) and DetailRows must stack instead of
// overflowing on a narrow phone at accessibility text sizes.
//
// Found by rendering the team administration surface at 360dp:
// the members header overflowed 18px at 1.3x text and 94px at 2.0x
// because its two action buttons keep their natural width beside
// the title. Fixture rows are test-only (example.com people, the
// same seeded fake the team goldens use); no real workspace data.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:leadtend_app/features/crm_operations/domain/entities/operations.dart';
import 'package:leadtend_app/features/crm_operations/presentation/pages/team_admin_tab.dart';
import 'package:material_ui/material_ui.dart' hide Page;

import '../support/fake_operations_repository.dart';
import '../support/golden_fonts.dart';

FakeOperationsRepository _seededTeam() {
  final repo = FakeOperationsRepository();
  repo.teamMembers = [
    const JsonRecord({
      'user_id': 'user-1',
      'display_name': 'Ada Admin',
      'email': 'ada@example.com',
      'role': 'admin',
      'role_id': 'role-admin',
      'role_key': 'admin',
      'role_name': 'Admin',
      'created_at': '2026-12-01T00:00:00Z',
    }),
  ];
  repo.invitationItems = [
    const TeamInvitation(
      JsonRecord({
        'id': 'inv-1',
        'email': 'pending@example.com',
        'role_id': 'role-sales',
        'role_key': 'sales',
        'role_name': 'Sales',
        'status': 'pending',
        'expires_at': '2027-01-15T00:00:00Z',
        'created_at': '2026-12-27T00:00:00Z',
      }),
    ),
  ];
  repo.roleItems = [
    const WorkspaceRole(
      JsonRecord({
        'id': 'role-support',
        'role_key': 'support',
        'display_name': 'Support',
        'description': 'Helps customers',
        'is_system': false,
        'member_count': 0,
        'permissions': [
          {'key': 'tasks.view', 'scope': 'all'},
        ],
      }),
    ),
  ];
  return repo;
}

Widget _teamApp({required bool light, required double scale}) {
  return ProviderScope(
    retry: noProviderRetry,
    overrides: [
      operationsRepositoryProvider.overrideWithValue(_seededTeam()),
      sessionProvider.overrideWithValue(null),
      capabilitiesProvider.overrideWithValue(
        const Capabilities(
          roleKey: 'admin',
          roleName: 'Admin',
          permissions: [
            GrantedPermission(key: 'team.view', scope: 'all'),
            GrantedPermission(key: 'team.manage', scope: 'all'),
            GrantedPermission(key: 'roles.view', scope: 'all'),
            GrantedPermission(key: 'roles.manage', scope: 'all'),
          ],
        ),
      ),
    ],
    child: MaterialApp(
      theme: withGoldenFont(light ? LtTheme.light() : LtTheme.dark()),
      home: const Scaffold(body: TeamAdminTab()),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(scale)),
        child: child!,
      ),
    ),
  );
}

Widget _headersApp({required bool light, required double scale}) {
  return MaterialApp(
    theme: withGoldenFont(light ? LtTheme.light() : LtTheme.dark()),
    home: Scaffold(
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          PageHeader(
            title: 'Workspace administration',
            subtitle: 'Members, invitations and roles',
            actions: [
              OutlinedButton.icon(
                onPressed: () {},
                icon: const Icon(Icons.person_add_alt_outlined),
                label: const Text('Add member'),
              ),
              FilledButton.icon(
                onPressed: () {},
                icon: const Icon(Icons.person_add_outlined),
                label: const Text('Invite'),
              ),
            ],
          ),
          SectionHeader(
            title: 'Team members',
            subtitle: 'Invite people and assign workspace roles',
            trailing: FilledButton.icon(
              onPressed: () {},
              icon: const Icon(Icons.add),
              label: const Text('New role'),
            ),
          ),
          const SizedBox(height: 16),
          const SectionCard(
            title: 'Roles',
            subtitle: 'System roles are fixed; custom roles are yours',
            trailing: StatusChip(status: 'custom'),
            child: DetailRows(
              rows: [
                ('Workspace', 'Example workspace'),
                ('Billing email', 'billing@example.com'),
              ],
            ),
          ),
        ],
      ),
    ),
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context)
          .copyWith(textScaler: TextScaler.linear(scale)),
      child: child!,
    ),
  );
}

Future<void> _pump(
  WidgetTester tester,
  Widget app, {
  Size size = const Size(360, 800),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(app);
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 300)),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(loadGoldenFonts);

  group('team administration at large text (360dp phone)', () {
    for (final scale in [1.3, 2.0]) {
      for (final light in [true, false]) {
        testWidgets('no overflow at ${scale}x ${light ? 'light' : 'dark'}', (
          tester,
        ) async {
          await _pump(tester, _teamApp(light: light, scale: scale));
          expect(
            tester.takeException(),
            isNull,
            reason: 'team header overflow at ${scale}x',
          );
          expect(find.text('Team members'), findsOneWidget);
          expect(find.text('Add member'), findsOneWidget);
          expect(find.text('Invite'), findsOneWidget);
        });
      }
    }

    testWidgets('actions stack below the title at 2.0x', (tester) async {
      await _pump(tester, _teamApp(light: false, scale: 2));
      final title = tester.getTopLeft(find.text('Team members'));
      final addMember = tester.getTopLeft(find.text('Add member'));
      expect(addMember.dy, greaterThan(title.dy));
    });

    testWidgets('meets tap-target and label guidelines', (tester) async {
      final handle = tester.ensureSemantics();
      await _pump(tester, _teamApp(light: false, scale: 1));
      expect(tester.takeException(), isNull);
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      handle.dispose();
    });
  });

  group('design-system headers at large text', () {
    for (final scale in [1.3, 2.0]) {
      for (final light in [true, false]) {
        testWidgets('headers + detail rows fit 360dp at ${scale}x '
            '${light ? 'light' : 'dark'}', (tester) async {
          await _pump(tester, _headersApp(light: light, scale: scale));
          expect(
            tester.takeException(),
            isNull,
            reason: 'header overflow at ${scale}x',
          );
        });
      }
    }

    testWidgets('desktop keeps actions beside the title at 2.0x', (
      tester,
    ) async {
      await _pump(
        tester,
        _headersApp(light: false, scale: 2),
        size: const Size(1280, 820),
      );
      expect(tester.takeException(), isNull);
      final title = tester.getTopLeft(find.text('Workspace administration'));
      final addMember = tester.getTopLeft(find.text('Add member'));
      // Same header band: the action sits beside, not below, the title.
      expect((addMember.dy - title.dy).abs(), lessThan(80));
      expect(addMember.dx, greaterThan(title.dx));
    });
  });
}
