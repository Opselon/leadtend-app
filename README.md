# LeadTend App

[![CI](https://github.com/Opselon/leadtend-app/actions/workflows/ci.yml/badge.svg)](https://github.com/Opselon/leadtend-app/actions/workflows/ci.yml)
[![License: Apache-2.0](https://img.shields.io/badge/License-Apache--2.0-emerald.svg)](LICENSE)
[![Flutter](https://img.shields.io/badge/Flutter-3.50-blue.svg)](https://flutter.dev)

Open-source **Android, iOS and Windows** app for [LeadTend](https://leadtend.tech) —
one role-based app for customers **and** the LeadTend team, built with Flutter
and strict SOLID Clean Architecture.

<p>
  <img src="docs/screenshots/explore-mobile.png" width="240" alt="LeadTend public explore home">
  <img src="docs/screenshots/blog-mobile.png" width="240" alt="LeadTend blog with real articles">
  <img src="docs/screenshots/services-mobile.png" width="240" alt="LeadTend public services catalog with real published prices">
  <img src="docs/screenshots/login-mobile.png" width="240" alt="LeadTend sign-in screen">
  <img src="docs/screenshots/support-mobile.png" width="240" alt="LeadTend public support channels and legal documents">
</p>

Screenshots show the real app with real public API data (catalog,
channels, legal versions captured 2026-12-27) or honest empty states —
never invented data. More shots (light theme, desktop, booking,
register, service plans) live in `docs/screenshots/`.

## Download

Pre-built binaries are published on the
[GitHub Releases page](https://github.com/Opselon/leadtend-app/releases)
(Android APK/AAB, Windows zip, unsigned iOS build) with SHA-256
checksums. Pre-1.0 builds may be debug-signed/unsigned until store
signing is configured — each release states its signing status
honestly. Building from source is documented below.

## What it does

**Before sign-in** the app is fully explorable: a first-run welcome
(shown once, reachable again from sign-in/settings), the public
services & pricing catalog with search/group/sort and real plan
tiers, public booking availability (honest state while booking is
not configured), and official support channels + legal documents
exactly as published. The public shell shows only public sections.

**Customers** sign in and see only their own business:

- Dashboard with business/CRM analysis derived from their own orders
  (spend trend, order-status breakdown), plan & work-done timeline
  (orders, agreements, meetings, invoices, payments), upcoming bookings
  and profile completion
- Purchases: order list/search/filter, order detail, agreement
  review + hash-bound acceptance, checkout (honest provider state),
  invoice creation, cancel, refund request
- Billing: invoices, payments, subscriptions, outstanding/paid totals
- Bookings: list, cancel, reschedule from real availability, calendar file
- Services: the real published catalog (search/groups), plan tiers,
  add-ons, customization, draft/submit order creation with server pricing
- Profile editing with validation, support channels and legal documents
  exactly as published by the backend (unavailable channels say so)

**Admin / staff** sign in with the same app and unlock CRM modules strictly
by backend RBAC permissions (`/api/v1/permissions/me`):

- CRM overview (summary KPIs, pipeline board, status/segment/country charts)
- Leads: server search + status filters, lead detail, pipeline moves,
  contact actions, analysis points, activity timeline + notes, plus
  permission-gated subresources (brief, intelligence, negotiation,
  drafts, proposals, service matches, competitors, tags) with safe
  write actions — approve/reject/edit drafts & proposals (approval
  never sends), tag assign/remove, competitor link/unlink with
  evidence, negotiation updates, run/rerun analysis
- Analytics: executive summary, coverage, funnel, revenue (permission-gated)
- Operations: approval queue (approve/reject — approval never sends),
  tasks (create/complete), admin bookings, invoices, team, pricing view,
  AI-engine status, audit logs
- Workspace switching for staff

Navigation, routes and actions render only when the session actually holds
the permission. Deep links without permission land on an honest 403 screen.
The backend (RBAC + row-level security + rate limits + audit logs) is the
security boundary; the app never hardcodes identity checks.

## Security model (read this)

The proprietary LeadTend core — discovery/harvesting, enrichment, AI
analysis, matching, pricing logic, database — stays **100% server-side**.
This app is a thin client containing only UI and public API-contract usage.
Reverse-engineering it yields nothing beyond what the public website
already exposes. There are **no secrets in the app or this repo, ever**:
anything embedded in a shipped binary is extractable. GitHub Secrets are
used only for CI/release signing. Full model:
[docs/SECURITY-ARCHITECTURE.md](docs/SECURITY-ARCHITECTURE.md).

- Session cookie in platform secure storage (Keychain / Keystore / DPAPI),
  never a plaintext file; auto sign-out on 401; optional biometric app lock
- HTTPS only; Android cleartext disabled + network security config,
  `allowBackup=false`, minimal permissions, explicit `android:exported`
- Obfuscated release builds (`--obfuscate --split-debug-info`), R8/minify,
  CI APK audit for secret patterns / staging URLs / cleartext
- No analytics or crash SDKs phoning home; no mock/fake data anywhere

## Architecture

Feature-first Clean Architecture. Every feature has the same shape;
dependencies point inward only, and the domain layer is pure Dart
(enforced by `test/architecture_test.dart` in CI).

```
lib/
  main.dart  bootstrap.dart        composition root
  app/                             app widget, router + guards, shell, DI
  core/
    config/  network/  storage/    env, Dio client + secure cookie store
    permissions/                   capability gate (RBAC-driven UI)
    design_system/                 graphite/emerald theme, widgets, charts
    domain/  errors/  utils/       Result/Failure, JSON records, formatting
  features/
    auth/ dashboard/ orders/ billing/ bookings/ services/
    profile/ support/ settings/
    crm_dashboard/ crm_leads/ crm_analytics/ crm_operations/
      data/{datasources,models,repositories}
      domain/{entities,repositories,usecases}   pure Dart, zero Flutter imports
      presentation/{pages,widgets,controllers} Riverpod + go_router
```

State management is Riverpod everywhere; routing is declarative `go_router`
with auth/permission guards; models are hand-written immutable classes.
Adaptive shell: bottom navigation on phone, navigation rail on tablet,
sidebar on Windows/desktop. Dark graphite/emerald theme matching
leadtend.tech, plus a light theme.

## Getting started

Prerequisites: Flutter stable (3.50.x) with Android Studio / Xcode /
Visual Studio workloads for your target platform.

```bash
git clone https://github.com/Opselon/leadtend-app.git
cd leadtend-app
flutter pub get
flutter run                 # connected device/emulator
flutter run -d windows      # Windows desktop
```

The app talks to `https://leadtend.tech` by default. Self-hosters can point
it at their own LeadTend backend:

```bash
flutter run --dart-define=LEADTEND_API_BASE_URL=https://your-backend.example
```

Optional opt-in certificate pinning (see the security doc for trade-offs):

```bash
flutter run --dart-define=LEADTEND_CERT_SHA256=<base64-sha256-of-cert-der>
```

## Backend contract

Base URL `https://leadtend.tech`, session-cookie auth (`session`, HttpOnly).
Customer endpoints: `/auth/*`, `/permissions/me`, `/customer/profile`,
`/customer/billing`, `/customer/bookings`, `/orders`, `/public/pricing`,
`/public/services/{code}/plans`, `/public/support/channels`,
`/public/legal/documents`, `/public/booking/availability`.
Staff endpoints (permission-gated server-side): `/dashboard/*`, `/leads*`,
`/analytics/*`, `/revenue/analytics`, `/approval-queue`, `/tasks`, `/team`,
`/bookings`, `/invoices`, `/service-prices`, `/ai-engine/status`,
`/audit-logs`, `/workspaces`. Errors use the `{error:{code,message}}`
envelope and are surfaced honestly (401/403/429 included).

Known backend gaps are tracked as issues, notably native Google sign-in
(needs a deep-link one-time-code exchange; the app explains this instead
of faking it) and a dedicated customer work-plan endpoint.

## Tests

```bash
flutter analyze
flutter test --exclude-tags golden     # unit + widget + architecture
flutter test --tags golden             # golden screenshots (local)
```

## Contributing

Architecture contract: [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) · Platforms: [docs/PLATFORMS.md](docs/PLATFORMS.md).
See [CONTRIBUTING.md](CONTRIBUTING.md). Security reports:
[SECURITY.md](SECURITY.md). Roadmap: [docs/ROADMAP.md](docs/ROADMAP.md).

## License

Apache-2.0 — see [LICENSE](LICENSE) and [NOTICE](NOTICE). The LeadTend
name and logo are trademarks and are **not** granted by the license;
forks must rebrand.
