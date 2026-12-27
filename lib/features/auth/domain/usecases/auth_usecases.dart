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
