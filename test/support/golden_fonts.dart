// Shared real-font loading for golden tests (issue #15).
//
// Golden tests default to the Ahem block font. We load Roboto +
// MaterialIcons from the Flutter SDK so screenshots are readable and
// deterministic. Resolution must work on a developer machine AND on the
// pinned CI platform (GitHub ubuntu-latest), where the SDK lives in the
// flutter-action cache — not under $HOME/workspace. If the fonts cannot
// be found we throw: a silent Ahem fallback would produce a confusing
// pixel mismatch instead of a loud, diagnosable failure.
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

const _fontFiles = <String, List<String>>{
  'Roboto': ['Roboto-Regular.ttf', 'Roboto-Bold.ttf', 'Roboto-Medium.ttf'],
  'MaterialIcons': ['MaterialIcons-Regular.otf'],
};

/// Candidate Flutter SDK roots, most explicit first.
List<String> _candidateRoots() {
  final roots = <String>[];
  final env = Platform.environment['FLUTTER_ROOT'];
  if (env != null && env.isNotEmpty) roots.add(env);
  // flutter_tester lives at
  // <sdk>/bin/cache/artifacts/engine/<platform>/flutter_tester, so
  // walking up from the resolved executable finds the SDK root on any
  // machine (local checkout or CI cache) without env vars.
  var dir = File(Platform.resolvedExecutable).parent;
  for (var i = 0; i < 10; i++) {
    roots.add(dir.path);
    final parent = dir.parent;
    if (parent.path == dir.path) break;
    dir = parent;
  }
  final home = Platform.environment['HOME'];
  if (home != null && home.isNotEmpty) {
    roots.add('$home/workspace/.tools/flutter');
  }
  return roots;
}

String _materialFontsDir() {
  final tried = <String>[];
  for (final root in _candidateRoots()) {
    final dir = '$root/bin/cache/artifacts/material_fonts';
    tried.add(dir);
    final complete = _fontFiles.values
        .expand((files) => files)
        .every((file) => File('$dir/$file').existsSync());
    if (complete) return dir;
  }
  throw StateError(
    'Golden fonts not found: no Flutter SDK root contains '
    'bin/cache/artifacts/material_fonts with '
    '${_fontFiles.values.expand((f) => f).join(', ')}. '
    'Tried:\n${tried.join('\n')}',
  );
}

/// Loads Roboto + MaterialIcons for golden tests. Throws [StateError]
/// when the SDK fonts are missing — never silently falls back to Ahem.
Future<void> loadGoldenFonts() async {
  final dir = _materialFontsDir();
  for (final entry in _fontFiles.entries) {
    final loader = FontLoader(entry.key);
    for (final file in entry.value) {
      loader.addFont(
        Future.value(
          ByteData.sublistView(File('$dir/$file').readAsBytesSync()),
        ),
      );
    }
    await loader.load();
  }
}

/// Applies the loaded Roboto family so button label styles do not fall
/// back to the Ahem block font.
ThemeData withGoldenFont(ThemeData theme) =>
    theme.copyWith(textTheme: theme.textTheme.apply(fontFamily: 'Roboto'));
