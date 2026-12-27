import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/auth/domain/entities/session.dart';
import 'package:leadtend_app/features/auth/domain/repositories/auth_repository.dart';

/// Use cases validate input at the domain boundary, then delegate.
final class LoginUseCase {
  const LoginUseCase(this._repository);
  final AuthRepository _repository;

  Future<Result<Session>> call(String identifier, String password) {
    if (identifier.trim().isEmpty) {
      return Future.value(
        const Err(ValidationFailure('Enter your email or username.')),
      );
    }
    if (password.isEmpty) {
      return Future.value(
        const Err(ValidationFailure('Enter your password.')),
      );
    }
    return _repository.login(identifier.trim(), password);
  }
}

final class RestoreSessionUseCase {
  const RestoreSessionUseCase(this._repository);
  final AuthRepository _repository;
  Future<Result<Session>> call() => _repository.currentSession();
}

final class LogoutUseCase {
  const LogoutUseCase(this._repository);
  final AuthRepository _repository;
  Future<Result<void>> call() => _repository.logout();
}

/// Shared credential validation rules (mirrors backend minimums; the
/// backend remains authoritative).
abstract final class CredentialRules {
  static String? emailError(String value) {
    final email = value.trim();
    if (email.isEmpty) return 'Email is required.';
    final valid = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email);
    return valid ? null : 'Enter a valid email address.';
  }

  static String? passwordError(String value) {
    if (value.isEmpty) return 'Password is required.';
    if (value.length < 8) return 'Use at least 8 characters.';
    return null;
  }

  static String? nameError(String value) =>
      value.trim().isEmpty ? 'Name is required.' : null;
}

/// Password strength for the register/reset meter. Score 0..4; the backend
/// minimum (8+ characters) is the floor, variety raises the score.
abstract final class PasswordStrength {
  static int score(String value) {
    if (value.isEmpty) return 0;
    var points = 0;
    if (value.length >= 8) points++;
    if (value.length >= 12) points++;
    final classes = [
      RegExp(r'[a-z]').hasMatch(value),
      RegExp(r'[A-Z]').hasMatch(value),
      RegExp(r'[0-9]').hasMatch(value),
      RegExp(r'[^A-Za-z0-9]').hasMatch(value),
    ].where((c) => c).length;
    if (classes >= 2) points++;
    if (classes >= 3) points++;
    return points.clamp(0, 4);
  }

  static String label(String value) {
    if (value.isEmpty) return 'Use at least 8 characters.';
    return switch (score(value)) {
      0 || 1 => 'Weak — use at least 8 characters.',
      2 => 'Fair — add length or variety to strengthen it.',
      3 => 'Good password.',
      _ => 'Strong password.',
    };
  }
}

/// Human-readable message for an auth failure. Backend validation and
/// credential messages are already written for people and pass through;
/// transport/server failures get a plain explanation with a next step.
String humanizeAuthFailure(Failure failure) => switch (failure) {
      NetworkFailure() =>
        'Could not reach LeadTend. Check your connection and try again.',
      RateLimitFailure() => 'Too many attempts. Wait a moment, then try again.',
      ServerFailure() =>
        'LeadTend had a server problem. Please try again shortly.',
      UnknownFailure() => 'Something went wrong. Please try again.',
      _ => failure.message,
    };
