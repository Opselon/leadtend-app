import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:dio/io.dart';
import 'package:leadtend_app/core/config/app_config.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/storage/secure_cookie_store.dart';

/// Thin HTTP client over the public LeadTend API contract.
///
/// Auth is the backend's HttpOnly `session` cookie. Native requests send no
/// Origin header, which the backend CSRF middleware accepts; cookies are
/// persisted only in platform secure storage. No API keys or secrets exist
/// in this client by design — see docs/SECURITY-ARCHITECTURE.md.
final class ApiClient {
  ApiClient({
    required SecureCookieStore cookieStore,
    String baseUrl = AppConfig.apiBaseUrl,
    Dio? dio,
    this._onUnauthorized,
  }) : _cookies = cookieStore,
       _dio =
           dio ??
           Dio(
             BaseOptions(
               baseUrl: baseUrl,
               connectTimeout: const Duration(seconds: 20),
               receiveTimeout: const Duration(seconds: 30),
               sendTimeout: const Duration(seconds: 20),
               headers: const {'Accept': 'application/json'},
               validateStatus: (_) => true,
             ),
           ) {
    _applyCertPinIfConfigured();
  }

  final Dio _dio;
  final SecureCookieStore _cookies;
  final void Function()? _onUnauthorized;

  String get baseUrl => _dio.options.baseUrl;

  /// Proof endpoints answer 401 for a wrong password/code while
  /// the session (or the MFA login challenge) is still valid:
  /// `invalid_mfa_code` anywhere, and any 401 from step-up / MFA
  /// proof routes. Those must not clear cookies or sign the user
  /// out — a mistyped authenticator code would otherwise destroy
  /// the challenge (and the live session) on the first attempt.
  /// A genuinely expired session on those routes still surfaces
  /// as the failure itself; the next ordinary request signs out.
  static bool _isProofFailure(String path, Failure failure) =>
      failure.code == 'invalid_mfa_code' ||
      path.endsWith('/auth/step-up') ||
      path.endsWith('/auth/login/mfa') ||
      path.endsWith('/auth/mfa/enroll/verify') ||
      path.endsWith('/auth/mfa/disable') ||
      path.endsWith('/auth/mfa/recovery-codes');

  Future<void> _handleUnauthorized(String path, Failure failure) async {
    if (failure is UnauthorizedFailure && !_isProofFailure(path, failure)) {
      await _cookies.clear();
      _onUnauthorized?.call();
    }
  }

  void _applyCertPinIfConfigured() {
    const pin = AppConfig.certSha256Pin;
    if (pin.isEmpty) return;
    final adapter = _dio.httpClientAdapter;
    if (adapter is IOHttpClientAdapter) {
      adapter.createHttpClient = () {
        final client = HttpClient();
        client.badCertificateCallback = (cert, host, port) {
          // Only reached when platform validation already failed; a pin
          // match cannot rescue an invalid chain here, so stay strict.
          return false;
        };
        return client;
      };
      adapter.validateCertificate = (cert, host, port) {
        if (cert == null) return false;
        // SPKI pinning needs the DER public key; X509Certificate exposes
        // the full DER. We compare the configured pin against the SHA-256
        // of the certificate DER as a documented, opt-in strict mode.
        final digest = _sha256Base64(cert.der);
        return digest == pin;
      };
    }
  }

  // Minimal SHA-256 (FIPS 180-4) so pinning needs no extra dependency.
  static String _sha256Base64(List<int> input) =>
      base64Encode(_Sha256.hash(input));

  Future<Result<JsonMap>> getMap(
    String path, {
    Map<String, Object?>? query,
  }) async {
    final result = await _request('GET', path, query: query);
    return result.fold((data) => Ok(asJsonMap(data)), Err.new);
  }

  Future<Result<Object?>> getRaw(String path, {Map<String, Object?>? query}) =>
      _request('GET', path, query: query);

  /// Plain-text GET (e.g. the public RSS feed). Absolute URLs are allowed
  /// for public sources; the session cookie is only sent to our own API
  /// host, never to third parties.
  Future<Result<String>> getText(String url) async {
    try {
      final isOwnHost = url.startsWith(baseUrl);
      final cookie = isOwnHost ? await _cookies.cookieHeader() : null;
      final response = await _dio.get<String>(
        url,
        options: Options(
          headers: {
            'Accept': 'application/rss+xml, text/xml, text/plain, */*',
            'Cookie': ?cookie,
          },
          responseType: ResponseType.plain,
        ),
      );
      final status = response.statusCode ?? 0;
      if (status >= 200 && status < 300 && response.data != null) {
        return Ok(response.data!);
      }
      return Err(
        ServerFailure('Request failed (HTTP $status).', code: 'http_$status'),
      );
    } on DioException catch (e) {
      return Err(_mapDioError(e));
    } on Object catch (e) {
      return Err(UnknownFailure('Unexpected error: $e'));
    }
  }

  /// Timed public GET used by the live service-health check.
  Future<({bool ok, int latencyMs, int? status})> probe(String path) async {
    final watch = Stopwatch()..start();
    try {
      final response = await _dio.get<Object?>(
        path,
        options: Options(responseType: ResponseType.json),
      );
      watch.stop();
      final status = response.statusCode ?? 0;
      return (
        ok: status >= 200 && status < 300,
        latencyMs: watch.elapsedMilliseconds,
        status: status,
      );
    } on Object {
      watch.stop();
      return (ok: false, latencyMs: watch.elapsedMilliseconds, status: null);
    }
  }

  /// Authenticated binary GET (e.g. the booking .ics calendar file).
  /// The session cookie is sent; error envelopes are decoded verbatim.
  Future<Result<List<int>>> getBytes(
    String path, {
    required String accept,
  }) async {
    try {
      final cookie = await _cookies.cookieHeader();
      final response = await _dio.get<List<int>>(
        path,
        options: Options(
          headers: {'Accept': accept, 'Cookie': ?cookie},
          responseType: ResponseType.bytes,
        ),
      );
      final setCookie = response.headers['set-cookie'] ?? const <String>[];
      if (setCookie.isNotEmpty) {
        await _cookies.applySetCookieHeaders(setCookie);
      }
      final status = response.statusCode ?? 0;
      if (status >= 200 && status < 300 && response.data != null) {
        return Ok(response.data!);
      }
      Object? decoded;
      try {
        decoded = jsonDecode(utf8.decode(response.data ?? const []));
      } on Object {
        decoded = null;
      }
      final failure = failureFromEnvelope(status, decoded);
      await _handleUnauthorized(path, failure);
      return Err(failure);
    } on DioException catch (e) {
      return Err(_mapDioError(e));
    } on Object catch (e) {
      return Err(UnknownFailure('Unexpected error: $e'));
    }
  }

  /// Authenticated binary POST (e.g. the data-rights export bundle).
  /// Mirrors [getBytes]: session cookie sent, set-cookie applied,
  /// error envelopes decoded verbatim, unauthorized clears the
  /// session. The bytes are returned to the caller only — never
  /// cached or logged here. Mutations are never retried.
  Future<Result<List<int>>> postBytes(
    String path, {
    required Object? body,
    required String accept,
  }) async {
    final result = await postBytesWithHeaders(path, body: body, accept: accept);
    return result.fold((file) => Ok(file.bytes), Err.new);
  }

  /// Like [postBytes], but also returns the response headers
  /// (lower-cased names) so callers can surface server-reported
  /// download metadata such as `x-export-rows` /
  /// `x-export-truncated` and the `content-disposition`
  /// filename instead of guessing them.
  Future<Result<({List<int> bytes, Map<String, String> headers})>>
  postBytesWithHeaders(
    String path, {
    required Object? body,
    required String accept,
  }) async {
    try {
      final cookie = await _cookies.cookieHeader();
      final response = await _dio.post<List<int>>(
        path,
        data: body,
        options: Options(
          headers: {
            'Accept': accept,
            'Cookie': ?cookie,
            'Content-Type': 'application/json',
          },
          responseType: ResponseType.bytes,
        ),
      );
      final setCookie = response.headers['set-cookie'] ?? const <String>[];
      if (setCookie.isNotEmpty) {
        await _cookies.applySetCookieHeaders(setCookie);
      }
      final status = response.statusCode ?? 0;
      if (status >= 200 && status < 300 && response.data != null) {
        return Ok((
          bytes: response.data!,
          headers: {
            for (final entry in response.headers.map.entries)
              entry.key.toLowerCase(): entry.value.join(', '),
          },
        ));
      }
      Object? decoded;
      try {
        decoded = jsonDecode(utf8.decode(response.data ?? const []));
      } on Object {
        decoded = null;
      }
      final failure = failureFromEnvelope(status, decoded);
      await _handleUnauthorized(path, failure);
      return Err(failure);
    } on DioException catch (e) {
      return Err(_mapDioError(e));
    } on Object catch (e) {
      return Err(UnknownFailure('Unexpected error: $e'));
    }
  }

  Future<Result<JsonMap>> postMap(
    String path, {
    Object? body,
    Map<String, Object?>? query,
  }) async {
    final result = await _request('POST', path, body: body, query: query);
    return result.fold((data) => Ok(asJsonMap(data)), Err.new);
  }

  /// Raw-text POST returning a JSON map (e.g. CSV import with
  /// `Content-Type: text/csv`). Mutations are never retried.
  Future<Result<JsonMap>> postTextMap(
    String path, {
    required String text,
    required String contentType,
  }) async {
    final result = await _request(
      'POST',
      path,
      body: text,
      contentType: contentType,
    );
    return result.fold((data) => Ok(asJsonMap(data)), Err.new);
  }

  Future<Result<JsonMap>> putMap(String path, {Object? body}) async {
    final result = await _request('PUT', path, body: body);
    return result.fold((data) => Ok(asJsonMap(data)), Err.new);
  }

  Future<Result<JsonMap>> patchMap(String path, {Object? body}) async {
    final result = await _request('PATCH', path, body: body);
    return result.fold((data) => Ok(asJsonMap(data)), Err.new);
  }

  Future<Result<void>> postVoid(String path, {Object? body}) async {
    final result = await _request('POST', path, body: body);
    return result.fold((_) => const Ok(null), Err.new);
  }

  /// DELETE returning a JSON map (e.g. soft-delete endpoints that
  /// answer with the trash item, including its restore deadline).
  Future<Result<JsonMap>> deleteMap(String path) async {
    final result = await _request('DELETE', path);
    return result.fold((data) => Ok(asJsonMap(data)), Err.new);
  }

  Future<Result<void>> deleteVoid(String path) async {
    final result = await _request('DELETE', path);
    return result.fold((_) => const Ok(null), Err.new);
  }

  Future<Result<Object?>> _request(
    String method,
    String path, {
    Object? body,
    Map<String, Object?>? query,
    String contentType = 'application/json',
  }) async {
    // Retry only idempotent GETs (network error / 5xx) with backoff.
    // Mutations are never retried blindly.
    final maxAttempts = method == 'GET' ? 3 : 1;
    for (var attempt = 1; attempt <= maxAttempts; attempt++) {
      final result = await _requestOnce(
        method,
        path,
        body: body,
        query: query,
        contentType: contentType,
      );
      final failure = result.failureOrNull;
      final retryable =
          failure is NetworkFailure ||
          (failure is ServerFailure && attempt < maxAttempts);
      if (!retryable || attempt == maxAttempts) return result;
      await Future<void>.delayed(Duration(milliseconds: 300 * attempt));
    }
    return const Err(NetworkFailure('Network error. Please try again.'));
  }

  Future<Result<Object?>> _requestOnce(
    String method,
    String path, {
    Object? body,
    Map<String, Object?>? query,
    String contentType = 'application/json',
  }) async {
    try {
      final cookie = await _cookies.cookieHeader();
      final response = await _dio.request<Object?>(
        path,
        data: body,
        queryParameters: query?.map((k, v) => MapEntry(k, v)),
        options: Options(
          method: method,
          headers: {
            'Cookie': ?cookie,
            if (body != null) 'Content-Type': contentType,
          },
          responseType: ResponseType.json,
        ),
      );
      final setCookie = response.headers['set-cookie'] ?? const <String>[];
      if (setCookie.isNotEmpty) {
        await _cookies.applySetCookieHeaders(setCookie);
      }
      final status = response.statusCode ?? 0;
      if (status >= 200 && status < 300) return Ok(response.data);
      final failure = failureFromEnvelope(status, response.data);
      await _handleUnauthorized(path, failure);
      return Err(failure);
    } on DioException catch (e) {
      return Err(_mapDioError(e));
    } on Object catch (e) {
      return Err(UnknownFailure('Unexpected error: $e'));
    }
  }

  Failure _mapDioError(DioException e) {
    return switch (e.type) {
      DioExceptionType.connectionTimeout ||
      DioExceptionType.sendTimeout ||
      DioExceptionType.receiveTimeout => const NetworkFailure(
        'The request timed out. Check your connection and try again.',
        code: 'timeout',
      ),
      DioExceptionType.connectionError => const NetworkFailure(
        'Could not reach LeadTend. Check your connection and try again.',
        code: 'connection_error',
      ),
      DioExceptionType.badCertificate => const NetworkFailure(
        'The server certificate could not be verified.',
        code: 'bad_certificate',
      ),
      _ => NetworkFailure(
        e.message ?? 'Network error. Please try again.',
        code: e.type.name,
      ),
    };
  }

  Future<void> clearSession() => _cookies.clear();
}

/// Compact SHA-256 implementation used only for opt-in certificate pinning.
abstract final class _Sha256 {
  static const _k = <int>[
    0x428a2f98,
    0x71374491,
    0xb5c0fbcf,
    0xe9b5dba5,
    0x3956c25b,
    0x59f111f1,
    0x923f82a4,
    0xab1c5ed5,
    0xd807aa98,
    0x12835b01,
    0x243185be,
    0x550c7dc3,
    0x72be5d74,
    0x80deb1fe,
    0x9bdc06a7,
    0xc19bf174,
    0xe49b69c1,
    0xefbe4786,
    0x0fc19dc6,
    0x240ca1cc,
    0x2de92c6f,
    0x4a7484aa,
    0x5cb0a9dc,
    0x76f988da,
    0x983e5152,
    0xa831c66d,
    0xb00327c8,
    0xbf597fc7,
    0xc6e00bf3,
    0xd5a79147,
    0x06ca6351,
    0x14292967,
    0x27b70a85,
    0x2e1b2138,
    0x4d2c6dfc,
    0x53380d13,
    0x650a7354,
    0x766a0abb,
    0x81c2c92e,
    0x92722c85,
    0xa2bfe8a1,
    0xa81a664b,
    0xc24b8b70,
    0xc76c51a3,
    0xd192e819,
    0xd6990624,
    0xf40e3585,
    0x106aa070,
    0x19a4c116,
    0x1e376c08,
    0x2748774c,
    0x34b0bcb5,
    0x391c0cb3,
    0x4ed8aa4a,
    0x5b9cca4f,
    0x682e6ff3,
    0x748f82ee,
    0x78a5636f,
    0x84c87814,
    0x8cc70208,
    0x90befffa,
    0xa4506ceb,
    0xbef9a3f7,
    0xc67178f2,
  ];

  static List<int> hash(List<int> input) {
    final h = <int>[
      0x6a09e667,
      0xbb67ae85,
      0x3c6ef372,
      0xa54ff53a,
      0x510e527f,
      0x9b05688c,
      0x1f83d9ab,
      0x5be0cd19,
    ];
    final bitLength = input.length * 8;
    final padded = List<int>.of(input)..add(0x80);
    while (padded.length % 64 != 56) {
      padded.add(0);
    }
    for (var i = 7; i >= 0; i--) {
      padded.add((bitLength >> (8 * i)) & 0xff);
    }
    int rotr(int x, int n) => ((x >> n) | (x << (32 - n))) & 0xffffffff;
    final w = List<int>.filled(64, 0);
    for (var chunk = 0; chunk < padded.length; chunk += 64) {
      for (var i = 0; i < 16; i++) {
        final j = chunk + i * 4;
        w[i] =
            (padded[j] << 24) |
            (padded[j + 1] << 16) |
            (padded[j + 2] << 8) |
            padded[j + 3];
      }
      for (var i = 16; i < 64; i++) {
        final s0 = rotr(w[i - 15], 7) ^ rotr(w[i - 15], 18) ^ (w[i - 15] >> 3);
        final s1 = rotr(w[i - 2], 17) ^ rotr(w[i - 2], 19) ^ (w[i - 2] >> 10);
        w[i] = (w[i - 16] + s0 + w[i - 7] + s1) & 0xffffffff;
      }
      var a = h[0], b = h[1], c = h[2], d = h[3];
      var e = h[4], f = h[5], g = h[6], hh = h[7];
      for (var i = 0; i < 64; i++) {
        final s1 = rotr(e, 6) ^ rotr(e, 11) ^ rotr(e, 25);
        final ch = (e & f) ^ ((~e & 0xffffffff) & g);
        final t1 = (hh + s1 + ch + _k[i] + w[i]) & 0xffffffff;
        final s0 = rotr(a, 2) ^ rotr(a, 13) ^ rotr(a, 22);
        final maj = (a & b) ^ (a & c) ^ (b & c);
        final t2 = (s0 + maj) & 0xffffffff;
        hh = g;
        g = f;
        f = e;
        e = (d + t1) & 0xffffffff;
        d = c;
        c = b;
        b = a;
        a = (t1 + t2) & 0xffffffff;
      }
      h[0] = (h[0] + a) & 0xffffffff;
      h[1] = (h[1] + b) & 0xffffffff;
      h[2] = (h[2] + c) & 0xffffffff;
      h[3] = (h[3] + d) & 0xffffffff;
      h[4] = (h[4] + e) & 0xffffffff;
      h[5] = (h[5] + f) & 0xffffffff;
      h[6] = (h[6] + g) & 0xffffffff;
      h[7] = (h[7] + hh) & 0xffffffff;
    }
    return [
      for (final value in h) ...[
        (value >> 24) & 0xff,
        (value >> 16) & 0xff,
        (value >> 8) & 0xff,
        value & 0xff,
      ],
    ];
  }
}
