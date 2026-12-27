import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Architecture guard (docs/ARCHITECTURE.md). These tests fail CI on any
/// dependency-rule violation:
/// 1. Domain layers are pure Dart: no Flutter/Dio/Riverpod, no data or
///    presentation imports. Cross-context domain imports are published
///    language (entities/repository ports/use-cases) only.
/// 2. Presentation never imports data directly; it talks to domain ports
///    through Riverpod providers wired in the composition root (app/di).
/// 3. Cross-feature imports go through the feature barrel, except the
///    documented domain-to-domain and data-to-domain published language.
/// 4. No feature dependency cycles (barrel graph is acyclic).
/// 5. No hardcoded colors in feature widgets (design-system tokens only).
/// 6. dart:io only in core/network (cert pinning) — platform checks go
///    through core/platform PlatformInfo, keeping shared code web-safe.
/// 7. Customer features never call internal CRM endpoints.
/// 8. No embedded secrets or staging URLs.
void main() {
  final files = Directory('lib')
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart'))
      .toList();
  String norm(File f) => f.path.replaceAll('\\', '/');
  List<String> importsOf(File f) => f
      .readAsLinesSync()
      .map((l) => l.trim())
      .where((l) => l.startsWith("import '"))
      .map((l) => l.split("'")[1])
      .toList();

  test('domain layers are pure Dart', () {
    final violations = <String>[];
    for (final file in files) {
      final path = norm(file);
      final isDomain =
          path.contains('/domain/') ||
          path.contains('lib/core/errors/') ||
          path.contains('lib/core/permissions/');
      if (!isDomain) continue;
      for (final imp in importsOf(file)) {
        final allowed =
            imp.startsWith('dart:') ||
            imp.startsWith('package:leadtend_app/core/domain/') ||
            imp.startsWith('package:leadtend_app/core/errors/') ||
            imp.startsWith('package:leadtend_app/core/permissions/') ||
            imp.contains('/domain/');
        if (!allowed) violations.add('$path -> $imp');
      }
    }
    expect(violations, isEmpty, reason: violations.join('\n'));
  });

  test('presentation never imports data directly', () {
    final violations = <String>[];
    for (final file in files) {
      final path = norm(file);
      if (!path.contains('/presentation/')) continue;
      for (final imp in importsOf(file)) {
        if (imp.contains('/data/')) violations.add('$path -> $imp');
      }
    }
    expect(violations, isEmpty, reason: violations.join('\n'));
  });

  test('cross-feature imports use barrels or published domain language', () {
    final violations = <String>[];
    final featureOf = RegExp(r'lib/features/([^/]+)/');
    for (final file in files) {
      final path = norm(file);
      final own = featureOf.firstMatch(path)?.group(1);
      if (own == null) continue;
      for (final imp in importsOf(file)) {
        final match = RegExp(r'package:leadtend_app/features/([^/]+)/(.+)')
            .firstMatch(imp);
        if (match == null) continue;
        final other = match.group(1)!;
        final rest = match.group(2)!;
        if (other == own) continue;
        final isBarrel = rest == '$other.dart';
        final isPublishedDomain = rest.startsWith('domain/');
        if (!isBarrel && !isPublishedDomain) {
          violations.add('$path -> $imp');
        }
      }
    }
    expect(violations, isEmpty, reason: violations.join('\n'));
  });

  test('feature dependency graph is acyclic', () {
    final edges = <String, Set<String>>{};
    final featureOf = RegExp(r'lib/features/([^/]+)/');
    for (final file in files) {
      final own = featureOf.firstMatch(norm(file))?.group(1);
      if (own == null) continue;
      for (final imp in importsOf(file)) {
        final other = RegExp(r'package:leadtend_app/features/([^/]+)/')
            .firstMatch(imp)
            ?.group(1);
        if (other != null && other != own) {
          edges.putIfAbsent(own, () => {}).add(other);
        }
      }
    }
    final visiting = <String>{};
    final done = <String>{};
    String? cycle;
    void visit(String node, List<String> stack) {
      if (cycle != null || done.contains(node)) return;
      if (visiting.contains(node)) {
        cycle = [...stack, node].join(' -> ');
        return;
      }
      visiting.add(node);
      for (final next in edges[node] ?? const <String>{}) {
        visit(next, [...stack, node]);
      }
      visiting.remove(node);
      done.add(node);
    }

    for (final node in edges.keys) {
      visit(node, []);
    }
    expect(cycle, isNull, reason: 'feature cycle: $cycle');
  });

  test('every feature and core module has a barrel export', () {
    final missing = <String>[];
    for (final dir in Directory(
      'lib/features',
    ).listSync().whereType<Directory>()) {
      final name = dir.path.split('/').last;
      if (!File('${dir.path}/$name.dart').existsSync()) missing.add(name);
    }
    for (final dir in Directory('lib/core').listSync().whereType<Directory>()) {
      final name = dir.path.split('/').last;
      if (!File('${dir.path}/$name.dart').existsSync()) {
        missing.add('core/$name');
      }
    }
    expect(missing, isEmpty, reason: 'missing barrels: $missing');
  });

  test('no hardcoded colors in feature widgets', () {
    final violations = <String>[];
    final pattern = RegExp(r'Color\(0x|Colors\.[a-z]');
    for (final file in files) {
      final path = norm(file);
      if (!path.contains('lib/features/')) continue;
      if (pattern.hasMatch(file.readAsStringSync())) violations.add(path);
    }
    expect(violations, isEmpty, reason: violations.join('\n'));
  });

  test('dart:io confined to core/network', () {
    final violations = <String>[];
    for (final file in files) {
      final path = norm(file);
      if (path.contains('lib/core/network/')) continue;
      if (importsOf(file).contains('dart:io')) violations.add(path);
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
      r'(api[_-]?key|secret|password)\s*[:=]\s*['
      "'"
      r'"][A-Za-z0-9_\-]{12,}',
      caseSensitive: false,
    );
    for (final file in files) {
      final content = file.readAsStringSync();
      if (secretPattern.hasMatch(content)) violations.add(file.path);
      if (content.contains('localhost') || content.contains('127.0.0.1')) {
        violations.add('${file.path}: localhost');
      }
    }
    expect(violations, isEmpty, reason: violations.join('\n'));
  });
}
