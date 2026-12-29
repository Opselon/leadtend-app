@Tags(['golden'])
library;

// Golden screenshot of the wave 55 mail delivery ledger (light
// mobile) with fixture data (tests only): summary card with the
// honest encryption-not-configured notice, one failed row with
// Retry and one sent row without.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/crm_operations/domain/entities/operations.dart';
import 'package:leadtend_app/features/crm_operations/presentation/pages/mail_admin_tab.dart';
import 'package:material_ui/material_ui.dart' hide Page;

import '../support/fake_operations_repository.dart';
import '../support/golden_fonts.dart';

void main() {
  setUpAll(loadGoldenFonts);

  testWidgets('mail ledger light mobile', (tester) async {
    tester.view.physicalSize = const Size(430, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final fake = FakeOperationsRepository()
      ..mailPage = const MailOutboxPage(
        items: [
          MailOutboxItem({
            'id': 'm-1',
            'kind': 'invoice',
            'recipient_email': 'person@example.com',
            'subject': 'Your invoice is ready',
            'status': 'failed',
            'attempts': 3,
            'max_attempts': 5,
            'last_error': 'smtp_timeout',
            'created_at': '2026-12-29T10:00:00Z',
          }),
          MailOutboxItem({
            'id': 'm-2',
            'kind': 'password_reset',
            'recipient_email': 'other@example.com',
            'subject': 'Reset your password',
            'status': 'sent',
            'attempts': 1,
            'max_attempts': 5,
            'sent_at': '2026-12-29T09:00:00Z',
            'created_at': '2026-12-29T09:00:00Z',
          }),
        ],
        total: 2,
        limit: 30,
        offset: 0,
        summary: MailOutboxSummary({
          'queued': 0,
          'sending': 0,
          'sent': 1,
          'failed': 1,
          'not_configured': 0,
          'dead': 0,
          'smtp_configured': true,
          'encryption_configured': false,
        }),
      );
    final theme = LtTheme.light();
    await tester.pumpWidget(
      ProviderScope(
        retry: noProviderRetry,
        overrides: [
          operationsRepositoryProvider.overrideWithValue(fake),
          capabilitiesProvider.overrideWithValue(
            const Capabilities(
              roleKey: 'staff',
              roleName: 'Test',
              permissions: [
                GrantedPermission(key: Perm.mailView, scope: 'all'),
                GrantedPermission(key: Perm.mailManage, scope: 'all'),
              ],
            ),
          ),
        ],
        child: MaterialApp(
          theme: theme.copyWith(
            textTheme: theme.textTheme.apply(fontFamily: 'Roboto'),
          ),
          home: const Scaffold(body: MailAdminTab()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Your invoice is ready'), findsOneWidget);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/mail-ledger-mobile-light.png'),
    );
  });
}
