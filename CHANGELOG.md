# Changelog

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
