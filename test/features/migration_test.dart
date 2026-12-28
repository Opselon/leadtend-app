import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/features/customer_workspace/domain/entities/workspace.dart';
import 'package:leadtend_app/features/customer_workspace/domain/migration.dart';
import 'package:leadtend_app/features/customer_workspace/presentation/pages/kpi_section.dart';
import 'package:leadtend_app/features/customer_workspace/presentation/pages/migration_page.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('migration CSV validation', () {
    test('valid parties file parses quoted cells and previews rows', () {
      final preview = validateMigrationCsv(
        migrationTemplates.first,
        'name,type,email,phone,city,country,notes\n'
        '"Acme, Inc",customer,hello@acme.example,+1,City,US,"said ""hi"""\n'
        'Beta LLC,supplier,,,,,\n',
      );
      expect(preview.isValid, isTrue);
      expect(preview.rows, hasLength(2));
      expect(preview.rows.first['name'], 'Acme, Inc');
      expect(preview.rows.first['notes'], 'said "hi"');
    });

    test('missing required column and bad typed values are named', () {
      final accounting = migrationTemplates[2];
      final preview = validateMigrationCsv(
        accounting,
        'date,kind,category\n'
        'not-a-date,sideways,Sales\n',
      );
      expect(preview.isValid, isFalse);
      expect(preview.errors.join(' '), contains('amount'));
    });

    test('row errors carry line numbers; unknown columns warn', () {
      final preview = validateMigrationCsv(
        migrationTemplates[1],
        'name,sku,price,quantity,legacy_id\n'
        ',EX-1,abc,1.5,9\n',
      );
      expect(preview.isValid, isFalse);
      expect(preview.errors.join(' '), contains('Line 2'));
      expect(preview.warnings.join(' '), contains('legacy_id'));
    });

    test('templates contain their required columns', () {
      for (final template in migrationTemplates) {
        for (final required in template.requiredColumns) {
          expect(template.columns, contains(required));
        }
        expect(template.templateCsv, startsWith(template.columns.first));
      }
    });
  });

  test('KPI summary names missing figures, never zeroes them', () {
    final text = kpiSummaryText(
      const CustomerKpis(revenueMinor: 125000, healthScore: 72),
    );
    expect(text, contains('Health score: 72/100'));
    expect(text, contains('Orders: unavailable'));
  });

  testWidgets('migration page validates pasted CSV end-to-end', (tester) async {
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => const Scaffold(body: MigrationPage()),
        ),
      ],
    );
    await tester.pumpWidget(
      MaterialApp.router(theme: LtTheme.dark(), routerConfig: router),
    );
    await tester.pumpAndSettle();
    expect(find.text('Migrate your business'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Validate & preview'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.enterText(
      find.byType(TextField),
      'name,type,email\nAcme,customer,hello@acme.example\n',
    );
    await tester.tap(find.text('Validate & preview'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.textContaining('1 valid'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.textContaining('1 valid'), findsOneWidget);
    expect(find.text('Server import not live yet'), findsOneWidget);
  });
}
