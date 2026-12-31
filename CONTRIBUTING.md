# Contributing

Thanks for helping build the LeadTend app.

## Ground rules
- **Meaningful domain names only (binding law, see AGENTS.md).**
  Files, directories, classes, variables, routes, API fields, test
  names, comments and docs are named for the domain behaviour they
  implement — never for the development sequence (no wave/phase/
  sprint/task numbers in any name). CI enforces this
  (`tool/check_meaningful_names.sh` +
  `test/meaningful_names_guard_test.dart`); the only allowlist is
  history (`CHANGELOG.md`, `docs/audits/meaningful-names/`).
- **Every new file, route and directory documents its purpose** and
  its dependencies (endpoints, permission keys, other bounded
  contexts) in its header/declaration and in the PR description.
- **No secrets, ever** — no keys, tokens, private URLs or server details
  in code, assets, issues or PRs. Anything in a shipped binary is public.
- **No mock/fake data** in the app, demos or screenshots. Honest empty
  states. Test fixtures are labeled and test-only.
- **Backend is the security boundary.** UI gating mirrors
  `/api/v1/permissions/me`; never hardcode identity checks, never call
  internal endpoints from customer features.
- English-only UI strings, matching leadtend.tech.

## Architecture
Feature-first Clean Architecture (see README). Domain code is pure Dart
(no Flutter/Dio/package imports) — enforced by an architecture test.
Riverpod for state, go_router for navigation, hand-written immutable
models. Small const widgets, pure `build()`, central theme tokens
(no hardcoded colors), explicit loading/error/data states.

## Workflow
```bash
bash tool/check_meaningful_names.sh
flutter pub get
flutter analyze
flutter test --exclude-tags golden
dart format lib test integration_test
```
Open a PR from a branch; CI (analyze, tests, Android/iOS/Windows builds,
APK audit) must be green. Attach real-data screenshots for UI changes.

## License
Contributions are Apache-2.0. The LeadTend name/logo are trademarks and
are not licensed; forks must rebrand.
