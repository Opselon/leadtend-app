import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/customer_workspace/data/migration_repository.dart';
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

  testWidgets('migration wizard loads server entities and history', (
    tester,
  ) async {
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => const Scaffold(body: MigrationPage()),
        ),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          migrationRepositoryProvider.overrideWithValue(_FakeMigration()),
        ],
        child: MaterialApp.router(theme: LtTheme.dark(), routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Bring your business over'), findsOneWidget);
    expect(find.text('Contacts (2)'), findsOneWidget);
    expect(find.textContaining('Columns: name, email'), findsOneWidget);
  });
}

final class _FakeMigration implements MigrationRepository {
  @override
  Future<Result<JsonMap>> entities() async => const Ok({
    'entities': [
      {
        'entity': 'contacts',
        'label': 'Contacts',
        'columns': ['name', 'email'],
        'required_columns': ['name'],
        'dedup': 'external_ref, else email',
        'current_rows': 2,
      },
    ],
    'max_file_bytes': 5242880,
    'max_rows': 10000,
  });

  @override
  Future<Result<Object?>> jobs({String? entity, int limit = 20}) async =>
      const Ok({'items': <Object?>[], 'total': 0, 'limit': 20, 'offset': 0});

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError(invocation.memberName.toString());
}
