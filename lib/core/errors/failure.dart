/// Sealed failure hierarchy + Result. Pure Dart: no Flutter/package imports.
sealed class Failure {
  const Failure(this.message, {this.code});
  final String message;
  final String? code;
}

final class NetworkFailure extends Failure {
  const NetworkFailure(super.message, {super.code});
}

final class UnauthorizedFailure extends Failure {
  const UnauthorizedFailure(super.message, {super.code});
}

final class ForbiddenFailure extends Failure {
  const ForbiddenFailure(super.message, {super.code});
}

final class ValidationFailure extends Failure {
  const ValidationFailure(super.message, {super.code});
}

final class NotFoundFailure extends Failure {
  const NotFoundFailure(super.message, {super.code});
}

final class RateLimitFailure extends Failure {
  const RateLimitFailure(super.message, {super.code});
}

final class ServerFailure extends Failure {
  const ServerFailure(super.message, {super.code, this.statusCode});
  final int? statusCode;
}

final class UnknownFailure extends Failure {
  const UnknownFailure(super.message, {super.code});
}

sealed class Result<T> {
  const Result();
  R fold<R>(R Function(T value) onOk, R Function(Failure failure) onErr) =>
      switch (this) {
        Ok<T>(:final value) => onOk(value),
        Err<T>(:final failure) => onErr(failure),
      };
  T? get valueOrNull => switch (this) {
        Ok<T>(:final value) => value,
        Err<T>() => null,
      };
  Failure? get failureOrNull => switch (this) {
        Ok<T>() => null,
        Err<T>(:final failure) => failure,
      };
  bool get isOk => this is Ok<T>;
}

final class Ok<T> extends Result<T> {
  const Ok(this.value);
  final T value;
}

final class Err<T> extends Result<T> {
  const Err(this.failure);
  final Failure failure;
}

/// Maps the backend error envelope `{error:{code,message}}` to a Failure.
Failure failureFromEnvelope(int? statusCode, Object? body) {
  var code = 'unknown';
  var message = 'Something went wrong. Please try again.';
  if (body is Map) {
    final error = body['error'];
    if (error is Map) {
      if (error['code'] is String) code = error['code'] as String;
      if (error['message'] is String) message = error['message'] as String;
    }
  }
  return switch (statusCode) {
    401 => UnauthorizedFailure(message, code: code),
    403 => ForbiddenFailure(message, code: code),
    404 => NotFoundFailure(message, code: code),
    409 || 422 => ValidationFailure(message, code: code),
    429 => RateLimitFailure(message, code: code),
    _ when statusCode != null && statusCode >= 500 =>
      ServerFailure(message, code: code, statusCode: statusCode),
    _ => UnknownFailure(message, code: code),
  };
}
