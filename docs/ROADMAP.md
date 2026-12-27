# Roadmap

Prioritized backlog. Each item is also a GitHub issue; waves pick from the
top. No mock data, no fake screens — a module ships wired to the real API
or not at all.

## P0 — correctness & trust
1. Native Google sign-in via backend deep-link one-time-code exchange
2. Customer work-plan endpoint + richer plan/work-done timeline
3. Store signing (Android keystore, Apple, Windows certs via GitHub Secrets)
   and signed release pipeline + store listings
4. Payment checkout activation once providers are configured server-side
5. Booking availability once configured server-side (in-app slot picker is ready)

## P1 — admin depth
6. Lead subresources read views — done in 0.5.0 (brief, intelligence,
   negotiation + history/events, drafts, proposals, service matches,
   analysis points/jobs, competitors, tags; permission-gated).
   Remaining: safe write actions (approve/edit drafts & proposals,
   assign tags, link competitors) — approval never sends
7. Approval center: detail, history, bulk decisions
8. Orders admin depth (staff filters, status transitions)
9. Team/roles management writes; pricing admin writes
10. AI-engine actions (run/decide) behind permissions

## P2 — customer depth
11. Push notifications (order/booking/payment events) — needs backend support
12. Offline cache for read-only data with honest staleness labels
13. Device/session naming + revoke-all polish
14. Invoices PDF download/share when backend exposes documents

## P3 — quality & platform
15. Golden tests pinned in CI (one platform) + more widget/integration coverage
16. Accessibility audit (screen readers, keyboard-only Windows, contrast)
17. Performance pass (list virtualization audit, image caching, startup)
18. Localization decision (English-only today, matching the website)
19. macOS/Linux desktop targets if demand appears
