// Platform template drift guard for the Android/iOS/Windows runners.
//
// Why: platform files are hand-maintained copies of the Flutter
// template and silently fell behind it once (iOS deployment target
// 14.0 vs the Flutter 3.50 template's 15.0, and the Windows runner
// missing the template's CWE-126 bounded-length conversion). This
// test pins the security-relevant template invariants so a future
// Flutter upgrade cannot drift again unnoticed.
//
// Dependencies: dart:io file reads only. No production code, no
// network, no platform channels.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('iOS deployment target matches the Flutter template floor', () {
    final project = File('ios/Runner.xcodeproj/project.pbxproj')
        .readAsStringSync();
    final targets = RegExp(r'IPHONEOS_DEPLOYMENT_TARGET = (\d+)\.(\d+);')
        .allMatches(project)
        .toList();
    expect(targets, isNotEmpty, reason: 'no iOS deployment target found');
    for (final target in targets) {
      final major = int.parse(target.group(1)!);
      expect(
        major,
        greaterThanOrEqualTo(15),
        reason: 'Flutter 3.50 template floor is iOS 15.0',
      );
    }
  });

  test('Windows runner bounds UTF-16 length before conversion', () {
    final utils = File('windows/runner/utils.cpp').readAsStringSync();
    expect(
      utils,
      contains('wcsnlen(utf16_string, UNICODE_STRING_MAX_CHARS)'),
      reason: 'template CWE-126 bounded-length conversion must stay',
    );
    expect(
      utils,
      isNot(contains('(int)wcslen(utf16_string)')),
      reason: 'unbounded wcslen cast must not return',
    );
  });

  test('Android manifest stays minimal with cleartext off', () {
    final manifest = File('android/app/src/main/AndroidManifest.xml')
        .readAsStringSync();
    final permissions = RegExp(r'android:name="android\.permission\.([A-Z_]+)"')
        .allMatches(manifest)
        .map((match) => match.group(1))
        .toSet();
    expect(permissions, {'INTERNET', 'USE_BIOMETRIC'});
    expect(manifest, isNot(contains('usesCleartextTraffic="true"')));
  });
}
