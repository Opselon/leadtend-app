# Customer workspace & support chat (wave 19)

The customer's own CRM inside the app: business registration/profile,
accounting, inventory, marketing, KPI/health dashboard, online support
chat, and server-driven articles. Thin client only — every figure is
computed by the backend from the signed-in customer's own data; the
app never invents numbers (missing values render "—", real zeros stay
zero). Money is integer minor units plus an ISO currency code.

## Contract (base `https://leadtend.tech`, session cookie)

- Articles: `GET /api/v1/public/articles?limit&offset&category&q`,
  `GET /api/v1/public/articles/{slug}` (sections, key takeaways,
  FAQs, related services, sources). **API first; the RSS feed is a
  fallback only when the API call itself fails.** An API success —
  even an empty list — is the truth and never falls back.
- Business: `GET/PUT /api/v1/customer/business` (profile, social
  links, locations, `completion_percent`, `missing_fields`).
- Accounting: CRUD `/api/v1/customer/accounting/entries`,
  `GET .../accounting/summary` (`{summaries:[...]}` per currency;
  a single-object or `{summary:{...}}` shape is also parsed).
- Inventory: CRUD `/api/v1/customer/inventory/items`,
  `POST/GET .../items/{id}/movements`, `GET .../inventory/summary`.
- Marketing: CRUD `/api/v1/customer/marketing/campaigns`,
  `GET .../marketing/summary` (totals + `by_channel`; `total_*` and
  bare alias field names are both parsed). CPL/conversion/ROI are
  server-computed; null renders "—".
- KPIs: `GET /api/v1/customer/kpis` (revenue/expenses/profit/margin,
  inventory, campaigns, orders, bookings, completion, health score
  with breakdown).
- Support chat: customer `GET/POST /api/v1/customer/support/conversations`,
  `GET/POST .../{id}/messages`, `POST .../{id}/close`; staff
  `GET /api/v1/support/conversations`, `GET/POST .../{id}/messages`,
  `POST .../{id}/status`. The thread polls every 10s while visible
  and foregrounded. No fake typing, presence or auto-replies.

Defensive parsing lives in
`lib/features/customer_workspace/data/models/workspace_models.dart`
and `lib/features/support/data/models/support_chat_models.dart`
(list wrappers `{items|data|results}` or bare lists; single-object
wrappers; documented aliases).

## Permissions & degradation

Keys: `customer.business.view/update`,
`customer.accounting.view/manage`, `customer.inventory.view/manage`,
`customer.marketing.view/manage`, `customer.kpis.view`,
`customer.support.view/manage`, `support.chat.view/manage`.

- Customer workspace sections are visible to signed-in customers
  (discoverable) and degrade honestly: 404 (backend not deployed yet)
  shows "not available yet", 403 shows "no access", network errors
  show the failure with retry. Nothing crashes, nothing is faked.
- The staff support inbox is permission-gated only
  (`support.chat.view`): hidden in navigation, route-guarded, and
  re-checked in the page.
- Accounting, inventory, marketing and chat content are **never
  cached on device**. Articles/business use no new cache either.
- Customers only ever see their own data; the backend scopes every
  row. Customer features never call internal CRM endpoints
  (architecture guard).

## Navigation

"My Business" hub (`/my-business`) + dashboard KPI embed and
shortcuts; bottom navigation is unchanged in size. Support chat at
`/support/chat`, staff inbox at `/support/inbox`. LeadTend socials
(@leadtendtech on Instagram/Facebook/X) are surfaced in Support and
More; the business profile's own social links are tappable.
