import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Meaningful-names guard (AGENTS.md "NAMING LAW").
///
/// Purpose: fail the suite if a development-sequence name (a round
/// label combined with a number) re-enters the source as a path,
/// identifier, comment or doc reference. Names must describe the
/// domain behaviour, never the order the work happened in.
/// Dependencies: dart:io file listing only; mirrors
/// tool/check_meaningful_names.sh, which CI also runs directly.
/// Allowlist (history only): CHANGELOG.md and
/// docs/audits/meaningful-names/. This file is excluded from its own
/// content scan; the forbidden pattern is built by concatenation so
/// it never appears literally here.
void main() {
  // Built by concatenation: the literal pattern must not appear here.
  final round = ['wa', 've'].join();
  final pattern = RegExp(
    '($round|pha${'se'}|spr${'int'})[ _-]?[0-9]|master[ _-]$round',
    caseSensitive: false,
  );

  bool allowlisted(String path) =>
      path == 'CHANGELOG.md' ||
      path.startsWith('docs/audits/meaningful-names/') ||
      path == 'test/meaningful_names_guard_test.dart';

  List<File> filesUnder(List<String> roots) => [
    for (final root in roots)
      if (Directory(root).existsSync())
        ...Directory(root)
            .listSync(recursive: true)
            .whereType<File>()
            .where((f) => !f.path.contains('/build/')),
  ];

  String norm(File f) => f.path.replaceAll('\\', '/');

  test('no sequence-numbered paths in source, tests or docs', () {
    final violations = <String>[
      for (final file in filesUnder([
        'lib',
        'test',
        'integration_test',
        'docs',
      ]))
        if (!allowlisted(norm(file)) && pattern.hasMatch(norm(file)))
          norm(file),
    ];
    expect(
      violations,
      isEmpty,
      reason:
          'Rename to a domain name (AGENTS.md NAMING LAW):\n'
          '${violations.join('\n')}',
    );
  });

  test('no sequence-numbered names in source or doc content', () {
    final violations = <String>[];
    final roots = filesUnder(['lib', 'test', 'integration_test', 'docs'])
      ..addAll([
        for (final name in ['README.md', 'CONTRIBUTING.md', 'AGENTS.md'])
          if (File(name).existsSync()) File(name),
      ]);
    for (final file in roots) {
      final path = norm(file);
      if (allowlisted(path)) continue;
      if (!path.endsWith('.dart') && !path.endsWith('.md')) continue;
      final lines = file.readAsLinesSync();
      for (var i = 0; i < lines.length; i++) {
        if (pattern.hasMatch(lines[i])) {
          violations.add('$path:${i + 1}: ${lines[i].trim()}');
        }
      }
    }
    expect(
      violations,
      isEmpty,
      reason:
          'Use domain terms instead (AGENTS.md NAMING LAW):\n'
          '${violations.join('\n')}',
    );
  });
}
