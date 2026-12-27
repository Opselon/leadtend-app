import 'package:leadtend_app/core/platform/platform_info.dart';
import 'package:local_auth/local_auth.dart';

/// local_auth-backed [BiometricGate] (Android BiometricPrompt, iOS
/// Face/Touch ID, Windows Hello). Failures return false, never throw
/// across the capability boundary.
final class LocalAuthBiometricGate implements BiometricGate {
  LocalAuthBiometricGate([LocalAuthentication? auth])
      : _auth = auth ?? LocalAuthentication();

  final LocalAuthentication _auth;

  @override
  Future<bool> isSupported() async {
    try {
      return await _auth.isDeviceSupported();
    } on Object {
      return false;
    }
  }

  @override
  Future<bool> authenticate(String reason) async {
    try {
      return await _auth.authenticate(
        localizedReason: reason,
        persistAcrossBackgrounding: true,
      );
    } on Object {
      return false;
    }
  }
}
