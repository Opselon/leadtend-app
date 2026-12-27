import 'package:flutter/foundation.dart';

/// Single place that answers "where are we running". Feature code never
/// scatters dart:io Platform checks; it asks PlatformInfo or a capability
/// interface. Web-safe (no dart:io).
abstract final class PlatformInfo {
  static bool get isWeb => kIsWeb;
  static bool get isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;
  static bool get isIOS =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;
  static bool get isWindows =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.windows;
  static bool get isDesktop =>
      isWindows ||
      (!kIsWeb &&
          (defaultTargetPlatform == TargetPlatform.macOS ||
              defaultTargetPlatform == TargetPlatform.linux));
  static String get name => kIsWeb ? 'web' : defaultTargetPlatform.name;
}

/// Biometric/device-PIN gate capability. Implementation lives in
/// lib/platform/shared; tests substitute a fake.
abstract interface class BiometricGate {
  Future<bool> isSupported();
  Future<bool> authenticate(String reason);
}
