/// Business migration into LeadTend: on-device CSV templates,
/// parsing and validation for the data a business brings from its
/// previous system (parties/contacts, products, accounting entries).
///
/// This is deliberately client-side and honest: the server import
/// endpoint does not exist yet (issue #75), so the app validates and
/// previews the file locally and says so — it never pretends rows
/// were imported. When the backend contract lands, the same parsed
/// rows feed the import job.
library;

/// One importable entity kind with its published CSV template.
final class MigrationTemplate {
  const MigrationTemplate({
    required this.key,
    required this.label,
    required this.description,
    required this.columns,
    required this.requiredColumns,
    required this.exampleRow,
  });

  final String key;
  final String label;
  final String description;
  final List<String> columns;
  final List<String> requiredColumns;

  /// Illustrative example values for the template file only — clearly
  /// labelled as an example in the UI, never treated as real data.
  final List<String> exampleRow;

  String get templateCsv =>
      '${columns.join(',')}\n${exampleRow.map(_csvCell).join(',')}\n';
}

String _csvCell(String value) =>
    value.contains(',') || value.contains('"') || value.contains('\n')
    ? '"${value.replaceAll('"', '""')}"'
    : value;

const migrationTemplates = <MigrationTemplate>[
  MigrationTemplate(
    key: 'parties',
    label: 'Customers & suppliers',
    description: 'CRM parties: customers, suppliers and contacts.',
    columns: ['name', 'type', 'email', 'phone', 'city', 'country', 'notes'],
    requiredColumns: ['name'],
    exampleRow: [
      'Example Trading Co',
      'customer',
      'hello@example.com',
      '+10000000000',
      'Example City',
      'US',
      'Example row - delete before import',
    ],
  ),
  MigrationTemplate(
    key: 'products',
    label: 'Products & inventory',
    description: 'Stock items with SKU, price, cost and opening quantity.',
    columns: [
      'name',
      'sku',
      'price',
      'cost',
      'quantity',
      'unit',
      'low_stock_threshold',
    ],
    requiredColumns: ['name'],
    exampleRow: [
      'Example Product',
      'EX-001',
      '19.99',
      '9.50',
      '100',
      'pcs',
      '10',
    ],
  ),
  MigrationTemplate(
    key: 'accounting',
    label: 'Accounting entries',
    description: 'Income and expense history with dates and amounts.',
    columns: ['date', 'kind', 'category', 'amount', 'currency', 'notes'],
    requiredColumns: ['date', 'kind', 'amount'],
    exampleRow: [
      '2026-01-15',
      'income',
      'Sales',
      '1250.00',
      'USD',
      'Example row - delete before import',
    ],
  ),
];

/// Result of parsing + validating one CSV file against a template.
final class MigrationPreview {
  const MigrationPreview({
    required this.template,
    required this.rows,
    required this.errors,
    required this.warnings,
  });

  final MigrationTemplate template;

  /// Valid data rows (header excluded), keyed by column name.
  final List<Map<String, String>> rows;

  /// Blocking problems, each naming its 1-based file line.
  final List<String> errors;

  /// Non-blocking notes (unknown columns, skipped blank lines).
  final List<String> warnings;

  bool get isValid => errors.isEmpty && rows.isNotEmpty;
}

/// Parses CSV text (quoted cells, embedded commas/newlines, CRLF)
/// into rows of cells. Pure Dart; no I/O.
List<List<String>> parseCsv(String text) {
  final rows = <List<String>>[];
  var row = <String>[];
  var cell = StringBuffer();
  var inQuotes = false;
  final input = text.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
  for (var i = 0; i < input.length; i++) {
    final ch = input[i];
    if (inQuotes) {
      if (ch == '"') {
        if (i + 1 < input.length && input[i + 1] == '"') {
          cell.write('"');
          i++;
        } else {
          inQuotes = false;
        }
      } else {
        cell.write(ch);
      }
    } else if (ch == '"') {
      inQuotes = true;
    } else if (ch == ',') {
      row.add(cell.toString().trim());
      cell = StringBuffer();
    } else if (ch == '\n') {
      row.add(cell.toString().trim());
      cell = StringBuffer();
      rows.add(row);
      row = <String>[];
    } else {
      cell.write(ch);
    }
  }
  if (cell.isNotEmpty || row.isNotEmpty) {
    row.add(cell.toString().trim());
    rows.add(row);
  }
  return rows;
}

/// Validates [csvText] against [template]: header must contain every
/// required column, each data row must fill required columns, and
/// typed columns (amount/price/cost/quantity/date/email) must parse.
/// Nothing is sent anywhere; this is a local preview only.
MigrationPreview validateMigrationCsv(
  MigrationTemplate template,
  String csvText,
) {
  final errors = <String>[];
  final warnings = <String>[];
  final parsed = parseCsv(csvText);
  if (parsed.isEmpty) {
    return MigrationPreview(
      template: template,
      rows: const [],
      errors: const ['The file is empty.'],
      warnings: warnings,
    );
  }
  final header = parsed.first.map((c) => c.trim().toLowerCase()).toList();
  for (final required in template.requiredColumns) {
    if (!header.contains(required)) {
      errors.add('Missing required column "$required" in the header.');
    }
  }
  for (final column in header) {
    if (column.isNotEmpty && !template.columns.contains(column)) {
      warnings.add('Unknown column "$column" will be ignored by the import.');
    }
  }
  if (errors.isNotEmpty) {
    return MigrationPreview(
      template: template,
      rows: const [],
      errors: errors,
      warnings: warnings,
    );
  }

  final rows = <Map<String, String>>[];
  var blankLines = 0;
  for (var i = 1; i < parsed.length; i++) {
    final cells = parsed[i];
    if (cells.every((c) => c.trim().isEmpty)) {
      blankLines++;
      continue;
    }
    final line = i + 1;
    final record = <String, String>{
      for (var c = 0; c < header.length; c++)
        if (header[c].isNotEmpty)
          header[c]: c < cells.length ? cells[c].trim() : '',
    };
    var rowOk = true;
    for (final required in template.requiredColumns) {
      if ((record[required] ?? '').isEmpty) {
        errors.add('Line $line: "$required" is required but empty.');
        rowOk = false;
      }
    }
    for (final entry in record.entries) {
      final value = entry.value;
      if (value.isEmpty) continue;
      switch (entry.key) {
        case 'amount' || 'price' || 'cost':
          if (double.tryParse(value.replaceAll(',', '')) == null) {
            errors.add(
              'Line $line: "${entry.key}" value "$value" '
              'is not a number.',
            );
            rowOk = false;
          }
        case 'quantity' || 'low_stock_threshold':
          if (int.tryParse(value) == null) {
            errors.add(
              'Line $line: "${entry.key}" value "$value" '
              'is not a whole number.',
            );
            rowOk = false;
          }
        case 'date':
          if (DateTime.tryParse(value) == null) {
            errors.add(
              'Line $line: "date" value "$value" '
              'is not a valid date (use YYYY-MM-DD).',
            );
            rowOk = false;
          }
        case 'email':
          if (!value.contains('@') || !value.contains('.')) {
            errors.add(
              'Line $line: "email" value "$value" '
              'does not look like an email address.',
            );
            rowOk = false;
          }
        case 'kind':
          if (value.toLowerCase() != 'income' &&
              value.toLowerCase() != 'expense') {
            errors.add(
              'Line $line: "kind" must be income or expense, '
              'got "$value".',
            );
            rowOk = false;
          }
      }
    }
    if (rowOk) rows.add(record);
  }
  if (blankLines > 0) {
    warnings.add('$blankLines blank line(s) skipped.');
  }
  if (rows.isEmpty && errors.isEmpty) {
    errors.add('No data rows found below the header.');
  }
  return MigrationPreview(
    template: template,
    rows: rows,
    errors: errors,
    warnings: warnings,
  );
}
