import 'package:flutter_test/flutter_test.dart';
import 'package:leadtend_app/core/errors/failure.dart';

void main() {
  group('failureFromEnvelope', () {
    test('maps 401 envelope to UnauthorizedFailure', () {
      final failure = failureFromEnvelope(401, {
        'error': {'code': 'unauthorized', 'message': 'Sign in required'},
      });
      expect(failure, isA<UnauthorizedFailure>());
      expect(failure.message, 'Sign in required');
      expect(failure.code, 'unauthorized');
    });

    test('maps 403/404/422/429/500', () {
      expect(failureFromEnvelope(403, null), isA<ForbiddenFailure>());
      expect(failureFromEnvelope(404, null), isA<NotFoundFailure>());
      expect(failureFromEnvelope(422, null), isA<ValidationFailure>());
      expect(failureFromEnvelope(429, null), isA<RateLimitFailure>());
      expect(failureFromEnvelope(500, null), isA<ServerFailure>());
    });

    test('tolerates malformed bodies', () {
      final failure = failureFromEnvelope(400, 'nope');
      expect(failure, isA<UnknownFailure>());
      expect(failure.message, isNotEmpty);
    });
  });

  group('Result', () {
    test('fold and accessors', () {
      const ok = Ok<int>(3);
      expect(ok.fold((v) => v + 1, (_) => -1), 4);
      expect(ok.valueOrNull, 3);
      expect(ok.isOk, isTrue);
      const err = Err<int>(ValidationFailure('bad'));
      expect(err.fold((v) => v, (f) => -1), -1);
      expect(err.failureOrNull?.message, 'bad');
      expect(err.isOk, isFalse);
    });
  });
}
