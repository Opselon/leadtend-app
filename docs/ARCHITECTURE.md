# Architecture — Clean Architecture + DDD, modular, platform-separated

This is the binding architecture contract for every change. Violations fail
CI via `test/architecture_test.dart` — they are not conventions.

## Layers and dependency rule

```mermaid
flowchart TD
  subgraph Presentation
    Pages[Pages / Widgets] --> Controllers[Riverpod controllers]
  end
  subgraph Application
    UseCases[Use-cases: commands & queries]
  end
  subgraph Domain
    Entities[Entities / Aggregates / Value Objects]
    Ports[Repository ports - interfaces]
  end
  subgraph Data
    Impl[Repository implementations] --> DTO[DTOs + anti-corruption mappers]
    Impl --> DS[Remote data sources]
  end
  Controllers --> UseCases
  UseCases --> Ports
  UseCases --> Entities
  Impl -. implements .-> Ports
  DS --> ApiClient[core/network ApiClient]
  App[app/ composition root: DI + router + shell] --> Presentation
  App --> Data
```

Dependencies point inward only. Domain is pure Dart. The composition root
(`lib/app/di.dart`) is the only place that knows concrete implementations.

## Folder structure (final)

```
lib/
  main.dart  bootstrap.dart
  app/            shell, router+guards, theme wiring, DI composition root
  core/
    config/       env / dart-define configuration          (barrel)
    design_system/ tokens, ThemeData light+dark, components, charts
    domain/       shared value objects (Money, EmailAddress, EntityId),
                  JsonRecord/Page tolerant-parsing primitives
    errors/       sealed Result/Failure hierarchy
    network/      single Dio ApiClient (cookie session, envelope mapping,
                  timeouts, GET-only retry, opt-in cert pinning)
    permissions/  Capability gate from /permissions/me
    platform/     PlatformInfo + capability interfaces (BiometricGate…)
    storage/      secure cookie storage (Keychain/Keystore/DPAPI)
    cache/        offline read cache port (domain) + SharedPreferences
                  implementation (data); honest staleness (issue #14)
    utils/        formatting
  features/<context>/            bounded context, one barrel <context>.dart
    data/{datasources,models,repositories}
    domain/{entities,repositories,usecases}
    presentation/{pages,widgets,controllers}
  platform/shared/ capability implementations (local_auth gate…)
android/  ios/  windows/  web/   separate native shells (docs/PLATFORMS.md)
test/ mirrors lib/ + architecture_test.dart; integration_test/ with fakes
```

## Bounded contexts (DDD, pragmatic)

Each feature is a bounded context with its own ubiquitous language from the
real LeadTend API. No god model: the same word in two contexts may be two
models, mapped explicitly at the boundary (DTO → entity anti-corruption
mappers in `data/models`). Trivial CRUD gets no ceremony; invariants live
where consistency matters.

| Context | Aggregate / key entities | Invariants |
|---|---|---|
| auth | Session (user, workspace, role, capabilities) | Capabilities come only from `/permissions/me`; 401 ⇒ signed out; no identity hardcoding |
| dashboard | CustomerDashboard, WorkMilestone | Derived only from own records; empty is honest, never invented |
| orders | Order (aggregate root), CheckoutInfo | Server pricing only; contract acceptance hash-bound; cancel only unpaid; refund only paid; status transitions server-enforced |
| billing | Invoice/Payment/Subscription records | Totals derive from records; Money is minor-units, never double |
| bookings | Booking, BookingAvailability | Cancel/reschedule only upcoming; slots only from real availability |
| services | ServiceOffering, Tier, Addon, CustomizationField | Catalog is published data; order creation server-priced |
| profile | CustomerProfile, ProfileInput | Validation rules in domain; completion from backend |
| support | SupportChannels, LegalDocument | Unavailable channel = null, shown honestly; legal text verbatim |
| settings | AppSettings | Non-sensitive prefs only; secrets never in shared_preferences |
| crm_dashboard | CrmSummary, PipelineColumn | Staff-only via `dashboard.view` |
| crm_leads | Lead (aggregate root), LeadActivity | Pipeline transitions legal-only (forward + lost; won terminal except follow_up); do-not-contact hides contact actions |
| crm_analytics | ExecutiveSummary, Coverage, FunnelRow | Read-only; revenue only with `revenue.view` |
| crm_operations | ApprovalItem, CrmTask | Approval never sends; tasks complete only with permission |

Value objects: `Money` (minor units + currency), `EmailAddress`,
`EntityId` in `core/domain/value_objects.dart` — immutable, equality by
value, validation inside, `tryParse` returns null instead of throwing
across layers. Entities are immutable; DTOs are separate from entities
with tolerant parsing (unknown fields ignored, missing optional fields
never crash, missing values are null — never invented).

Domain events are used only where a real reaction exists: session expired
(401 → sign-out via unauthorized bus), permission change (session restore
re-drives router guards + gated UI). No event bus ceremony.

## Application layer rules

- Repository **port** (interface) in `domain/repositories`, implementation
  in `data/repositories`, DTO mapping in `data/models`, HTTP in
  `data/datasources` (endpoint paths only).
- Use-cases are single-responsibility where business logic exists
  (analytics derivation, dashboard timeline, credential rules, pipeline
  transitions). Trivial reads go controller → repository port directly;
  pass-through use-case ceremony is banned.
- Sealed `Result<T>` / `Failure` everywhere; no exceptions cross layers.
  Presentation renders `AsyncValue` loading/error/data explicitly.

## Module boundaries (enforced)

1. Domain imports no Flutter/Dio/Riverpod/data/presentation.
2. Presentation never imports data; providers are wired in `app/di.dart`.
3. Cross-feature imports use the feature barrel `<context>.dart` only.
   Documented exception: domain-to-domain / data-to-domain published
   language (entities, ports, use-cases of another context).
4. Feature dependency graph is acyclic (dashboard → orders/billing/
   bookings/profile/auth; crm_operations → bookings/auth; services →
   orders/auth; settings/profile/crm_* → auth; auth → nothing).
5. Every feature and core module has a barrel export.
6. No hardcoded colors in feature widgets — design-system tokens only.
7. `dart:io` confined to `core/network`; platform checks via
   `core/platform` PlatformInfo; capabilities behind interfaces
   (`BiometricGate`) with implementations in `lib/platform/`.
8. Customer features never reference internal CRM endpoints.
9. No embedded secrets or staging URLs.

Modularity is by boundaries first. Extraction of a module to a path
package must be mechanical (barrel = public API, no internals leaked);
do not split into a melos multi-package repo until a module earns it and
CI stays green and simple.

## State, routing, network

- Riverpod only; providers scoped per feature; no global mutable state.
  Session + capabilities are the single source of truth driving
  go_router redirects and permission-gated navigation/actions.
- One Dio client: secure-storage cookie session, error-envelope →
  `Failure` mapping, timeouts (20/30/20s), retry only idempotent GETs
  (network/5xx, backoff, max 3), mutations never blindly retried,
  no verbose logs in release, opt-in certificate pinning.
- Design system in `core/design_system`: graphite/emerald tokens,
  light+dark ThemeData, cards/chips/KPI/empty/error/loading/skeleton,
  CustomPainter charts. Adaptive shell: bottom nav (phone), rail
  (tablet), sidebar (Windows/desktop); keyboard/focus/hover on desktop,
  safe-area/swipe-back on iOS, predictive back on Android.

## How to add a feature

1. Create `lib/features/<context>/{data/{datasources,models,repositories},
   domain/{entities,repositories,usecases},presentation/{pages,widgets,controllers}}`.
2. Domain first: entities/value objects with invariants, repository port.
3. Data: datasource (paths only), DTO mappers (tolerant), impl returning
   `Result`. Never call internal endpoints from a customer context.
4. Presentation: Riverpod controller + page with loading/empty/error/retry,
   permission-gated actions, design-system components only.
5. Barrel `<context>.dart`; wire provider in `app/di.dart`; route + guard
   in `app/router.dart`; destination in `app/shell.dart` gated by permission.
6. Tests: domain logic, model parsing, widget flow with fake repository.
   `flutter analyze && flutter test --exclude-tags golden` green.

## ADRs

- **ADR-1 Riverpod**: one state solution, compile-safe DI + AsyncValue.
- **ADR-2 go_router**: declarative routing, redirect guards from session.
- **ADR-3 Dio**: interceptors/timeouts/cancel; single client in core.
- **ADR-4 Cookie auth**: backend HttpOnly session cookie, persisted only
  in platform secure storage; native no-Origin passes CSRF middleware.
- **ADR-5 Thin client**: proprietary core stays server-side; app contains
  UI + public API contract only (docs/SECURITY-ARCHITECTURE.md).
- **ADR-6 No secrets in client**: anything shipped is extractable;
  GitHub Secrets only for CI signing; CI APK audit enforces it.
- **ADR-7 Hand-written immutable models**: no codegen; tolerant JSON via
  JsonRecord; pubspec.lock committed.
- **ADR-8 Modular monolith**: barrels + architecture test now, packages
  only when earned.
- **ADR-9 Dependabot majors**: riverpod 3.x, Gradle 9.x, AGP 9.x,
  Kotlin 2.5+ are evaluated in dedicated changes with full CI, never
  merged blindly.

- **ADR-10 Offline cache**: network-first reads with labelled stale
  fallback for non-sensitive read models only (public catalog/plans in
  guest scope; own orders/billing/bookings per account, allowlist-
  projected). Credentials, staff CRM data, contract/checkout and
  profile are never cached; 401/403 and logout/switch wipe account
  entries. `Cached<T>` carries provenance to the UI so stale data can
  never render as live.
