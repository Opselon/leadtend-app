import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

/// PKCE (RFC 7636) pair for the native Google sign-in flow. The
/// verifier never leaves the device except in the exchange POST;
/// only its S256 challenge travels in the browser start URL.
final class PkcePair {
  const PkcePair({required this.verifier, required this.challenge});
  final String verifier;
  final String challenge;
}

/// 48 random bytes base64url-encode to a 64-char verifier drawn
/// entirely from the RFC 7636 unreserved set (43–128 chars).
PkcePair generatePkcePair([Random? random]) {
  final rng = random ?? Random.secure();
  final bytes = List<int>.generate(48, (_) => rng.nextInt(256));
  final verifier = base64UrlEncode(bytes).replaceAll('=', '');
  return PkcePair(
    verifier: verifier,
    challenge: pkceChallengeForVerifier(verifier),
  );
}

/// S256 challenge: base64url(SHA-256(ASCII(verifier))), no padding —
/// 43 chars for a SHA-256 digest.
String pkceChallengeForVerifier(String verifier) =>
    base64UrlEncode(sha256.convert(ascii.encode(verifier)).bytes)
        .replaceAll('=', '');
