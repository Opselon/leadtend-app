#!/usr/bin/env bash
# APK security audit: fails on embedded secret patterns, cleartext or
# staging/localhost URLs inside the built artifact. Read-only.
set -euo pipefail

APK="${1:?usage: audit_apk.sh <path-to-apk>}"
if [ ! -f "$APK" ]; then
  echo "APK not found: $APK" >&2
  exit 1
fi

WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
unzip -q -o "$APK" -d "$WORK/apk"

fail=0

echo "== Artifact =="
ls -lh "$APK"
echo "ABIs:"
ls "$WORK/apk/lib" 2>/dev/null || echo "  (no native libs dir)"

echo "== Secret-pattern scan (libapp.so + assets) =="
# Patterns that must never ship in a client binary.
PATTERNS='(BEGIN (RSA |EC )?PRIVATE KEY|ghp_[A-Za-z0-9]{20,}|github_pat_[A-Za-z0-9_]{20,}|sk-[A-Za-z0-9]{20,}|AKIA[0-9A-Z]{16}|xox[baprs]-[A-Za-z0-9-]{10,})'
if grep -r -a -E "$PATTERNS" "$WORK/apk/lib" "$WORK/apk/assets" 2>/dev/null; then
  echo "FAIL: secret-like pattern found in APK" >&2
  fail=1
else
  echo "OK: no secret patterns"
fi

echo "== Staging/localhost URL scan =="
if grep -r -a -E 'https?://(localhost|127\.0\.0\.1|10\.[0-9]+\.[0-9]+\.[0-9]+|192\.168\.[0-9]+\.[0-9]+)' \
    "$WORK/apk/lib" "$WORK/apk/assets" 2>/dev/null; then
  echo "FAIL: staging/localhost URL found in APK" >&2
  fail=1
else
  echo "OK: no staging/localhost URLs"
fi

echo "== Cleartext scan =="
# Extract printable http:// URLs, drop XML namespace identifiers that are
# never fetched (Android/W3C/Adobe schema URIs + ICU unicode.org
# copyright string baked into libraries).
URLS="$(grep -r -a -h -o -E 'http://[A-Za-z0-9.-]+\.[A-Za-z]{2,}[A-Za-z0-9/_.-]*' "$WORK/apk/lib" 2>/dev/null | sort -u || true)"
OFFENDERS="$(printf '%s\n' "$URLS" | grep -v -E '^http://(schemas\.android\.com|www\.w3\.org|ns\.adobe\.com|schemas\.microsoft\.com)(/|$)|^http://www\.unicode\.org/copyright\.html$' | grep -v '^$' || true)"
if [ -n "$OFFENDERS" ]; then
  echo "FAIL: cleartext http URLs found in native code:" >&2
  printf '%s\n' "$OFFENDERS" >&2
  fail=1
else
  echo "OK: no cleartext URLs (schema namespaces excluded)"
fi

if [ "$fail" -ne 0 ]; then
  echo "APK audit FAILED" >&2
  exit 1
fi
echo "APK audit passed."
