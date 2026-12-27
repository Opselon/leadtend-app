import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Architecture guard: domain layers are pure Dart (no Flutter, Dio or
/// package imports beyond this package's own domain/core contracts), and
/// no feature calls internal-only endpoints from customer code paths.
void main() {
  test('domain layers have no Flutter/package imports', () {
    final lib = Directory('lib');
    final violations = <String>[];
    for (final entity in lib.listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final normalized = entity.path.replaceAll('\\', '/');
      final isDomain = normalized.contains('/domain/') ||
          normalized.contains('lib/core/errors/') ||
          normalized.contains('lib/core/permissions/') ||
          normalized.contains('lib/core/domain/');
      if (!isDomain) continue;
      for (final line in entity.readAsLinesSync()) {
        final trimmed = line.trim();
        if (!trimmed.startsWith('import ')) continue;
        final allowed = trimmed.contains("import 'dart:") ||
            trimmed.contains('package:leadtend_app/core/') ||
            trimmed.contains('/domain/');
        if (!allowed) violations.add('$normalized: $trimmed');
      }
    }
    expect(violations, isEmpty, reason: violations.join('\n'));
  });

  test('customer features never call internal CRM endpoints', () {
    const customerFeatures = [
      'auth',
      'dashboard',
      'orders',
      'billing',
      'bookings',
      'services',
      'profile',
      'support',
      'settings',
    ];
    const forbidden = [
      '/api/v1/leads',
      '/api/v1/analytics/',
      '/api/v1/dashboard/',
      '/api/v1/approval',
      '/api/v1/audit-logs',
      '/api/v1/ai-engine',
      '/api/v1/team',
      '/api/v1/discovery',
    ];
    final violations = <String>[];
    for (final feature in customerFeatures) {
      final dir = Directory('lib/features/$feature');
      if (!dir.existsSync()) continue;
      for (final entity in dir.listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        final content = entity.readAsStringSync();
        for (final endpoint in forbidden) {
          if (content.contains(endpoint)) {
            violations.add('${entity.path}: $endpoint');
          }
        }
      }
    }
    expect(violations, isEmpty, reason: violations.join('\n'));
  });

  test('no embedded secrets or staging URLs in lib', () {
    final violations = <String>[];
    final secretPattern = RegExp(
      r'(api[_-]?key|secret|password)\s*[:=]\s*[' "'" r'"][A-Za-z0-9_\-]{12,}',
      caseSensitive: false,
    );
    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final content = entity.readAsStringSync();
      if (secretPattern.hasMatch(content)) violations.add(entity.path);
      if (content.contains('localhost') || content.contains('127.0.0.1')) {
        violations.add('${entity.path}: localhost');
      }
    }
    expect(violations, isEmpty, reason: violations.join('\n'));
  });
}
