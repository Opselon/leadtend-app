// Version drift guard: AppConfig.appVersion is a hand-maintained
// constant shown in Settings / What's new, and it silently fell
// behind pubspec once (0.68.0 vs 0.69.0+69, found wave 69).
// This test pins the constant, the pubspec version and the
// CHANGELOG heading together so a bump cannot drift again.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:leadtend_app/core/config/app_config.dart';

void main() {
  test('appVersion matches pubspec version and CHANGELOG heading', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final match = RegExp(
      r'^version:\s*(\d+\.\d+\.\d+)\+(\d+)\s*$',
      multiLine: true,
    ).firstMatch(pubspec);
    expect(match, isNotNull, reason: 'pubspec version line not found');
    expect(
      AppConfig.appVersion,
      match!.group(1),
      reason: 'bump AppConfig.appVersion in lockstep with pubspec',
    );
    final changelog = File('CHANGELOG.md').readAsStringSync();
    expect(
      changelog,
      contains('## ${match.group(1)} '),
      reason: 'CHANGELOG needs a heading for the current version',
    );
  });
}
