# Changelog

## 0.5.0 — Lead subresources read views (staff CRM)

- Lead detail now shows permission-gated read views for every lead
  subresource the real backend exposes: brief & next best action,
  intelligence profile, negotiation state + stage history + events,
  message drafts, proposal drafts (content, service lines, pricing),
  deterministic service matches with evidence reasons, analysis points
  grouped by kind, analysis jobs, competitors/similar businesses, tags.
- Each section renders (and fetches) only when the session holds the
  exact backend permission (`intelligence.view`, `negotiation.view`,
  `ai.drafts.view`, `proposals.view`, `service_matches.view`,
  `fields.lead.ai.view`, `ai.analysis.view`, `competitors.view`,
  `tags.view`); customers see none of it. Honest loading/empty/error
  states with retry; pull-to-refresh covers all sections. Approval
  never sends — drafts are read-only here.
- Missing intelligence profile / not-started negotiation (server 404)
  render as honest empty states, not errors.

## 0.4.0 — Approval center depth + authenticated E2E proof

- Approval center (staff, permission-gated): queue grouped/filterable by
  kind with aging and search over loaded drafts, item detail with lead
  context and append-only history timeline, approve/reject with
  confirmation (approving never sends anything), guardrail-checked draft
  editing (server errors surfaced honestly), bulk approve/reject with
  per-item results. View-only roles see no decision actions.
- Authenticated E2E proven against a local backend with an isolated
  throwaway database (never production): customer session is own-data
  only with no CRM permissions and 403 on staff endpoints, staff/owner
  session unlocks CRM by permission, logout ends the session (401).
  Rerunnable via `tool/e2e_local_backend.sh`; app-level counterpart in
  `integration_test/auth_e2e_test.dart`; evidence in `docs/E2E.md`.
- CI actions updated: checkout v7, setup-java v6, upload-artifact v7.

## 0.3.0 — Public explore: blog, news, updates + logged-in story

- Public home/Explore without login (hero, quick actions, featured real
  services, latest blog articles, updates strip); signed-out navigation
  is now Explore / Services / Blog / Updates / More and entry lands on
  Explore instead of a login wall.
- Blog from the real leadtend.tech RSS feed (search, category filter,
  article reader with progress, related articles, bookmark/share, full
  text opens on the website — the feed carries summaries only).
- News & updates: What's New for this version, latest blog news, app
  releases and public roadmap from the GitHub public API (honest empty
  states when nothing is published yet).
- Pricing explorer, plan compare side-by-side, How It Works, Industries
  from real catalog groups, FAQ/help center, About, live service-status
  check against public endpoints, global public search with recent
  searches, local bookmarks (services + articles), native share.
- Settings: accessibility text size, notifications primer (push not
  enabled yet, honest), open-source licenses.
- Logged in: My Services (own orders + subscriptions with status,
  renewal dates, contract state), Activity center derived from own
  records, dashboard outstanding-balance alert, quick actions and
  recommendations labelled by reason.
- Tests: 51 -> 59; golden screenshots expanded with explore/blog/
  updates/more (real catalog + verbatim RSS capture).

## 0.2.0 — Public UI/UX flagship

- First-run welcome/onboarding with real value proposition (no invented
  stats or testimonials), persisted `onboardingSeen` preference so
  returning users skip it; reachable again from sign-in and settings.
- Public shell: signed-out visitors get Services / Book / Support only,
  with sign-in/create-account actions in the sidebar/rail; desktop
  Ctrl/Cmd+1..9 destination shortcuts.
- Login/register/forgot/reset/verify polish: shared auth scaffold
  (card on wide screens), validation after first submit then inline,
  autofill groups, password visibility + strength meter, human-readable
  error mapping, honest Google web-only state with upfront caption.
- Public catalog: sort (featured/name/price), group counts, result
  count, clear-filters empty state, shimmer skeleton grid, staggered
  entrance; service detail hides the order form for visitors and shows
  sign-in/create-account paths, honest no-plans state.
- Public booking page (`/book`): designed honest not-configured state
  routing to support/services; real slots listed when configured.
- Support/legal: available channels first with unavailable grouped
  honestly, pull-to-refresh, legal reader with heading/bullet
  typography and verbatim version chips.
- Design system: motion tokens + reduced-motion support, page
  transitions, spacing/radius tokens, shimmer skeletons, richer empty
  states, notice banners, password strength meter, typography scale,
  48dp targets, focus/hover tokens, light + dark.
- Tests: 38 → 51 (public screens, domain rules, shell destinations);
  golden screenshots expanded to 11 public screens (dark/light,
  mobile/desktop) using a dated capture of the real public API.
- Fixes found by the screenshot defect hunt: button/AppBar label
  styles falling back to the Ahem block font, sidebar section header
  repeating per destination, version chips mangling `2026-12-26.3`,
  skeleton list unbounded height inside cards, settings load race
  undoing the welcome dismissal.

## 0.1.0

- Initial release: role-based customer + CRM app, Clean Architecture
  with architecture-test guards, Android/iOS/Windows CI.
