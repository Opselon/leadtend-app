import 'package:flutter_test/flutter_test.dart';
import 'package:leadtend_app/features/customer_workspace/domain/entities/migration_models.dart';

void main() {
  group('MigrationEntity', () {
    test('parses template columns and builds the CSV template', () {
      final entity = MigrationEntity.fromJson({
        'entity': 'contacts',
        'label': 'Contacts',
        'columns': ['external_ref', 'name', 'email'],
        'required_columns': ['name'],
        'dedup': 'external_ref, else email',
        'current_rows': 7,
      });
      expect(entity.label, 'Contacts');
      expect(entity.currentRows, 7);
      expect(entity.templateCsv, 'external_ref,name,email\n');
    });

    test('missing fields stay honest defaults, never invented', () {
      final entity = MigrationEntity.fromJson({'entity': 'invoices'});
      expect(entity.columns, isEmpty);
      expect(entity.currentRows, 0);
      expect(entity.label, 'invoices');
    });
  });

  group('MigrationReport', () {
    test('parses counts, unknown columns and per-row errors', () {
      final report = MigrationReport.fromJson({
        'job_id': null,
        'entity': 'contacts',
        'total_rows': 3,
        'create_rows': 2,
        'update_rows': 0,
        'skip_rows': 0,
        'error_rows': 1,
        'unknown_columns': ['legacy_junk'],
        'rows': [
          {
            'row': 3,
            'action': 'error',
            'matched_by': null,
            'errors': ['name is required'],
          },
          {
            'row': 1,
            'action': 'create',
            'matched_by': null,
            'errors': <String>[],
          },
        ],
        'rows_truncated': false,
      });
      expect(report.jobId, isNull);
      expect(report.hasErrors, isTrue);
      expect(report.applicableRows, 2);
      expect(report.unknownColumns, ['legacy_junk']);
      expect(report.rows.first.errors, ['name is required']);
    });

    test('committed report carries the audit job id', () {
      final report = MigrationReport.fromJson({
        'job_id': 'job-1',
        'entity': 'invoices',
        'total_rows': 2,
        'create_rows': 0,
        'update_rows': 2,
        'skip_rows': 0,
        'error_rows': 0,
        'unknown_columns': <String>[],
        'rows': <Object?>[],
        'rows_truncated': true,
      });
      expect(report.jobId, 'job-1');
      expect(report.applicableRows, 2);
      expect(report.rowsTruncated, isTrue);
    });
  });

  group('itemsOf', () {
    test('unwraps the paginated envelope and tolerates junk', () {
      expect(
        itemsOf({
          'items': [
            {'id': '1'},
            'junk',
          ],
          'total': 1,
        }),
        [
          {'id': '1'},
        ],
      );
      expect(itemsOf(null), isEmpty);
      expect(itemsOf({'items': 'nope'}), isEmpty);
    });
  });
}
