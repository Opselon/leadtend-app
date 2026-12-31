## Summary

## New files / routes / directories
<!-- For each one: domain purpose + dependencies (endpoints,
     permission keys, bounded contexts). Write "none" if none. -->

## Verification
- [ ] `flutter analyze` clean
- [ ] `flutter test --exclude-tags golden` green
- [ ] No secrets, no mock/fake data, no internal endpoints in customer code
- [ ] Permission gating respected (UI) and backend remains the security boundary
- [ ] Meaningful domain names only — no wave/phase/sprint/task numbers in names or comments (AGENTS.md naming law)
- [ ] Screenshots attached for UI changes (real data only)
