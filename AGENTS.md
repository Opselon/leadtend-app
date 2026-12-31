# AGENTS.md — LeadTend app: binding rules for every agent and contributor

Read this file before touching code. It is the law for this repo; the
architecture contract is [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md).

## ⛔ NAMING LAW — meaningful domain names only (owner's law)

**No development-sequence names anywhere in the source.** Files,
directories, classes, variables, functions, routes, API fields, test
names, comments and docs must be named for the **domain behaviour**
they implement — never for the order in which the work happened.

Forbidden in every name and comment:

- sequence labels: the words for a development round (in English:
  "wave", "phase", "sprint", "iteration", "milestone") followed by or
  combined with a number, in any casing or separator style;
- task/ticket numbers as names (`task12_page`, `fix123_widget`);
- meaningless placeholders: `temp`, `misc`, `stuff`, `new_thing`,
  `old_thing`, `final2`, `copy_of_x`, versioned duplicates (`x_v2`
  next to `x`) without a domain reason documented in the file header.

Required instead: name the thing by what it does for the user or the
business — e.g. `customer_onboarding_test.dart`,
`b2b_relationship_lifecycle_test.dart`,
`subscription_manage_sheet.dart`. If you cannot name it by its domain,
you do not understand it yet; stop and understand it first.

This is enforced mechanically: `tool/check_meaningful_names.sh` runs
in CI and `test/meaningful_names_guard_test.dart` runs in the test
suite. Both fail on sequence-numbered paths or identifiers. The only
allowlist is history: `CHANGELOG.md` and
`docs/audits/meaningful-names/` (the audit that removed the old
names). Do not extend the allowlist to make a failure go away —
rename the thing.

## Every new file, route and directory documents its purpose

- A new file starts with a short header/doc comment stating **why it
  exists** (the domain purpose) and **what it depends on** (backend
  endpoints, permission keys, other bounded contexts) when that is not
  obvious from its imports.
- A new route documents its path purpose and permission gate where it
  is declared.
- A new directory is justified in the PR description: what domain
  concept it holds and why existing directories do not fit.
- The PR description repeats the purpose + dependencies for every new
  file/route/directory it adds (see the PR template checklist).

## Standing rules

- **No secrets, ever** in code, assets, issues or PRs. Anything in a
  shipped binary is public.
- **No mock/fake data** in the app, demos or screenshots. Honest
  empty/error states. Test fixtures are labelled and test-only.
- **Backend is the security boundary.** UI gating mirrors
  `/api/v1/permissions/me`; never hardcode identity checks, never call
  internal CRM endpoints from customer features.
- English-only UI strings, matching leadtend.tech.
- Feature-first Clean Architecture; domain layers are pure Dart.
  Cross-feature imports go through the feature barrel (documented
  domain-to-domain published language excepted) — enforced by
  `test/architecture_test.dart`.
- Real endpoints only: wire what the backend actually exposes, verify
  permission keys and DTO shapes against the backend contract, and
  render server outcomes verbatim — never invent success.
- Version bumps move in lockstep: `pubspec.yaml`,
  `AppConfig.appVersion` and the `CHANGELOG.md` heading
  (`test/app_version_guard_test.dart` enforces this).
- **Releases: at most one per day** (owner's cadence rule) or on the
  owner's explicit order. Merging code is not a release.

## Verify before claiming done

```bash
bash tool/check_meaningful_names.sh
flutter pub get
dart format lib test integration_test
flutter analyze
flutter test --exclude-tags golden
```

CI must be green (analyze, tests, goldens, Android/iOS/Windows builds,
APK audit). Read every PR review comment and fix or answer each point
with evidence before merging.
