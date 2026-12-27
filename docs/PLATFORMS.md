# Platforms — Android / iOS / Windows separation

Native shells are fully separate; Dart code is shared behind
`core/platform` capability interfaces. Brand tokens are shared so the
product looks identical everywhere.

## Shared Dart platform layer

- `lib/core/platform/platform_info.dart` — `PlatformInfo` (web-safe, no
  dart:io) + capability interfaces (`BiometricGate`).
- `lib/platform/shared/` — capability implementations
  (`LocalAuthBiometricGate`: Android BiometricPrompt, iOS Face/Touch ID,
  Windows Hello). Add `lib/platform/{android,ios,windows}/` only when an
  implementation truly diverges; select via DI in `app/di.dart`.
- Feature code never scatters `Platform.*` checks and never imports
  dart:io (architecture test enforces; only core/network may, for
  certificate pinning).

## Android (`android/`)

- Package `tech.leadtend.app`, label LeadTend, FlutterFragmentActivity
  (local_auth), min/target SDK from Flutter defaults.
- Permissions: INTERNET + USE_BIOMETRIC only. `usesCleartextTraffic=false`,
  network security config (system CAs), `allowBackup=false` + data
  extraction rules, explicit `android:exported`.
- Release: R8/minify + shrink resources, obfuscated, split debug info.
  Signing from `android/key.properties` injected by CI from GitHub
  Secrets (`ANDROID_KEYSTORE_BASE64`, `ANDROID_KEY_ALIAS`,
  `ANDROID_KEY_PASSWORD`, `ANDROID_STORE_PASSWORD`); without secrets the
  artifact is debug-signed and must not ship to a store.
- Build: `flutter build apk --release --obfuscate --split-debug-info=...`
  / `flutter build appbundle ...`. CI runs `tool/audit_apk.sh`.

## iOS (`ios/`)

- Bundle `tech.leadtend.app`, display name LeadTend,
  `NSFaceIDUsageDescription` set. Safe-area + swipe-back via Material
  scaffolds; Cupertino touches where platform convention matters.
- CI builds `--release --no-codesign --obfuscate`. Signed IPA/TestFlight
  needs GitHub Secrets (`APPLE_CERTIFICATE_BASE64`,
  `APPLE_CERTIFICATE_PASSWORD`, `APPLE_PROVISIONING_PROFILE_BASE64`,
  `APPLE_TEAM_ID`) + signing workflow (tracked issue) — never fake it.
- Build: `flutter build ios --release --no-codesign`.

## Windows (`windows/`)

- Runner `leadtend_app.exe`, product name LeadTend, sidebar shell,
  keyboard shortcuts/focus traversal/hover states, DPAPI secure storage
  via flutter_secure_storage, Windows Hello via BiometricGate.
- CMake defines `_SILENCE_EXPERIMENTAL_COROUTINE_DEPRECATION_WARNINGS`
  (local_auth_windows vs VS18/MSVC STL1011).
- Signing via GitHub Secrets (`WINDOWS_CERTIFICATE_BASE64`,
  `WINDOWS_CERTIFICATE_PASSWORD`) when available; otherwise unsigned zip,
  labeled as such.
- Build: `flutter build windows --release --obfuscate --split-debug-info=...`.

## Web (`web/`, secondary)

Kept for screenshots/preview; not a store target. Shared code stays
web-safe (no dart:io outside core/network pinning path).

## CI matrix

Independent jobs, least-privilege permissions, concurrency cancel:
analyze+format+tests+architecture+coverage (Ubuntu), Android debug +
release APK + audit, iOS no-codesign (macOS), Windows release.
Release workflow on `v*` tags produces per-platform artifacts, clearly
labeled unsigned until signing secrets exist.
