# Feature sources of truth & integrity audit

Production-readiness audit (2026-12-27). Every feature
below was verified against the code in this repo and the backend
contract (`Opselon/leadgen-crm-platform`,
`packages/api-client/openapi.json` at origin/main `bf2885e`), not
against prior audit reports. Priority order: reliability >
completeness > performance > cosmetic.

## API coverage (denominator stated)

Backend OpenAPI: **356 operations** (273 paths). Method+path match
against every datasource call in `lib/`:

- Before this audit: **152/356 used** (142 literal path matches + 8
  contact-points calls built from a target base + 2 proposal-draft
  approve/reject built from a verb interpolation).
- This audit added contact-submissions **5/5**, saved-segments
  **7/7**, sender-profiles **4/4** (all previously 0).
- After this audit: **168/356 used** (158 literal + 10 dynamic).

Unused groups are deliberate or blocked, not forgotten: webhooks
(server-to-server, never called by a client), health probes,
payments/admin/erasure execution, outreach/enrichment/prospecting
engines, MFA enrolment, invoices admin depth, contracts, meetings,
media, templates. Each needs its own permission-scoped change; none is
rendered as a placeholder screen in the app.

App-ahead-of-contract endpoints (called by the app, absent from the
backend OpenAPI above — each degrades to an honest error/empty state
on 404/403, never fake data): customer workspace
`/customer/business|accounting|inventory|marketing|kpis`, support
chat `/customer/support/conversations` + `/support/conversations`,
public articles `/public/articles[/{slug}]` (RSS fallback exists).
These are backend gaps, tracked as issues on the backend repo.

Contract gap found in this audit: `GET /contact-submissions` accepts
`status/search/limit/offset` in the handler
(`ContactTriageQuery`) but the generated OpenAPI declares no query
parameters. The app uses the real handler parameters.

## Per-feature source of truth

| Feature | Source of truth | States verified |
| --- | --- | --- |
| Registration / login / password reset / email verify / invitation | `/auth/register|login|password/*|email/*|invitations/accept`, session cookie in secure storage | loading, validation, server error envelope verbatim, unverified-email path |
| Google sign-in | `/auth/providers` (`google_enabled`), `/auth/google/start?client=app` + `/auth/google/exchange` (ADR 0064) | Native Android/iOS PKCE deep-link flow, MFA second factor reused, stable error guidance; Windows honest website fallback. Never fakes a session. |
| Session lifecycle | `/auth/me|sessions|logout|logout-all|workspace`, 401 anywhere signs out via unauthorized bus | session list/revoke, workspace switch, expiry |
| Profile & privacy | `/customer/profile`, `/auth/identities`, `/legal/consent|marketing-consent` | permission-gated route, linked identities, consent toggles; no documents/addresses/branding endpoint exists — not rendered |
| Workspaces / team / roles | `/workspaces`, `/team`, `/team/invitations`, `/roles`, `/permissions/*` | permission-gated tabs and writes |
| CRM dashboard / analytics | `/dashboard/summary|pipeline`, `/analytics/*`, `/revenue/analytics` | KPI cards render server numbers only; no hardcoded metrics |
| Leads + subresources | `/leads/*` (24 ops), approval-center draft patch | permission-gated sections, approval never sends |
| Directory | `/contacts`, `/accounts`, `*/contact-points` (18 ops) | contact values only with `fields.lead.contact.view` |
| Pipeline | `/opportunities/*`, `/pipeline-stages/*` | virtualized board/list, move with server confirmation |
| Operations | approval-center (8), tasks, pricing admin, audit-logs, ai-engine status | bulk decisions, history, permission tabs |
| Growth | contact-submissions (5), saved-segments (7), sender-profiles (4) | see below |
| Orders / contract / invoice | `/orders/*` (9 ops) | checkout only when provider configured server-side; refund-request, contract accept |
| Billing | `/customer/billing`, `/customer/payments`, `/customer/services`, `/customer/billing/subscriptions/{id}/*` | totals from server; typed payment lifecycle + purchased services; subscription upgrade/plan-change/cancel wired, webhook confirms |
| Bookings | `/customer/bookings/*`, `/public/booking/availability` | slot picker ready; honest state when booking unconfigured server-side; .ics download |
| My Business (accounting/inventory/marketing/KPIs) | app-ahead endpoints above | honest not-available state until backend lands; figures never cached on device |
| Support center | `/public/support/channels`, `/public/contact`, legal docs; chat app-ahead | human vs automation: chat sender role is labelled per message; no ticket category/priority/SLA/attachment/satisfaction endpoint exists — not rendered, backend gap filed |
| Social / communication | sender-profiles (display identity only) + official @leadtendtech links | Explicitly not connected accounts: no platform login, token, inbox or sending. Official-API connection needs platform app review + credentials (blocker documented in UI) |
| Articles / RSS | `/public/articles` with RSS fallback | real capture in tests only; empty/error states |
| Notifications / Activity | derived from orders/invoices/bookings dashboard payload | labelled as activity, not push; no push endpoint exists |
| Services / pricing | `/public/pricing`, `/public/services/{code}/plans` | real catalog; compare uses same payload |
| Settings | local preferences only (theme, onboarding, biometric gate) | no server state claimed |
| Ops record details (0.96.0) | `/customer/ops/{parties,tax-rates,warehouses,variants,segments,content,attributions,custom-fields,pipeline-stages,tags,tasks,notes,orders}/{id}` GET (per-resource `customer.{crm,accounting,inventory,marketing}.view`) | row tap opens fresh single-record detail, never a stale list row; order detail shows lines/fulfilled quantities/server totals; edit starts from the fresh record; no view key = zero fetch, view-only cannot add/edit/delete/transition, refusals verbatim, live-only |
| Platform admin (0.75.0) | `/admin/erasure-requests` (+execute/reject, `data.erasure.admin` + platform admin + step-up), `/admin/dead-letter` (`usage.view` + platform admin), `/admin/usage` (`usage.view` + platform admin, 0.76.0) | each section fetches only with its key; subject ids/reasons live-only, never cached; unavailable dead-letter sources and unmeasured usage dimensions shown unknown, never zero |
| Customer invoice detail + edit (0.79.0) | `/customer/invoices/{id}` GET (`customer.invoices.view`) + PUT (`customer.invoices.manage`), completing list/create/summary/delete already wired | own receivables only, never LeadTend billing and no payment moves; detail/edit start from a fresh single-invoice GET, never a stale list row; full `CustomerInvoiceInput` form (contact link, email, subtotal+tax minor units with server-derived total, issued/due/paid dates, notes, external ref), local validation mirrors backend, refusals verbatim in-dialog; search + load-more over server total; delete confirms naming the invoice; view-only read-only, manage-without-view fetches nothing; figures live-only, never cached |
| Customer ops stock adjustments + audit trail (0.80.0) | `/customer/ops/stock-adjustments` POST (`customer.inventory.manage`) + `/customer/ops/audit-events` GET (`customer.crm.view`) | own warehouse stock only; signed fractional delta, adjustment/count/transfer/allocation (allocation keeps item total), optional variant, reason ≤300, confirm names item/warehouse and discloses linked accounting entry, refusals verbatim, refresh only after server-confirmed quantity; audit trail append-only newest-first with entity-kind filter + load-more over server total; no view key = zero fetch, view-only cannot adjust; figures live-only, never cached |
| Booking host feed token + B2B qualify (0.81.0) | `/bookings/hosts/{id}/feed-token` POST (`bookings.manage` + platform-admin) + `/customer/b2b/relationships/{id}/qualify` POST (`customer.b2b.manage`) | feed URL embeds plaintext token returned once only: confirm discloses old URL dies immediately, show-once non-dismissible dialog, copy only on explicit tap, never cached/logged/persisted, no revoke endpoint (rotate again replaces); qualify recomputes from stored facts only, server formula/factor breakdown shown verbatim, row updates only from server response; no view key = zero fetch on both surfaces, view-only cannot mutate; refusals verbatim |
| B2B relationship lifecycle (0.82.0) | `/customer/b2b/relationships` POST + `/{id}/status` POST + `/{id}/notes` POST (`customer.b2b.manage`), `/{id}/notes` GET (`customer.b2b.view`) | buyer-private relationships completed: create from verified directory suppliers only (duplicate refusal verbatim), any of prospect/qualified/active/blocked/archived from any status recorded in event log, append-only private notes (≤4000 chars, load-more over server total, supplier never sees them); confirm dialogs name the record, refresh only after server confirmation, failed refresh = stale list + manage paused; no view key = zero fetch, view-only cannot mutate; figures live-only, never cached |
| Booking host sync + approval quick decide (0.83.0) | `/bookings/hosts/{id}/sync` POST (`bookings.manage` + platform-admin, no body) + `/approval-queue/{kind}/{id}/approve` + `/reject` POST (`approvals.decide`, optional `review_note`) | sync fetches the external calendar and replaces that provider's busy blocks; `not_configured`/`failed` are HTTP 200 outcomes shown verbatim with provider/detail/busy blocks/last synced, never as success; queue rows quick-decide without opening detail (detail page keeps approval-center), confirm names title+business and discloses approval never sends (`sent: false`), refusals verbatim in-dialog, refresh only after server confirmation, failed refresh = stale rows + decisions paused; no view key = zero fetch, view-only cannot mutate; staff data live-only, never cached |
| Record details + billing-notice dispatch (0.89.0) | `/content/articles/{id}` GET (`content.articles.view`) + `/content/rss/feeds/{id}` GET (`content.rss.view`) + `/proposal-drafts/{id}` GET (`proposals.view` + lead-scope) + `/payments/checkout/notices/dispatch` POST (`payments.manage` + platform-admin + fresh step-up, no body) | Content rows and lead proposal Refresh draft open fresh single-record detail, never a stale list row; dispatch section renders only after the platform-admin checkout ledger loads, confirm explains durable outbox/claim leases, claimed/sent/failed/not_configured/dead shown verbatim with SMTP-unconfigured rows staying queued; no view key = zero fetch/no section, view-only cannot dispatch, approval never sends; figures live-only, never cached |
| Business directory + document download + record details (0.90.0) | `/customer/businesses/{id}/directory` PUT (`customer.b2b.manage` + business owner/admin, no step-up, partial upsert, no own-profile GET) + `/customer/businesses/{id}/documents/{document_id}/download` GET (`customer.businesses.view` member; staff `business.verification.view` platform workspace) + `/customer/accounting/entries/{id}` GET (`customer.accounting.view`) + `/customer/contacts/{id}` GET (`customer.contacts.view`) + `/customer/inventory/items/{id}` GET (`customer.inventory.view`) + `/customer/marketing/campaigns/{id}` GET (`customer.marketing.view`) | Directory dialog starts empty honestly, sends only set fields, response verbatim incl. `business_status`, listing claimed only when public + verified; document bytes go straight to share sheet, never cached/persisted; row taps open fresh single-record detail, never a stale list row; no key = no affordance/zero fetch, refusals verbatim, live-only |
| Pricing item detail + edit (0.88.0) | `/service-prices/{id}` GET (`pricing.view` + platform workspace) + PUT (`pricing.manage` + platform admin) and `/pricing-ranges/{id}` GET (`pricing.view`) + PUT (`pricing.manage`, re-approval, 409 on second active range); both writes fresh step-up | Pricing tab rows open fresh single-record detail, never a stale list row; full-replacement edit prefilled from the GET, provider ids round-trip verbatim, service code immutable/absent for ranges, refusals verbatim in-dialog; no view key = zero fetch, view-only cannot edit, stale refresh pauses editing; figures live-only, never cached |
| Checkout catalog sync + refunds (0.87.0) | `/payments/checkout/catalog-sync` GET (`payments.view`) + POST (`payments.manage`) and `/payments/checkout/refunds` GET (`payments.view`) + POST (`payments.manage`); all platform-admin server-side, writes fresh step-up | Payments Checkout segment: provider sync/checkout state with disabled reason verbatim (Paddle/MoonPay disabled until activated), link counts, latest runs, dry-run/live sync; refund executions latest 100 + execute against paid order with idempotency key, crypto `manual_required`, reconciliation only via webhook; no view key = zero fetch, live-only, refusals verbatim, stale refresh pauses mutations |
| Analysis coverage + customer stats (0.86.0) | `/analysis-coverage` GET (`analysis_coverage.view`) + `/customer/businesses/stats` GET (`customer.businesses.view`) + `/business-verification/businesses/{id}` GET (`business.verification.view`); `/customer/b2b/stats` found already wired via `$_base` concat | AI analysis tab coverage summary: %/counts/buckets/recent failures/token budget live-only; My businesses KPI cards own-data only; verification queue fresh detail dialog; no view key = zero fetch, errors verbatim |
| Observability + developer insights (0.84.0) | `/observability/summary` GET (`observability.view` + platform workspace) + `/developer/docs` GET + `/developer/usage` GET (`developer.view`, window 1..90d) | Operations Observability tab: SLO target, 30d error budget, 1h/6h/24h/30d windows (no-data windows named, never faked 100%), alert history + email/webhook/SMTP/evaluator config state, RED routes/workers/providers, gauges; Profile developer docs verbatim from server catalogs (policies, scopes, events, endpoints, public-API/webhook-signing state) + per-key usage 7/30/90d (prefixes only, zero traffic honest); no view key = zero fetch, staff data live-only never cached |
| Duplicate-review queue (0.78.0) | `/leads/duplicates/reviews` GET (`leads.duplicates.view`), `/leads/duplicates/scan` + `/{id}/dismiss` + `/{id}/merge` POST (`leads.duplicates.manage`, merge + step-up) | both records/score/reasons per pair, precision unknown until decided; human-confirmed merge only, survivor chosen explicitly, loser to trash with provenance; manage-without-view fetches nothing; staff lead data live-only, never cached |
| Discovery budget + cost ledger (0.77.0) | `/discovery/budget` GET (`discovery.view`) + PUT `/{provider}` (`discovery.manage` + step-up), `/discovery/cost-ledger` GET (`discovery.view`); `/discovery/ingest` deliberately unwired (external runner scoped-token endpoint, not a session route) | per-provider caps/usage/estimated cost + ledger entries/per-run rollups live-only, never cached; null cap = uncapped, unpriced cost unknown never $0; manage-without-view fetches nothing, incomplete payload disables edit |
| AI budget (0.76.0) | `/ai/budget` GET (`ai.usage.view`) + PUT (`ai.budgets.manage` + step-up) | caps/usage/guardrails/decisions live-only, never cached; null cap = uncapped, unreported cost unknown never $0; manage-without-view fetches nothing |
| BI & Market (0.22.0) | `/analytics/funnel` for builder; device-only saved views/searches; TAM calculator user inputs | estimates labelled + methodology; competitor/RFQ/quotation/PO/supplier/unified-inbox unavailable, issue #58; no external send without authorization, human/AI labelled |

## Integrity checks run in this audit

- Dead buttons: grep for `onPressed: null`, empty handlers, TODO /
  FIXME / "coming soon" in `lib/` — none (only comments stating the
  no-placeholder rule).
- Fake success: write dialogs close only after server confirmation
  and show the backend error envelope verbatim on failure (directory,
  operations, growth pattern). Success snackbars fire only on `Ok`.
- Hardcoded metrics: KPI/analytics/billing values come from server
  payloads; benchmark fixtures live in `test/` only and are labelled.
- Missing states: every list/detail surface has loading, empty,
  error (with retry), and permission states; routes deep-link to an
  honest forbidden screen naming the missing permission.
- Unhandled errors: providers surface `Failure` immediately
  (`noProviderRetry`); mutations are never blindly retried; only
  idempotent GETs retry with backoff in the API client.
- CI gates: no `continue-on-error` in workflows; the only skipped
  test is the credential-gated auth E2E (`skip: !configured`), which
  is explicit, not silent. Golden tests are tag-pinned to Ubuntu by
  design and run in CI as their own step.
- Performance: growth lists are `SliverList.builder` (virtualized),
  search is debounced 350 ms, tiles are ≥56dp. Existing perf guards
  (PR #51 harness) are untouched and still gate in CI.

## Known blockers (exact)

1. Customer workspace + support chat + public articles endpoints are
   absent from backend OpenAPI (app degrades honestly).
2. Support tickets depth (categories, priority, assignment,
   attachments, SLA, satisfaction): no backend endpoints.
3. Social channel connection (WhatsApp/Instagram/Facebook/X inboxes):
   no backend integration endpoints in contract except
   `GET /integrations/status` (staff, unused); platform app review
   and credentials are prerequisites. Sender profiles are identity
   only by contract.
5. Customer profile depth (addresses, branding, documents,
   verification, API keys): no backend endpoints beyond
   `/customer/profile`.
6. Push notifications: no backend support.
7. Store signing: keystore/Apple/Windows certs via GitHub Secrets.
