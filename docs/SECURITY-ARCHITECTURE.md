# Security Architecture

## Thin client, proprietary core

The LeadTend core — lead discovery/harvesting, enrichment, AI analysis
prompts and pipeline, matching, pricing logic and the database — lives
entirely on the server in a private repository. This public app contains
only presentation code and usage of the public API contract. Anyone can
decompile it and will find nothing beyond what the public website already
exposes. That is the design: **capability is granted by the server per
session, never by the client.**

## No secrets in the client — ever

Anything embedded in a shipped binary (APK/IPA/EXE) is extractable with
`strings` in minutes. Therefore:

- No API keys, admin tokens, signing keys or private URLs in code, assets,
  or this repository. CI greps the built APK for secret patterns, staging
  and localhost URLs and cleartext endpoints (`tool/audit_apk.sh`) and
  fails the build on a hit. An architecture test does the same for source.
- GitHub Secrets are used **only** for CI/release signing, injected at
  build time and never committed:
  - Android: `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEY_ALIAS`,
    `ANDROID_KEY_PASSWORD`, `ANDROID_STORE_PASSWORD`
  - Apple: `APPLE_CERTIFICATE_BASE64`, `APPLE_CERTIFICATE_PASSWORD`,
    `APPLE_PROVISIONING_PROFILE_BASE64`, `APPLE_TEAM_ID`
  - Windows: `WINDOWS_CERTIFICATE_BASE64`, `WINDOWS_CERTIFICATE_PASSWORD`
- Without signing secrets, CI artifacts are unsigned/debug-signed and
  labeled as such; they must not be shipped to a store.

## Authentication & session

- Session-cookie auth against the LeadTend backend (HttpOnly `session`
  cookie). The app persists cookies only in platform secure storage
  (iOS Keychain, Android Keystore-backed encrypted storage, Windows DPAPI
  via `flutter_secure_storage`) — never a plaintext file.
- Any `401` clears the stored session and returns to sign-in. Credentials
  are never logged; verbose network logging is absent in release builds.
- Optional biometric app lock (device biometrics/PIN) on top of the
  session. It is a local convenience gate, not an authentication factor.
- Native Google sign-in (Android/iOS) uses the backend deep-link
  one-time-code exchange (ADR 0064) with PKCE S256: the verifier is
  persisted only in secure storage with a 10-minute expiry, the start
  URL opens in the system browser (never an in-app webview), and the
  `tech.leadtend.app://auth` callback is honored only while a flow
  this app started is pending. Windows keeps the honest website
  fallback instead of starting a flow that cannot return.

## Authorization

- After login the app fetches `/api/v1/auth/me` and
  `/api/v1/permissions/me` and renders navigation, routes and actions
  only for held permissions. Deep links without permission show a 403
  screen. This is UX gating only.
- The real boundary is server-side: RBAC, row-level security, rate
  limits and audit logs. Customer sessions cannot reach internal lead
  data, other customers' records, pricing admin or team data — enforced
  by the backend, verified in its code (orders are workspace+client
  scoped for customers).
- The app surfaces 401/403/429 honestly and never blindly retries
  mutations. Approval actions never send outreach; sending is a separate
  server-controlled step.

## Transport & platform hardening

- HTTPS only. Android: `usesCleartextTraffic=false`, network security
  config (system CAs, no cleartext), minimal permissions (INTERNET,
  USE_BIOMETRIC), explicit `android:exported`, `allowBackup=false` plus
  data-extraction rules excluding session data from backup/transfer.
- Certificate pinning is **opt-in** via
  `--dart-define=LEADTEND_CERT_SHA256=<base64 SHA-256 of cert DER>`.
  Pinning by default would brick self-hosters and break on certificate
  rotation; operators who control the backend can enable it knowingly.
- Release builds use `--obfuscate --split-debug-info` (symbols kept as CI
  artifacts, not committed), R8/minify + resource shrinking on Android,
  no debug banners, no third-party analytics/crash SDKs.

## Repository hygiene

Secret scanning + push protection, Dependabot, CODEOWNERS, branch
protection requiring CI, private vulnerability reporting (SECURITY.md).

## Backend follow-ups (tracked as issues)

- Customer work-plan / progress endpoint (timeline is derived today)
- Device/session naming for the sessions list
- Payment provider activation (checkout shows honest disabled state)
- Booking availability configuration (app shows honest state)
