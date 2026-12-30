@Tags(['golden'])
library;

// Golden screenshot of the CRM records hub in the honest
// empty state: no custom-field definitions, no saved views
// and no exports, exactly like a workspace that has recorded
// nothing yet. No fixture rows are invented for goldens.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:leadtend_app/features/crm_completeness/domain/entities/crm_completeness.dart';
import 'package:leadtend_app/features/crm_completeness/domain/repositories/crm_completeness_repository.dart';
import 'package:leadtend_app/features/crm_completeness/presentation/pages/crm_completeness_page.dart';
import 'package:material_ui/material_ui.dart' hide Page;

import '../support/golden_fonts.dart';

final class _EmptyRepository implements CrmCompletenessRepository {
  @override
  Future<Result<List<CustomFieldDefinition>>> listDefinitions({
    String? entityType,
    bool includeArchived = false,
  }) async => const Ok([]);

  @override
  Future<Result<List<SavedView>>> listViews({String? entityType}) async =>
      const Ok([]);

  @override
  Future<Result<Page<CrmExportRecord>>> exports({
    int limit = 50,
    int offset = 0,
  }) async => const Ok(Page(items: [], total: 0, limit: 50, offset: 0));

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

Widget _harness() {
  final theme = LtTheme.light();
  return ProviderScope(
    retry: noProviderRetry,
    overrides: [
      crmCompletenessRepositoryProvider.overrideWithValue(_EmptyRepository()),
      sessionProvider.overrideWithValue(null),
      capabilitiesProvider.overrideWithValue(
        const Capabilities(
          roleKey: 'staff',
          roleName: 'Staff',
          permissions: [
            GrantedPermission(key: Perm.crmCustomFieldsView, scope: 'all'),
            GrantedPermission(key: Perm.crmCustomFieldsManage, scope: 'all'),
            GrantedPermission(key: Perm.crmViewsView, scope: 'all'),
            GrantedPermission(key: Perm.crmViewsManage, scope: 'all'),
            GrantedPermission(key: Perm.crmExport, scope: 'all'),
            GrantedPermission(key: Perm.leadsView, scope: 'all'),
          ],
        ),
      ),
    ],
    child: MaterialApp(
      theme: theme.copyWith(
        textTheme: theme.textTheme.apply(fontFamily: 'Roboto'),
      ),
      home: const Scaffold(body: CrmCompletenessPage()),
    ),
  );
}

void main() {
  setUpAll(loadGoldenFonts);

  testWidgets('crm records hub light mobile', (tester) async {
    tester.view.physicalSize = const Size(430, 932);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(_harness());
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 300)),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull, reason: 'layout exception');
    expect(find.text('CRM records'), findsOneWidget);
    expect(find.textContaining('No custom fields defined yet'), findsOneWidget);
    expect(find.text('Saved views'), findsOneWidget);
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/crm-records-mobile-light.png'),
    );
  });
}
