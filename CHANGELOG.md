# Changelog

## 0.122.0 — Desktop keyboard navigation and visible focus

- Keyboard audit denominator (grep over 475 Dart files): 861
  buttons, 326 text fields, 201 dialog/sheet/menu surfaces, 172
  list tiles, 145 chips/tabs/segmented controls, 121 icon buttons,
  20 dropdowns, 13 tappable cards, 8 switches/checkboxes/sliders
  and the navigation shell. New keyboard navigation tests probe
  every class: Tab/Shift-Tab reachability, Enter/Space activation,
  arrow keys on segmented controls, sliders, tab bars, menus and
  dropdowns, Esc dismissal with focus trap and restoration for
  dialogs, sheets and menus, and Ctrl/Cmd+1..9 destination
  shortcuts coexisting with text entry.
- Visible focus was the real defect: the focus wash measured only
  1.22:1 against surfaces and filled/text/icon/segmented buttons
  resolved no focused outline at all. The wash is stronger and
  every button class now resolves a solid focused outline of at
  least 3:1 (WCAG 1.4.11 / 2.4.7) in light and dark themes.
- The desktop shell gains a skip-to-content link: first Tab stop,
  visible only while focused, moving focus into the page past the
  sidebar/rail destinations. Shell focus is anchored on mount so
  the first Tab reaches it and destination shortcuts work before
  any click.
- Search fields clear on Esc (keeping focus); Esc with an empty
  search still dismisses a surrounding dialog or sheet. Approval
  single-key shortcuts (A/R/E) no longer fire while typing in a
  text field.

## 0.121.0 — Dependency and platform template refresh

- Dependency audit denominator: all 14 direct and 3 dev
  dependencies already at their latest resolvable versions
  (`flutter pub outdated`: direct/dev up-to-date, 0 open
  Dependabot alerts). Of 5 outdated transitive packages, the
  2 safely upgradable ones were upgraded in the lockfile:
  android_file_picker 2.4.1 to 2.4.2 and
  file_picker_platform_interface 4.5.0 to 4.6.0. The other 3
  (cross_file, material_color_utilities, test_api) are pinned
  by the Flutter SDK / parent constraints and cannot move
  until those move.
- Platform files rechecked against a fresh Flutter 3.50.4
  template: Android toolchain is already ahead of the template
  (AGP 9.5.3, Kotlin 2.5.0, Gradle 9.9.4) and was left alone;
  the iOS deployment target was raised from 14.0 to the
  template floor of 15.0; the Windows runner gained the
  template's CWE-126 bounded-length UTF-16 conversion
  (`wcsnlen` with `UNICODE_STRING_MAX_CHARS`) instead of an
  unbounded `wcslen` cast. The Dart SDK constraint now matches
  the pinned toolchain (`^3.14.0`).
- New platform template guard test pins the iOS floor, the
  Windows bounded conversion and the minimal Android manifest
  (INTERNET + USE_BIOMETRIC only, cleartext off) so platform
  files cannot drift behind the template unnoticed again.

## 0.120.0 — Dialogs rechecked at real phone height

- Accessibility re-probe at realistic viewport height: of the
  23 large-text probe files in `test/a11y/`, 17 used inflated
  viewport heights (1200–40000dp) that hid vertical overflow;
  all 17 now run at 360x800dp phone height (1280x800dp desktop,
  1.3x/2.0x text, light and dark, tap/labeled guidelines), with
  below-fold openers scrolled to through a shared
  phone-height reveal helper. The other 6 files already used
  realistic heights. 2291 checks across the converted files,
  each surface opened through its real production control and
  proven by a content marker, fixture repositories only.
- Defects found and fixed, text never clamped: rotate/step-up
  API-key and webhook dialogs, B2B supplier status dialogs,
  bulk approve/reject/report dialogs, the booking calendar
  sync result dialog and the new-task dialog overflowed at
  2.0x on phone height — they now scroll. The shared empty
  state overflowed in short viewports at large text — it now
  scrolls. The accounting entry row squeezed its title to
  about 20dp on a 360dp phone (amount + edit + delete in the
  trailing row) — it now uses the column layout of the
  inventory tile, with Edit/Delete actions below.

## 0.119.0 — Lead record dialogs at large text

- Accessibility probe completed for the remaining lead record
  dialog class: delete-lead, remove-tag, unlink-competitor and
  rerun-analysis confirms, the link-competitor evidence step,
  contact-point actions menu plus add/edit/delete, media
  reference add/delete, analysis job detail, intelligence
  profile editor, analysis point add/delete, share-link rotate
  options, negotiation event/assist/simulation forms and their
  result dialogs, proposal draft view and printable proposal,
  plus the new-lead form, possible-duplicates queue with its
  dismiss/merge/step-up dialogs, and the CSV import dialog and
  its confirm step. Denominator by grep for dialog/sheet/menu
  openers over `lib/` (217 call sites; 37 in `crm_leads`),
  excluding the lead surfaces already probed by the staff
  dialogs and staff operations dialog files — 30 surfaces, 180
  checks (360dp at 1.3x/2.0x light and dark, 1280dp at 2.0x
  dark, tap-target and labeled-target guidelines), each opened
  through its real production control and proven by a content
  marker. All clean, no production change needed for this
  class.

## 0.118.0 — Staff messaging, records and operations dialogs at large text

- Accessibility probe extended to the staff messaging/records
  dialog class: sender profile detail/delete, email template
  details/create/edit/delete, email domain check
  record/edit/delete, communication template details/create,
  completeness custom-field and saved-view create/edit/detail,
  custom-field values, library tag detail/edit/delete and
  media asset, and discovery budget edit — plus the two
  private step-up proof dialogs in that class. Denominator by
  grep for dialog/sheet/menu openers over `lib/` (225 call
  sites; 22 in this class), excluding surfaces already probed
  by earlier dialog files — 24 surfaces, 144 checks (360dp at
  1.3x/2.0x light and dark, 1280dp at 2.0x dark, tap-target
  and labeled-target guidelines), each opened through its real
  production control and proven by a content marker. All
  clean, no production change needed for this class.
- Probe continued into the remaining staff operations dialog
  class (33 opener sites in `crm_operations`, excluding the
  surfaces already probed by the staff operations/detail
  dialog files): approval proposal/message edit, new task,
  record message, mail step-up, new meeting with its date and
  time pickers, platform erasure create/execute/reject,
  pricing-item edit forms and step-ups, checkout step-up, and
  pricing/team action menus — 20 surfaces, 120 checks, same
  matrix and marker proof.
- Defect fixed in the shared date picker: on a 360dp phone
  the Material date-picker day cells measured 43.4dp wide,
  below the 48dp tap-target minimum. A shared accessible
  date-picker wrapper now widens the dialog to full screen
  width on narrow screens so cells reach exactly 48dp (wider
  screens unchanged, text never clamped), adopted at all 9
  date-picker call sites.

## 0.117.0 — Staff acquisition dialogs at large text

- Accessibility probe extended to the staff acquisition dialog
  class: directory, growth, enrichment, enrichment-jobs,
  outreach, AI, prospecting and pipeline list-page dialogs and
  menus. Denominator by grep for dialog/sheet/menu openers over
  `lib/` (225 call sites), excluding the classes already probed
  by the earlier dialog files (account/settings, customer,
  profile/identity, public/guest, My Business,
  business/content/BI, staff detail-page and staff operations
  dialogs) — 28 surfaces, 168 checks (360dp at 1.3x/2.0x light
  and dark, 1280dp at 2.0x dark, tap-target and labeled-target
  guidelines), each opened through its real production control
  and proven by a content marker.
- Defect fixed in the edit-AI-budget dialog: the max-fallback-
  attempts dropdown was not expanded, so its long
  unknown-value hint overflowed the dialog by 60px at 1.3x
  text and 184px at 2.0x on a narrow phone. The dropdown now
  expands like its sibling form fields; text is never clamped.
- Defect fixed in the pipeline stage detail dialog: its
  content was a bare DetailRows, whose LayoutBuilder cannot
  answer the dialog's intrinsic-width query, so the dialog
  failed layout instead of rendering. The content now sits in
  a bounded scrollable box like the other detail dialogs.

## 0.116.0 — Business, content and BI dialogs at large text

- Accessibility probe extended to the remaining unprobed dialog
  class: the registered-business dialogs, the content-admin
  dialogs and the BI dashboard/report/KPI dialogs. Denominator
  by grep for dialog call sites over
  `lib/features/content_business` and `lib/features/crm_bi`
  (8 + 8 + 7 = 23 call sites), deduplicated to 24 surfaces
  (prefilled edit forms counted separately from their create
  variants; the shared record-detail dialog counted once) —
  144 checks (360dp at 1.3x/2.0x light and dark, 1280dp at
  2.0x dark, tap-target and labeled-target guidelines), each
  opened through its real production control and proven by a
  content marker.
- Defect fixed in the RSS feed form: it was the only form
  dialog in its class whose content was a fixed column instead
  of a scroll view, so it overflowed the dialog by 18px at 2.0x
  text on a narrow phone. The content now scrolls like every
  sibling form dialog; text is never clamped.

## 0.115.0 — My Business dialogs, sheets and menus at large text

- Accessibility probe extended to every dialog, sheet and menu
  inside the My Business pages. Denominator by grep over
  `lib/features/customer_workspace` and
  `lib/features/b2b_commerce` for dialog/sheet/menu call sites,
  deduplicated to distinct surfaces: 41 surfaces (accounting,
  inventory and marketing editors and detail/delete dialogs;
  contact and invoice dialogs; document, trade order and ops
  record dialogs and action menus; the stock adjustment
  confirm; and the B2B supplier, RFQ, purchase order, directory
  and action dialogs), none probed before — 246 checks (360dp
  at 1.3x/2.0x light and dark, 1280dp at 2.0x dark, tap-target
  and labeled-target guidelines), each opened through its real
  production control and proven by a content marker.
- Defect fixed in the invoice form: the status and linked
  contact dropdowns were the only dropdowns in My Business
  without `isExpanded`, so a long contact name overflowed the
  dialog by 221px at 1.3x text on a narrow phone. Both now
  expand to the field width like every sibling dropdown; text
  is never clamped.

## 0.114.0 — Settings and My Business pages at large text

- Accessibility probe extended to the last unprobed customer
  pages: settings, my services, activity, and the whole My
  Business class (hub, business profile, onboarding,
  accounting, inventory, marketing, documents, trade orders,
  warehouses and variants, CRM customization, marketing
  depth, operations reports, tax rates, businesses, B2B
  commerce, migration, contacts and invoices, KPIs).
  Denominator by grep over the router page widgets against
  the existing probes: customer dashboard, staff dashboard,
  analytics, BI and the support chat pages were already
  covered, settings was only a dialog host, and exactly
  these 21 pages remained — 126 checks (360dp at 1.3x/2.0x
  light and dark, 1280dp at 2.0x dark, tap-target and
  labeled-target guidelines), each rendered through its real
  production widget and proven by a content marker. That
  closes the router-page denominator: every routed page now
  has a large-text probe.
- Defect fixed in the shared bar chart: the chart box had a
  fixed height while its value and axis labels grow with the
  accessibility text size, overflowing by 21px at 2.0x text
  on the accounting page. The chart now grows by the labels'
  extra height; text is never clamped.

## 0.113.0 — Auth and system pages at large text

- Accessibility probe extended to the auth and system pages:
  splash, welcome, sign-in (including the Google
  website-fallback dialog), register, accept invitation
  signed out and signed in, forgot/reset password, verify
  email, forbidden, legal document, and the shared-link page
  with an opened invoice and an opened analysis report.
  Denominator by grep over the router: 11 auth/system routes
  serving 15 surfaces, 90 checks. All clean after the fixes
  below, so the probe continued to the remaining customer
  order-detail dialogs (agreement, payment-not-available,
  refund, save confirm, staff status transition confirm) and
  the intelligence save-view dialog, plus the order detail
  page itself: 7 more surfaces, 42 checks (360dp at
  1.3x/2.0x light and dark, 1280dp at 2.0x dark, tap-target
  and labeled-target guidelines). Each surface was rendered
  through its real production widget or opened through its
  real production control and proven by a content marker.
- Defects fixed: the LeadTend wordmark in the shared logo
  overflowed its row by 12px on the welcome page at 360dp
  2.0x text — the wordmark now wraps in full instead of
  overflowing or being ellipsized. Legal document blocks
  were individual selectable-text long-press targets below
  the 48dp tap-target guideline (short headings measured
  31–33dp tall); the document now uses one selection area,
  so the whole text stays copyable and no block is a
  sub-guideline target.

## 0.112.0 — Public and guest dialogs and pages at large text

- Accessibility probe extended to the remaining public/guest
  dialog, sheet and menu surfaces — bookmarks clear-all,
  compare service picker, support chat (new conversation
  sheet, close confirm, staff status menu), catalog sort
  menu, service customization picker (order creation), guest
  booking and waitlist details and outcome dialogs, guest
  manage/waitlist dialogs with reschedule picker, cancel
  reason and decline/leave confirms, and the phone shell
  "More" sheet: 15 call sites by grep
  (showDialog/showModalBottomSheet/confirmDialog/
  PopupMenuButton/DropdownButtonFormField over explore,
  support, services, public/guest bookings and the shell)
  serving 18 surfaces, 107 checks. All clean, so the probe
  continued to the next unprobed surface class, the 18
  public/guest pages themselves (explore, blog, article,
  updates, search, bookmarks, pricing, compare, FAQ, how it
  works, industries, about, status, more, catalog, guest
  service detail, public booking, support): 108 more checks
  (360dp at 1.3x/2.0x light and dark, 1280dp at 2.0x dark,
  tap-target and labeled-target guidelines; the shell sheet
  is phone-only). Each dialog was opened through its real
  production control and proven rendered by a content marker.
- Defect fixed on the explore home featured-service cards: a
  long service group name overflowed the card header row
  beside the bookmark button (110px at 1.3x text). The group
  chip now wraps within the row, the service name and tagline
  wrap in full instead of being ellipsized to two lines, and
  the card widens and grows at large text sizes.

## 0.111.0 — Customer profile and account dialogs at large text

- Accessibility probe extended to the customer profile and
  identity-proof dialogs — API keys (create, one-time secret,
  step-up proof, rotate, revoke, delete), webhooks (create,
  edit, rotate secret, one-time secret, delete), two-factor
  authentication (enrollment, step-up proof, new recovery
  codes proof, recovery codes shown once, turn off), data
  rights (delete account, delete workspace, cancel erasure,
  erase now, export step-up proof), linked sign-in methods
  (unlink) and legal consent (accept current documents):
  23 dialogs, 138 checks. All clean, so the probe continued
  to the remaining account dialogs — settings (change
  password, active sessions, sign out everywhere, sign out,
  create workspace) and the Google sign-in fallback:
  6 more dialogs, 36 checks (360dp at 1.3x/2.0x light and
  dark, 1280dp at 2.0x dark, tap-target and labeled-target
  guidelines), each opened through its real production
  control and proven rendered by a dialog content marker.
  Denominator by grep
  (showDialog/showModalBottomSheet/confirmDialog): profile
  and auth features plus settings and login call sites;
  several call sites serve multiple dialogs, hence 29 probed.
- Defect fixed at the shared theme level: adaptive desktop
  visual density shrank dialog buttons below the 48dp
  tap-target minimum on Windows (measured 40/44dp). The
  theme now uses standard density on every platform, so
  buttons keep their full tap target everywhere; text wraps
  in full and is never clamped.

## 0.110.0 — Staff operations dialogs at large text

- Accessibility probe extended to the staff list-page and
  operations dialogs — team and roles (add, invite, change
  role, remove, legal evidence and its result, revoke
  invitation, create/edit/delete role), pricing (service
  price create/edit/deactivate/delete, plan tier, add-on,
  quote range create/deactivate/delete), admin invoices
  (create, detail, edit draft/notes, delete, mark status,
  send, send outcome, printable document), admin payments
  (record, checkout catalog sync, refund execution,
  billing-notice dispatch, webhook reprocess and its result),
  admin bookings (availability, confirm/decline/cancel/
  reschedule/attendance, catalog host and event-type
  create/edit, calendar sync and its result, feed token and
  its result, busy-block add/delete) and bulk actions (lead
  assign/tag/edit/purge, approval bulk approve/reject and
  report): 58 dialogs, 348 checks (360dp at 1.3x/2.0x light
  and dark, 1280dp at 2.0x dark, tap-target and
  labeled-target guidelines), each opened through its real
  production button and proven rendered by a dialog content
  marker. Denominator by grep
  (showDialog/showModalBottomSheet/showAdminFormDialog/
  confirmDialog): 52 dialog call sites across the scoped
  files (team/roles 9, pricing 9, invoices 8, payments and
  checkout 7, bookings and catalog 13, lead bulk 4, approval
  bulk 2); several call sites serve multiple dialogs, hence
  58 probed. Card billing stays honestly inactive in the
  catalog-sync dialog (Paddle/MoonPay sync not configured).
- Real defects found and fixed: a long role name in the team
  list and the unreconciled status chip overflowed their rows
  at 360dp 2.0x — the trailing chip is now bounded and wraps,
  and the shared status chip no longer ellipsizes its label;
  the invoice line-item quantity field was 35dp wide, under
  the 48dp tap target — the description now takes its own
  row with quantity and unit price below; long contract
  titles in the record-payment picker were ellipsized — they
  now wrap in full. Regression coverage:
  `test/a11y/staff_operations_dialogs_large_text_test.dart`.
  Remaining unprobed dialogs: customer profile/auth (API
  keys, webhooks, MFA, data rights, step-up) and the staff
  surfaces beyond this scope. Coverage unchanged at 590/688
  backend operations (508 paths / 688 operations); no new
  endpoints, no new permissions.

## 0.109.0 — Staff and customer dialogs at large text

- Accessibility probe extended to the dialogs and sheet opened
  from the staff detail pages — draft/proposal approve and
  reject (with review note), edit draft/proposal, assign-tag
  and link-competitor pickers, update negotiation, convert
  lead to account, generate message draft/proposal, add
  activity note, edit/delete contact, edit account and its
  relationship picker, move opportunity to stage, edit
  opportunity and its forecast, convert submission to lead,
  edit saved segment, edit task, and approval approve/reject
  with note: 25 dialogs, 150 checks (360dp at 1.3x/2.0x light
  and dark, 1280dp at 2.0x dark, tap-target and labeled-target
  guidelines), each opened through its real production button
  and proven rendered by a dialog content marker. All 25 were
  clean; the 6 first failures were the probe harness missing
  the account/lead picker fetches, not product defects. One
  clamp defect found by inspection: long account/lead names
  in the opportunity form picker were ellipsized — they now
  wrap in full like every other picker.
- Customer dialogs probed the same way (the staff dialogs were
  clean, so the probe continued): manage-subscription sheet
  (not-yet-activated card billing labelled honestly), cancel
  and reschedule booking, edit and cancel order — 5 dialogs,
  30 checks, all clean. Regression coverage:
  `test/a11y/staff_dialogs_large_text_test.dart` and
  `test/a11y/customer_dialogs_large_text_test.dart`. Remaining
  unprobed dialog denominator: staff list-page and operations
  dialogs beyond the detail pages (185 dialog call sites in
  staff features and shared design system by grep, of which
  the 25 detail-page dialogs above are now probed) and the
  remaining customer profile/auth dialogs. Coverage unchanged
  at 590/688 backend operations (508 paths / 688 operations);
  no new endpoints, no new permissions.

## 0.108.0 — Staff detail pages at large text

- Accessibility probe extended to the staff detail pages — lead
  (every permission-gated section, drafts and proposals
  expanded), contact, account, opportunity, submission,
  segment (matching-lead preview loaded), task, approval
  (proposal draft) and the staff support thread: 9 pages, 54
  checks (360dp at 1.3x/2.0x light and dark, 1280dp at 2.0x
  dark, tap-target and labeled-target guidelines), each page
  proven rendered by per-section content markers, with a tall
  phone viewport so sections below the fold are built and a
  hard failure if any section renders its load-error state.
  Opportunity, submission, task and support thread were clean;
  26 of the first 54 checks failed — 6 were the probe harness
  missing the production router the approval page reads while
  building, and the rest traced to two real defects, text
  never clamped: (1) custom-field values sat in a ListTile
  trailing slot on the lead, contact and account pages, so a
  long stored value consumed the whole tile width and crashed
  layout at every text size — label, help text and value now
  stack in a plain growing row and wrap in full; (2) the
  segment preview button sat in a non-flexible row and
  overflowed a 360dp phone by 48px at 2.0x text — the row now
  wraps. Regression coverage:
  `test/a11y/staff_detail_pages_large_text_test.dart`. Every
  staff list surface and staff detail page is now probed.
  Coverage unchanged at 590/688 backend operations (508 paths
  / 688 operations); no new endpoints, no new permissions.

## 0.107.0 — Templates, domain checks, records, sender profiles, support inbox and content at large text

- Accessibility probe completed for the remaining staff list
  surfaces — email templates, communication templates, email
  domain checks, CRM records (custom fields, saved views, export
  and ledger), sender profiles, support inbox and content admin
  (articles, RSS feeds, verification queue): 7 surfaces, 42
  checks (360dp at 1.3x/2.0x light and dark, 1280dp at 2.0x
  dark, tap-target and labeled-target guidelines), each surface
  proven rendered by content markers for every section, with a
  tall phone viewport so sections below the fold are built.
  Email templates, communication templates, email domain
  checks, CRM records and content admin were clean; two real
  defects fixed, text never clamped: (1) sender profile handles
  and profile URLs were individual SelectableText fields below
  the 48dp tap-target guideline when short — now plain text
  inside one SelectionArea, still copyable; (2) support inbox
  conversation rows cut the subject and customer name to one
  line and the last-message preview to two lines with an
  ellipsis, hiding content at large text — they now wrap in
  full (the shared conversation row also serves the customer
  chat list). Regression coverage:
  `test/a11y/staff_templates_support_content_large_text_test.dart`.
  All staff list surfaces are now probed; staff detail pages
  (lead, contact, account, opportunity, submission, segment,
  task, approval, support thread) are the next probe
  denominator. Coverage unchanged at 590/688 backend operations
  (508 paths / 688 operations); no new endpoints, no new
  permissions.

## 0.106.0 — Negotiation, AI, prospecting, intelligence, BI, insights and library at large text

- Accessibility probe extended to the next staff surfaces —
  negotiation board, AI (overview, suggestions, runs, analysis,
  usage, budget), prospecting (search, history), intelligence
  (BI, market, B2B, comms), BI (KPIs, dashboards, reports,
  usage), insights, library (tags and media), plus the
  enrichment lead-audit and outreach settings tabs: 21 surfaces,
  126 checks (360dp at 1.3x/2.0x light and dark, 1280dp at 2.0x
  dark, tap-target and labeled-target guidelines), each surface
  proven rendered by a content marker and a tall phone viewport
  so sliver rows below the fold are built. Negotiation,
  prospecting, intelligence, insights, lead audit and outreach
  settings were clean; 33 of the first 126 checks failed, traced
  to three real defects, text never clamped: (1) the AI budget
  tab returned a box widget where AiPage places tabs in a
  SliverPadding, so opening Budget crashed with a sliver/box
  type error — it now returns a sliver in every branch; (2) the
  BI KPI tab overflowed 88px at 1.3x and 271px at 2.0x on
  360dp (the metric dropdown took its intrinsic width from a
  long metric label, and KPI value/definition rows used
  ListTile trailing slots that consumed the whole tile width) —
  the dropdown now expands to the card width with the range
  selector below it, KPI rows are plain rows that grow, and the
  BI tab bar uses wrapping choice chips on narrow widths
  instead of shrinking segment labels; (3) library media URLs
  were individual SelectableText fields below the 48dp tap
  target guideline — now plain text inside one SelectionArea,
  still copyable. Regression coverage:
  `test/a11y/staff_insights_library_large_text_test.dart`.
  Remaining unprobed staff list surfaces (7: email templates,
  communication templates, email domain checks, records, sender
  profiles, support inbox, content admin) plus staff detail
  pages are the next probe denominator. Coverage unchanged at
  590/688 backend operations (508 paths / 688 operations); no
  new endpoints, no new permissions.

## 0.105.0 — Directory, growth, enrichment and outreach hold up at large text

- Accessibility probe extended to the remaining named staff
  surfaces — directory (contacts and accounts), growth (inbox,
  segments, sender profiles), enrichment (coverage, decision
  makers, edges), outreach (queue, first batch, suppressions) and
  enrichment jobs: 12 tabs, 72 checks (360dp at 1.3x/2.0x light
  and dark, 1280dp at 2.0x dark, tap-target and labeled-target
  guidelines), each tab proven rendered by a content marker and a
  tall phone viewport so sliver rows below the fold are built.
  Directory, enrichment and enrichment jobs were clean; 20 of the
  first 72 checks failed, traced to two real defects, text never
  clamped: (1) growth inbox rows used `ListTile`, which caps the
  trailing slot at the tile height, so the status chip + date
  column overflowed by 8px at 1.3x text and 32px at 2.0x on
  phone and desktop — now a plain row that grows with content;
  (2) the outreach first-batch candidate card kept its draft
  status in a non-flexible row, overflowing 7.9px at 2.0x/360dp
  — the label now wraps. Regression coverage:
  `test/a11y/staff_directory_growth_large_text_test.dart`.
  Remaining unprobed staff list surfaces (14: negotiation, AI,
  prospecting, intelligence, BI, insights, library, email
  templates, communication templates, email domain checks,
  records, sender profiles, support inbox, content admin) plus
  the enrichment lead-audit and outreach settings tabs are the
  next probe denominator. Coverage unchanged at 590/688 backend
  operations (508 paths / 688 operations); no new endpoints, no
  new permissions.

## 0.104.0 — Admin and CRM surfaces hold up at large text sizes

- Accessibility probe extended to the high-traffic staff surfaces
  — CRM dashboard, leads, pipeline, analytics and operations —
  at 360dp and 1280dp, text scale 1.3x/2.0x, light and dark,
  plus tap-target and labeled-target guidelines (30 checks).
  Operations was clean (6/6); the other four surfaces overflowed
  (19 of the first 30 checks failed). Real defects fixed at the
  shared level, text never clamped: (1) `DonutChart` squeezed its
  legend beside the fixed-size donut, so legend values overflowed
  on a 360dp phone even at 1.3x text — below 410dp the legend now
  stacks under the chart; (2) `RankedBars` kept a fixed 130dp
  label column beside the bar and value, overflowing by up to
  53px at 2.0x — below 400dp label and value sit above a
  full-width bar; (3) the analytics coverage row could not wrap
  its detail text (25px overflow at 2.0x) — it is now flexible
  and wraps; (4) lead cards and pipeline opportunity rows used
  `ListTile`, which caps the trailing slot at the tile height, so
  the price/status and status/amount columns overflowed at large
  text — both are now plain rows that grow with their content.
  Regression coverage: `test/a11y/admin_large_text_test.dart`.
  Coverage unchanged at 590/688 backend operations (508 paths /
  688 operations); no new endpoints, no new permissions.

## 0.103.0 — Customer surfaces hold up at large text sizes

- Accessibility probe extended to the high-traffic customer
  surfaces — dashboard, orders, billing, profile and bookings —
  at 360dp and 1280dp, text scale 1.3x/2.0x, light and dark,
  plus tap-target and labeled-target guidelines (30 checks).
  Dashboard, orders and bookings were clean. Two real defects
  fixed at the shared level, text never clamped: (1) billing
  used a fixed column (header + KPI grid + tab bar + list) that
  overflowed by 140px at 2.0x text on a 360dp phone — it is now
  a NestedScrollView whose header scrolls away while the tab
  bar pins, with the pinned height growing with text scale;
  (2) `DetailRows` values were individual SelectableText fields,
  so a short value like "Yes" was a 34x27dp tap target, below
  the 48dp guideline (measured on profile) — values are now
  plain text inside one SelectionArea, still copyable, no longer
  tiny tappable fields. Regression coverage:
  `test/a11y/customer_large_text_test.dart`. Coverage unchanged
  at 590/688 backend operations (508 paths / 688 operations);
  no new endpoints, no new permissions.

## 0.102.0 — Large-text headers stack instead of overflowing

- Accessibility defect hunt (light + dark, mobile 360dp + desktop,
  text scale 1.3x/2.0x) on the recently touched surfaces — team /
  roles, pricing, invoices, payments and what's-new. Pricing,
  invoices, payments and updates were clean; team administration
  was not: its members header overflowed 18px at 1.3x text and
  94px at 2.0x on a 360dp phone, because the Add member / Invite
  buttons keep their natural width beside the title. Fixed in the
  design system, not per screen: `PageHeader`, `SectionCard` and
  `SectionHeader` now stack their actions below the title when the
  effective width (physical width divided by text scale) drops
  below 340dp, and `DetailRows` stacks label above value in the
  same conditions instead of squeezing both into a fixed 150dp
  label column. Desktop and normal-text layouts are unchanged
  (actions stay beside the title), text is never clamped, and tap
  targets keep their size. Regression coverage:
  `test/a11y/large_text_headers_test.dart` (11 tests — team surface
  and design-system headers at 1.3x/2.0x in both themes, stacking
  order, tap-target/label guidelines, desktop side-by-side).
  Coverage unchanged at 590/688 backend operations (508 paths /
  688 operations); no new endpoints, no new permissions.

## 0.101.0 — Dependency majors: file picker, secure storage, sharing

- Dependency upgrades with no behaviour change intended:
  `dio` 5.11.1 → 5.12.0 (plus transitive `dio_web_adapter`
  2.2.2 → 2.2.3 and `url_launcher_android` 6.3.35 → 6.3.36),
  `file_picker` 10.3.10 → 13.6.3, `flutter_secure_storage`
  10.3.4 → 11.2.0 and `share_plus` 12.0.2 → 13.3.1 (with their
  federated platform packages and `win32` 5.15.0 → 6.4.0).
  All three majors were checked against their official
  changelogs and this app's call sites before upgrading:
  `share_plus` 13 keeps the `SharePlus.instance.share` /
  `ShareParams` API this app already uses (its breaking changes
  are toolchain floors this project already meets: Flutter
  3.50 / Dart 3.14, iOS 13.0, AGP 9.5.3, Gradle 9.9.4,
  Kotlin 2.5.0); `flutter_secure_storage` 11 removes the
  deprecated `encryptedSharedPreferences` /
  `sharedPreferencesName` options and legacy ciphers — this app
  never set those options and shipped the 10.x migration bridge
  first, so stored sessions stay readable; `file_picker` 12/13
  replaced `FilePicker.platform.pickFiles(withData:)` with
  `FilePicker.pickFile()` + `PlatformFile.readAsBytes()`, and
  its two call sites (business document upload, migration
  import) now read bytes explicitly, reject oversize documents
  before reading when the picker reports a length, and surface
  a read failure instead of silently doing nothing; its Darwin
  implementation requires iOS 14 (PHPicker), so the app's iOS
  deployment target rises 13.0 → 14.0. No new
  Android permissions: the manifest still declares only
  INTERNET and USE_BIOMETRIC, with cleartext traffic off.
  Coverage unchanged at 590/688 backend operations (508 paths /
  688 operations); no new endpoints.

## 0.100.0 — What's new remembers what you have seen

- Fresh caller-less/method-gap audit (denominator recounted:
  508 paths / 688 operations; coverage unchanged 590/688):
  the remaining unwired operations are deliberate server-only
  groups (public API-key API, payment webhooks, health,
  browser-redirect callbacks, feeds/usage), and the only
  caller-less repository methods were a dead explore bookmark
  port (bookmarks live in core/bookmarks) and the what's-new
  seen-version read. The dead bookmark port is removed from
  the explore repository, its implementation and test fakes.
  The seen version is now read back: the updates page shows
  a New/Seen chip for this version's notes and hides
  Mark as seen once marked, and the home updates strip shows
  a New chip while this version's notes are unseen. While the
  stored state loads (or if reading it fails) neither new nor
  seen is claimed.

## 0.99.0 — Step-up confirmation for invoices, payments, pricing, orders

- Audit of every mutation family the backend step-up gate
  covers (private backend middleware `requires_step_up`):
  the families that already prompted for password/TOTP
  proof and retried once (team/roles, API keys, webhooks,
  data rights, duplicate merge, mail dispatch/retry,
  platform erasure, pricing-item replace, catalog sync,
  refund execution, billing-notice dispatch, discovery
  and AI budgets, CRM export/custom-fields) are joined by
  the 22 call sites that dead-ended on
  `step_up_required`: invoice create/replace/notes-patch/
  delete/status/send, payment recording and unreconciled
  reprocess, service-price create/update/delete,
  pricing-tier and add-on update, quote-range
  create/activate/delete, order invoice/cancel/refund/
  staff status, and unlinking a linked sign-in identity.
  One shared core step-up retry helper now backs all of
  them (proof sent once, never stored; a cancelled prompt
  does not retry; other refusals stay verbatim). Coverage
  unchanged at 590/688 backend operations (508 paths /
  688 operations); no new endpoints.

## 0.98.0 — Step-up confirmation for team and role changes

- Every team/role mutation the backend step-up gate covers
  now prompts for password/TOTP proof on `step_up_required`
  and retries exactly once, instead of dead-ending (verified
  in the private backend middleware `requires_step_up` and
  RBAC guard): invite (`team.manage`), revoke invitation
  (`team.manage`), change member role and remove member
  (`team.manage`), and create/edit/delete custom role
  (`roles.manage`) — joining direct member add, which
  already did this. One shared step-up retry helper now
  backs all of them; a cancelled prompt does not retry and
  other server refusals stay verbatim. Coverage unchanged
  at 590/688 backend operations (508 paths / 688
  operations); no new endpoints.

## 0.97.0 — Direct team-member add and business settings

- Two unwired operations are wired end-to-end (coverage
  588/688 → 590/688 backend operations; denominator recounted
  508 paths / 688 operations). POST /api/v1/team
  (`team.manage` + fresh step-up, verified in the private
  backend handler and middleware): owners/admins can add a
  member directly from the Team tab — a brand-new email
  creates the account with a temporary password entered in
  the dialog (sent once, never stored), an existing account
  is attached as-is; role picker only with `roles.view`,
  step-up prompt with one retry, delegation/owner refusals
  verbatim. PUT /api/v1/customer/businesses/{id}/settings
  (`customer.businesses.manage` + owner/admin membership):
  the previously caller-less repository method now backs a
  Settings dialog on each business card (timezone, 3-letter
  currency, email notifications — only the server-allowlisted
  keys are sent; unset values stay unset).

## 0.96.0 — Fresh record details for business operations

- Thirteen unwired operations are wired end-to-end (coverage
  575/688 → 588/688 backend operations; denominator recounted
  508 paths / 688 operations): GET
  /api/v1/customer/ops/{resource}/{id} for parties, tax-rates,
  warehouses, variants, segments, content, attributions,
  custom-fields, pipeline-stages, tags, tasks and notes, plus
  GET /api/v1/customer/ops/orders/{id}. Tapping a record or a
  purchase/sales order now opens a fresh detail fetched from
  the server (order lines, fulfilled quantities and totals
  included) instead of editing a possibly stale list row;
  editing starts from that fresh record. Each resource is
  gated by its exact backend permission pair
  (`customer.crm.view/manage`, `customer.accounting.view/
  manage`, `customer.inventory.view/manage`,
  `customer.marketing.view/manage`): without the view key
  nothing is fetched, and view-only sessions see no add,
  edit, delete or stock-transition actions. Server refusals
  render verbatim.

## 0.95.0 — Document detail, receipts, draft delete, marketing calendar

- Four unwired operations are wired end-to-end (coverage
  571/688 → 575/688 backend operations; denominator
  508 paths / 688 operations): GET
  /api/v1/customer/ops/documents/{id} and GET
  /api/v1/customer/ops/documents/{id}/payments
  (`customer.accounting.view`) — tapping a quote, invoice,
  bill or credit note now opens a fresh detail with its
  lines, server-computed subtotal/discount/tax/total/paid/
  balance and its receipts, with an honest empty state when
  nothing was paid yet. DELETE
  /api/v1/customer/ops/documents/{id}
  (`customer.accounting.manage`) deletes drafts only, behind
  a confirmation explaining issued documents are voided
  instead; view-only sessions see no delete affordance and
  server refusals render verbatim. GET
  /api/v1/customer/ops/marketing/calendar
  (`customer.marketing.view`) adds a Calendar tab to
  Marketing depth listing campaigns and scheduled content
  from 30 days ago to 90 days ahead, labelled with that
  range; without the view permission nothing is fetched.
- RFQ and quotation amounts typed with a comma decimal
  (for example 19,99) are now rejected with guidance to use
  a dot, instead of being silently mispriced as 1999.00.

## 0.94.0 — B2B purchase-order creation

- One unwired operation is wired end-to-end (coverage
  570/688 → 571/688 backend operations; denominator recounted
  508 paths / 688 operations): POST
  /api/v1/customer/b2b/purchase-orders
  (`customer.b2b.manage`, no step-up — verified in the private
  backend: write role on the buyer business, verified
  supplier). The Purchase orders tab now creates orders both
  ways the server accepts: against an active contract where
  you are the buyer (empty items copy the accepted proposal,
  the contract currency wins) or directly to a qualified or
  active supplier relationship with priced items. Reference
  is optional (server auto-generates), expected delivery is
  optional, and draft vs issued is explicit — drafts stay
  buyer-private server-side, issued orders reach the supplier.
  Refusals (inactive contract, unqualified relationship,
  duplicate reference) render verbatim; nothing is shown as
  created before the server confirms. View-only sessions see
  no creation affordance.

## 0.93.0 — Shared invoice & analysis links, live payment state

- Three unwired operations are wired end-to-end (coverage
  567/688 → 570/688 backend operations; denominator recounted
  508 paths / 688 operations): GET
  /api/v1/public/checkout/config renders the honest live
  payment-provider state on the Pricing page (Paddle/MoonPay
  shown exactly as the server reports them — disabled until
  partner activation — CoinRemitter Bitcoin when live;
  publishable keys in the payload are never read or shown),
  and the new public Shared link page opens GET
  /api/v1/public/invoices/{token} (items, exact total, due/paid
  dates, provider state, MoonPay paylink only when the server
  enables it for that invoice) and GET
  /api/v1/public/analysis/{token} (business, scores, all report
  sections, recommended services). All three are public,
  rate-limited and outside the session/RBAC router — no
  permission key, no step-up, verified in the private backend;
  the 64-hex token is the credential, lives in memory only, is
  never persisted/cached/logged, and the paste field clears
  once a document opens. Unknown, revoked or expired links
  refuse indistinguishably and show verbatim.

## 0.92.0 — Guest booking self-service with the private link

- Eight unwired operations are wired end-to-end (coverage
  559/688 → 567/688 backend operations): the guest
  manage/waitlist token surface on the public Book page (no
  session, no permission key, no step-up — verified in the
  private backend: rate-limited public routes outside the
  authenticated router, tokens hashed server-side; the token
  is the credential). Paste the private link from the email
  (or the bare token) to open GET
  /api/v1/public/booking/manage/{token}, then POST
  .../manage/{token}/cancel (optional reason), POST
  .../manage/{token}/reschedule (new time picked from the
  real offered slots) or GET .../manage/{token}/ics (server
  calendar file handed to the share sheet, never cached).
  Waitlist links open GET /api/v1/public/booking/waitlist/
  {token} with queue position and any open offer, then POST
  .../waitlist/{token}/accept (offered entries only; creates
  a pending request — never shown confirmed — and shows the
  fresh one-time manage link once), POST .../decline or POST
  .../cancel to leave. Tokens live in memory only, are never
  persisted/cached/logged, and the paste field clears once a
  link opens; refusals (expired link, cutoff, closed offer)
  show verbatim. The host calendar feed
  (GET /public/booking/hosts/{slug}/calendar.ics) stays
  unwired on purpose: it needs the staff feed token in the
  URL query, which does not belong in a guest surface.

## 0.91.0 — Guest booking, waitlist join, contact edit

- Four unwired operations are wired end-to-end (coverage
  555/688 → 559/688 backend operations). Guest booking on the
  public Book page (no session, no permission key — verified in
  the private backend: public routes sit outside the
  authenticated router, no RBAC, no step-up): POST
  /api/v1/public/booking/holds holds the tapped offered slot
  (catalog host/event slugs from the availability response ride
  along; the honeypot field is never sent), POST
  /api/v1/public/booking/requests converts the hold with
  visitor details and explicit consent into a pending request
  (shown as pending with the server email status verbatim,
  never as confirmed; the one-time manage link is shown once
  and never stored), and POST /api/v1/public/booking/waitlist
  joins the waitlist — offered only when the server reports
  `waitlist_enabled` for the selection, including the
  configured-but-fully-booked state, which no longer reads as
  "not open yet". Hold refusals (slot just taken, rate limit)
  show verbatim and refresh the slot list.
- PUT /api/v1/customer/contacts/{id}
  (`customer.contacts.manage`, no step-up; own contacts only,
  workspace + owner scoped server-side) — contacts can now be
  edited from the row or the detail dialog. The PUT is a full
  replace, so the form always seeds from the fresh
  single-contact GET (notes and external reference included)
  and sends the complete record; a stale list row can never
  erase fields. View-only sessions get no edit affordance and
  fetch nothing extra; refusals (for example a duplicate
  external reference) stay in the dialog verbatim.
- No GitHub release for this change (daily release cadence;
  v0.69.0 remains the sole Latest release).

## 0.90.0 — Business directory profile, document download, record details

- Six unwired operations are wired end-to-end (coverage
  549/688 → 555/688 backend operations): PUT
  /api/v1/customer/businesses/{id}/directory
  (`customer.b2b.manage` + business owner/admin server-side,
  no step-up) — a "Directory profile" dialog per business
  sends only the fields the user sets (the backend has no GET
  for the own profile, so the form starts empty and blank
  means unchanged), and the server response is shown verbatim
  including `business_status`; a public listing is claimed
  only when `is_public` is true and the business is verified.
  GET /api/v1/customer/businesses/{id}/documents/{document_id}/download
  (`customer.businesses.view` member) — each registration
  document row can download its bytes straight to the share
  sheet; bytes are never cached or persisted. GET
  /api/v1/customer/accounting/entries/{id}
  (`customer.accounting.view`), GET
  /api/v1/customer/contacts/{id} (`customer.contacts.view`),
  GET /api/v1/customer/inventory/items/{id}
  (`customer.inventory.view`) and GET
  /api/v1/customer/marketing/campaigns/{id}
  (`customer.marketing.view`) — tapping a row opens a detail
  dialog loaded fresh from the single-record GET, never just
  the list row.
- No view/manage key = no affordance and zero fetch for the
  gated reads; server refusals show verbatim; figures and
  document bytes are live-only and never cached.
- No GitHub release for this change (daily release cadence;
  v0.69.0 remains the sole Latest release).

## 0.89.0 — Record details + billing-notice dispatch

- Four unwired operations are wired end-to-end (coverage
  545/688 → 549/688 backend operations): GET
  /api/v1/content/articles/{id} (`content.articles.view`) and
  GET /api/v1/content/rss/feeds/{id} (`content.rss.view`) —
  tapping an article or feed in staff Content opens a detail
  dialog loaded fresh from the single-record GET (never just
  the list row) with body/excerpt/SEO/moderation/schedule
  and feed health/poll/ETag state; GET
  /api/v1/proposal-drafts/{id} (`proposals.view` + server
  lead-scope check) behind "Refresh draft" on a lead's
  proposal, showing the full fresh draft (services, evidence,
  unknowns, pricing, model, prompt version, basis, review);
  and POST /api/v1/payments/checkout/notices/dispatch
  (`payments.manage` + platform admin + fresh step-up, no
  request body) in the staff Payments Checkout segment,
  dispatching due billing notices from the durable outbox
  and reporting claimed/sent/failed/not_configured/dead
  verbatim — SMTP-unconfigured notices stay queued.
- No view key = zero fetch for the detail reads and no
  dispatch section; view-only staff cannot dispatch;
  approval still never sends; staff figures are live-only
  and never cached; server refusals show verbatim.
- No GitHub release for this change (daily release cadence;
  v0.69.0 remains the sole Latest release).

## 0.88.0 — Pricing item detail + full-replacement edit

- Four unwired operations are wired end-to-end (coverage
  541/688 → 545/688 backend operations): GET + PUT
  /api/v1/service-prices/{id} and GET + PUT
  /api/v1/pricing-ranges/{id}. Tapping a service price or an
  approved quote range in the staff Pricing tab opens a
  detail page loaded fresh from the single-record GET (never
  just the list row), and pricing.manage staff can replace
  the whole record through a form prefilled from that GET —
  provider linkage round-trips verbatim, the service code
  stays immutable, and a range save re-approves it (a second
  active range answers 409 verbatim). Reads need
  `pricing.view`, writes `pricing.manage` plus a fresh
  step-up (prompted and retried once).
- No view key = zero fetch (manage-only included);
  view-only staff see no edit affordance; staff figures are
  live-only and never cached; server refusals show verbatim
  in the dialog; a failed refresh keeps the loaded record
  visible and pauses editing until a retry succeeds.
- No GitHub release for this change (daily release cadence;
  v0.69.0 remains the sole Latest release).

## 0.87.0 — Checkout catalog sync + refund executions

- Four unwired operations are wired end-to-end (coverage
  537/688 → 541/688 backend operations): GET + POST
  /api/v1/payments/checkout/catalog-sync and GET + POST
  /api/v1/payments/checkout/refunds, in the staff Payments
  Checkout segment. Reads need `payments.view`, writes
  `payments.manage`; all four are platform-admin only
  server-side and writes are fresh step-up gated (prompted
  and retried once). Catalog sync shows each provider's
  sync/checkout configuration honestly (disabled reason
  verbatim — Paddle/MoonPay stay disabled until activated),
  link counts and the latest runs, and can run a dry-run or
  live sync, optionally for one catalog key. Refunds list
  the latest executions and execute a refund against a paid
  order with a per-dialog idempotency key; crypto refunds
  stay `manual_required` and reconciliation happens only
  via the provider webhook, never assumed.
- No view key = zero fetch (manage-only included); staff
  figures are live-only and never cached; server refusals
  show verbatim in the dialog; a failed refresh keeps stale
  rows visible and pauses mutations until a retry succeeds.
- No GitHub release for this change (daily release cadence;
  v0.69.0 remains the sole Latest release).

## 0.86.0 — Analysis coverage summary + customer business stats

- Three unwired operations are wired end-to-end (coverage
  534/688 → 537/688 backend operations): GET
  /api/v1/analysis-coverage (`analysis_coverage.view`) in the AI
  analysis tab — coverage %, complete/missing/retrying/failed
  counts, country and segment buckets, recent failures verbatim,
  throughput/latency last hour, tokens today vs daily caps,
  limits and transport; GET /api/v1/customer/businesses/stats
  (`customer.businesses.view`) as KPI cards on My businesses —
  totals by verification state, onboarding complete, pending
  documents and invitations, caller's own businesses only; GET
  /api/v1/business-verification/businesses/{id}
  (`business.verification.view`) as a fresh detail dialog in the
  staff verification queue before any decision.
- Audit correction: GET /api/v1/customer/b2b/stats was already
  wired via a `$_base/stats` concatenation, so it is not counted
  as new; the staff verification detail takes its place.
- No view key = zero fetch on every new surface; staff data is
  live-only and never cached; server errors shown verbatim;
  empty buckets/failures render nothing rather than fake rows.
- No GitHub release for this change (daily release cadence;
  v0.69.0 remains the sole Latest release).

## 0.85.0 — Meaningful domain names everywhere (naming law)

- Owner's naming law applied repo-wide: development-sequence names
  are gone from source. 33 test files renamed to pure domain names
  (for example `customer_onboarding_test.dart`,
  `ics_contact_invitation_test.dart`); sequence references removed
  from comments and docs across 216 Dart files and 6 documents; the
  backend envelope schema name in comments became "data/object/list
  response envelope". No class, variable, route or API field carried
  a sequence name, so no public API changed and no alias was needed.
- Audit recorded in `docs/audits/meaningful-names/` (four CSVs:
  meaningless names, misplaced files, broken/orphan, rename map).
  Two orphan dashboard files and two redundant `.gitkeep`
  placeholders deleted; broken references found: none.
- `AGENTS.md` now states the binding naming law and the rule that
  every new file/route/directory documents its purpose and
  dependencies; CONTRIBUTING and the PR template repeat it.
  `tool/check_meaningful_names.sh` (CI step) and
  `test/meaningful_names_guard_test.dart` fail on any new
  sequence-numbered path or identifier; allowlist is history only
  (this changelog and the audit directory).
- No behaviour change. No GitHub release for this change (daily
  release cadence).

## 0.84.0 — Observability summary + developer docs & usage (wave 83)

- Three unwired operations are wired end-to-end: GET
  /api/v1/observability/summary (`observability.view` plus the
  platform workspace server-side, no step-up), GET
  /api/v1/developer/docs and GET /api/v1/developer/usage
  (`developer.view`, no step-up, usage window server-validated
  1..90 days; exact backend RBAC guard keys and handler/DTO
  semantics verified). Operations gains an Observability tab:
  SLO target, rolling 30-day error budget, 1h/6h/24h/30d
  windows (a window with no data says so — never a faked
  100%), alert history with honest email/webhook/SMTP/evaluator
  configuration state, RED rows for routes/workers/providers
  and named gauges, all live-only and never cached. Profile
  gains Developer docs & usage beside API keys and webhooks:
  the server-generated documentation (version, base path,
  authentication, versioning/deprecation/rate-limit policies,
  webhook signing and retries, scopes, event types, endpoints,
  public-API and webhook-signing configuration state) shown
  verbatim, plus per-key usage metering with a 7/30/90-day
  window (every workspace key listed, zero traffic stated
  honestly, prefixes only — no secret ever appears). Without
  the view key nothing is fetched (manage-only included);
  refusals surface verbatim from the server envelope.
  Denominator 531/688 -> 534/688 wired. Manifest still only
  INTERNET + USE_BIOMETRIC, cleartext off. No GitHub release
  for this wave (daily release cadence; v0.69.0 was published
  2026-12-31 Tehran).

## 0.83.0 — Booking host calendar sync + approval queue quick decide (wave 82)

- Three unwired operations are wired end-to-end: POST
  /api/v1/bookings/hosts/{id}/sync (`bookings.manage` plus
  platform-admin server-side, no step-up, no request body)
  and POST /api/v1/approval-queue/{kind}/{id}/approve +
  /reject (`approvals.decide`, no step-up, optional
  `review_note`; exact backend RBAC guard keys and DTO
  semantics verified). Booking catalog host cards gain Sync
  calendar: the server fetches the host's external calendar
  (ics_feed/google_ics/caldav) and replaces that provider's
  busy blocks, and the outcome is shown verbatim — provider,
  status, detail, busy-block count and last synced — with
  `not_configured` (no provider set) and `failed` (reason
  verbatim) presented as the honest HTTP 200 outcomes they
  are, never as success; last synced only advances on `ok`.
  Approval queue rows now quick-decide through the queue
  endpoints without opening the review page (the detail page
  keeps the approval-center endpoints): the confirm names
  the draft title and business, takes an optional review
  note, and discloses that approval never sends anything
  (`sent: false`). Confirm dialogs name the record, refusals
  stay verbatim in-dialog, and lists refresh only after
  server confirmation; a failed queue refresh keeps the
  loaded rows visible but stale and pauses decisions until
  a retry refresh succeeds. Without the view key nothing is
  fetched (manage-only included); view-only sessions cannot
  sync or decide. Denominator 528/688 -> 531/688 wired.
  Manifest still only INTERNET + USE_BIOMETRIC, cleartext
  off. No GitHub release for this wave (daily release
  cadence; v0.69.0 was published 2026-12-31 Tehran).

## 0.82.0 — B2B supplier relationship lifecycle (wave 81)

- Four unwired operations are wired end-to-end, completing
  the buyer-private relationships surface: POST
  /api/v1/customer/b2b/relationships, POST
  .../relationships/{id}/status and GET+POST
  .../relationships/{id}/notes (create/status/notes-post
  `customer.b2b.manage`, notes-get `customer.b2b.view`, no
  step-up; exact backend RBAC guard keys and
  deny_unknown_fields DTOs verified). B2B Suppliers gains
  Add supplier (own buying business + verified directory
  supplier only, initial status, duplicate refusal verbatim
  in-dialog), Change status (any of
  prospect/qualified/active/blocked/archived from any
  current status, transition recorded in the B2B event
  log), and private Notes (newest first, load-more over
  the server total, append-only, at most 4000 characters;
  the supplier never sees them). Confirm dialogs name the
  record; the list refreshes only after server
  confirmation, and a failed refresh marks the list stale
  and pauses supplier changes until a refresh succeeds.
  Without the view key nothing is fetched (manage-only
  included); view-only sessions can read notes but cannot
  mutate. Denominator 524/688 -> 528/688 wired. Manifest
  still only INTERNET + USE_BIOMETRIC, cleartext off. No
  GitHub release for this wave (daily release cadence;
  v0.69.0 was published 2026-12-31 Tehran).

## 0.81.0 — Booking host feed token + B2B supplier qualification (wave 80)

- Two unwired operations are wired end-to-end: POST
  /api/v1/bookings/hosts/{id}/feed-token (`bookings.manage`
  plus platform-admin server-side, no step-up) and POST
  /api/v1/customer/b2b/relationships/{id}/qualify
  (`customer.b2b.manage`, no step-up; exact backend RBAC
  guard keys verified). Booking catalog host cards gain
  Create/Rotate feed token: confirmation discloses that the
  previous feed URL stops working immediately, the new URL
  (embedding the plaintext token, returned once only) is
  shown exactly once in a non-dismissible dialog, copied
  only on explicit tap, and never cached, logged or
  persisted; there is no revoke endpoint, rotating again
  replaces it. B2B Suppliers gains Qualify/Re-qualify per
  relationship: the server recomputes the score from stored
  facts only (verified/profile/document/team/fulfilled POs,
  prospect at 50+ becomes qualified) and the dialog shows
  the server's own formula and per-factor breakdown; the
  list row updates only from the server-confirmed response.
  Without the view key nothing is fetched (manage-only
  included, both surfaces); view-only sessions cannot
  rotate or qualify; refusals stay verbatim. Denominator
  522/688 -> 524/688 wired. Manifest still only INTERNET +
  USE_BIOMETRIC, cleartext off. No GitHub release for this
  wave (daily release cadence; v0.69.0 was published
  2026-12-31 Tehran).

## 0.80.0 — Warehouse stock adjustments + ops audit trail (wave 79)

- The last two unwired customer-ops operations are wired
  end-to-end: POST /api/v1/customer/ops/stock-adjustments
  (`customer.inventory.manage`, no step-up) and GET
  /api/v1/customer/ops/audit-events (`customer.crm.view`;
  exact backend RBAC guard keys, owner-scoped rows). Warehouses
  & variants gains an Adjust stock tab: pick item, warehouse
  and optional variant, signed fractional delta, movement kind
  (adjustment/count/transfer/allocation — allocation moves
  unallocated quantity in without changing the item total),
  reason up to 300 characters; a confirmation names the record
  and discloses the linked accounting entry posted for
  non-allocation movements, server refusals stay verbatim, and
  stock levels/inventory refresh only after the server confirms
  the resulting quantity. CRM gains an Audit trail tab:
  append-only document/order/stock-adjustment events, newest
  first, filterable by record type, paged over the server
  total. Without the view key nothing is fetched (manage-only
  included); view-only sessions cannot adjust. Figures are
  live-only, never cached. Denominator 520/688 -> 522/688
  wired. Manifest still only INTERNET + USE_BIOMETRIC,
  cleartext off. No GitHub release for this wave (daily
  release cadence; v0.69.0 was published 2026-12-31 Tehran).

## 0.79.0 — Customer invoice detail + edit (wave 78)

- Contacts & invoices completes the customer sales-invoice
  surface: the last two unwired operations are wired
  end-to-end — GET /api/v1/customer/invoices/{id}
  (`customer.invoices.view`) and PUT
  /api/v1/customer/invoices/{id} (`customer.invoices.manage`;
  exact backend RBAC guard keys; list/create/summary/delete
  were already wired). These are the customer's own
  receivables, never LeadTend billing, and recording a status
  moves no money. Tapping an invoice fetches it fresh and
  shows the full record; edit starts only from that fetched
  record with the complete form (linked contact, customer
  email, status incl. overdue/void, currency, subtotal + tax
  in minor units with the total derived server-side, issued/
  due/paid dates, notes, external reference). Local validation
  mirrors the backend rules and server refusals stay in the
  dialog verbatim. Search (number/customer/email) and
  load-more page through the server total; deletes now confirm
  naming the invoice; a failed refresh after a confirmed save
  marks data stale and pauses editing. View-only sessions are
  read-only and a manage-only session without the view key
  fetches nothing. Figures are live-only, never cached.
  Denominator 518/688 -> 520/688 wired. Manifest still only
  INTERNET + USE_BIOMETRIC, cleartext off. No GitHub release
  for this wave (daily release cadence; v0.69.0 was published
  2026-12-31 Tehran).

## 0.78.0 — Duplicate-review queue (wave 77)

- Leads duplicates dialog gains the persisted review queue as
  its default tab (live candidates stay as a second tab): four
  previously unwired operations wired end-to-end — GET
  /api/v1/leads/duplicates/reviews (`leads.duplicates.view`),
  POST /api/v1/leads/duplicates/scan, POST
  /api/v1/leads/duplicates/{id}/dismiss and POST
  /api/v1/leads/duplicates/{id}/merge
  (`leads.duplicates.manage`; merge additionally needs a fresh
  step-up, prompted and retried once — exact backend RBAC
  guard keys). Each pair shows both records, score, match
  reasons and status; quality metrics show precision as
  unknown until a human decides, never zero. Merging is
  human-confirmed only: the dialog names both records and the
  chosen survivor, the other record moves to trash with merge
  provenance, and nothing auto-merges. Dismiss records an
  optional note; decided pairs are never resurrected by a
  rescan. Server refusals show verbatim and the queue reloads;
  a failed refresh marks data stale and disables decisions; a
  manage-only session without the view key sees no entry point
  and fetches nothing. Staff lead data is live-only, never
  cached. Denominator 514/688 -> 518/688 wired. Manifest still
  only INTERNET + USE_BIOMETRIC, cleartext off. No GitHub
  release for this wave (daily release cadence; v0.69.0 was
  published 2026-12-31 Tehran).

## 0.77.0 — Discovery budget + cost ledger (wave 76)

- Insights gains discovery budget and cost-ledger sections:
  three previously unwired operations wired end-to-end —
  GET /api/v1/discovery/budget (`discovery.view`),
  PUT /api/v1/discovery/budget/{provider} (`discovery.manage`
  + fresh step-up, prompted and retried once; exact backend
  RBAC guard keys) and GET /api/v1/discovery/cost-ledger
  (`discovery.view`). Per governed provider (Google Places,
  Geoapify) the budget shows configured/effective caps, unit
  price, recorded UTC day/month units, remaining headroom,
  estimated cost, unpriced entries and blocked attempts; null
  caps render as uncapped and unpriced cost as unknown, never
  $0. Editing is a full replacement (enabled kill switch,
  daily/monthly unit caps, unit price) and refreshes only
  after server confirmation; a manage-only session without
  the view key fetches nothing and never edits blind, and an
  incomplete server payload disables editing. The ledger shows
  per-run cost rollups plus recent reserve/settle/blocked
  entries with block reasons, loading more from the server up
  to its 200-entry cap. Staff figures are live-only and never
  cached. POST /discovery/ingest stays unwired by design: it
  is the external runner's scoped-token endpoint, not a
  session route. Denominator 511/688 -> 514/688 wired.
  Manifest still only INTERNET + USE_BIOMETRIC, cleartext
  off. No GitHub release for this wave (daily release
  cadence; v0.69.0 was published 2026-12-31 Tehran).

## 0.76.0 — AI budget + platform usage (wave 75)

- AI gains a Budget tab and Operations > Platform gains
  platform usage totals: three previously unwired operations
  wired end-to-end — GET /api/v1/ai/budget (`ai.usage.view`),
  PUT /api/v1/ai/budget (`ai.budgets.manage` + fresh step-up,
  prompted and retried once; exact backend RBAC guard keys)
  and GET /api/v1/admin/usage (`usage.view`; the handler
  additionally requires platform admin). The Budget tab shows
  configured/effective caps, recorded UTC day/month token and
  reported-cost usage, remaining headroom, blocked attempts,
  guardrail counters, usage by operation and recent decisions;
  null caps render as uncapped and unreported cost as unknown,
  never $0. Editing is a full replacement (enabled kill
  switch, token/cost caps, fallback models/attempts) and
  refreshes only after server confirmation; a manage-only
  session without the view key fetches nothing and never edits
  blind. Platform usage shows 7/30/90-day aggregate totals
  only, with storage bytes and server-named missing dimensions
  shown as not measured, never zero. Staff figures are
  live-only and never cached. Denominator 508/688 -> 511/688
  wired. Manifest still only INTERNET + USE_BIOMETRIC,
  cleartext off. No GitHub release for this wave (daily
  release cadence; v0.69.0 was published 2026-12-31 Tehran).

## 0.75.0 — Platform-admin erasure + dead-letter (wave 74)

- Operations gains a Platform tab for platform administrators:
  five previously unwired operations wired end-to-end —
  GET/POST /api/v1/admin/erasure-requests and POST
  .../{id}/execute + .../{id}/reject (`data.erasure.admin`,
  exact backend RBAC guard key; the handler additionally
  requires platform admin and every mutation a fresh step-up,
  prompted and retried once) and GET /api/v1/admin/dead-letter
  (`usage.view` + platform admin). Each section renders and
  fetches only with its own key; without either, nothing is
  loaded. Creating a request needs the exact server phrase
  ERASE SUBJECT DATA plus a verified-request reason and only
  starts cooling-off; executing is destructive, needs a typed
  ERASE confirmation, and forcing it before cooling-off
  elapses needs a reason; rejecting needs confirmation.
  Server refusals are shown verbatim and lists refresh only
  after server confirmation. Subject ids and reasons are staff
  PII, live-only and never cached. Dead-letter counts name
  unavailable sources as unknown, never zero. Denominator
  503/688 -> 508/688 wired. Manifest still only INTERNET +
  USE_BIOMETRIC, cleartext off. No GitHub release for this
  wave (daily release cadence; v0.69.0 was published
  2026-12-31 Tehran).

## 0.74.0 — Customer payments + purchased services (wave 73)

- Billing now shows your real payment history and everything you
  purchased: two previously unwired operations wired end-to-end —
  GET /api/v1/customer/payments and GET /api/v1/customer/services
  (both `customer.billing.view`, exact backend RBAC guard key;
  without it nothing is fetched). The Payments tab lists your own
  payments newest first with the canonical lifecycle state —
  pending, successful, failed, expired, partially refunded or
  refunded — filterable per state and paged with Load more; the
  raw provider status stays visible for support reference, and a
  pending payment is never shown as paid (the provider webhook
  remains the confirming record). The new Services tab lists
  purchased services — subscriptions plus paid one-time orders —
  with real catalog titles, tiers and prices, access/dunning
  state and renewal dates; when the server flags an upgrade as
  available it opens the subscription manage sheet from the
  previous wave. Both lists are live only and never cached
  (provider payment/subscription ids stay out of local storage).
  Denominator 501/688 -> 503/688 wired. Manifest still only
  INTERNET + USE_BIOMETRIC, cleartext off. No GitHub release for
  this wave (daily release cadence; v0.69.0 was published
  2026-12-31 Tehran).

## 0.73.0 — Billing subscription actions (wave 72)

- Your own subscriptions can now be managed from Billing:
  four previously unwired operations wired end-to-end —
  GET /api/v1/customer/billing/subscriptions/{id}/upgrade-options
  (`customer.billing.view`) and POST .../upgrade, .../plan-change
  and .../cancel (`customer.billing.manage`, exact backend RBAC
  guard keys). Manage appears only on live data with the view
  permission; without manage permission the options are read-only
  and nothing can be posted. Upgrade options are priced from the
  real catalog with the server's proration estimate labelled as an
  estimate; a tier whose card billing is not activated yet
  (provider not ready — Paddle catalog sync / keys pending, the
  honestly disabled state) shows that state and cannot be chosen.
  Plan change lists the other tiers of the same service in the
  same billing period (downgrades included) from the public
  catalog. Every action asks for confirmation first (proration
  timing for upgrade/plan change; end-of-period vs immediate for
  cancel), server refusals show verbatim, and the billing list
  refreshes only after the server confirms — the provider webhook
  remains the confirming record, never a client-side success.
  Crypto (non-card) subscriptions show the honest not-self-serve
  note with no actions. Subscription cards now show the real
  plan/provider and any scheduled cancellation. Denominator
  497/688 -> 501/688 wired. Manifest still only INTERNET +
  USE_BIOMETRIC, cleartext off. No GitHub release for this wave
  (daily release cadence; v0.69.0 was published 2026-12-31
  Tehran).

## 0.72.0 — Workspace creation (wave 71)

- A new workspace can be created from Settings: one previously
  unwired operation wired end-to-end — POST /api/v1/workspaces
  (`workspace.create`, verified in the backend RBAC guard; the
  customer role is denied this key server-side, so customers
  never see the create control, and with a single workspace they
  see no workspace section at all, as before). Name is required
  (1–120 characters); slug is optional and derived from the name
  by the server when left blank, with the server's slug rules
  mirrored in the form. Server refusals — a taken slug (409), a
  reserved slug, an invalid name — show verbatim inside the
  dialog, which stays open so the slug can be fixed. The list
  refreshes only after the server confirms; creation does not
  move the session, so the app then asks explicitly whether to
  switch to the new workspace (where the creator is owner) or
  stay. The customer/ops PUT+DELETE pairs suggested for this
  wave were already wired through the generic ops editor, so
  workspace creation was the next coherent unwired slice.
  Denominator 496/688 -> 497/688 wired. Manifest still only
  INTERNET + USE_BIOMETRIC, cleartext off. Payments untouched.
  No GitHub release for this wave (daily release cadence;
  v0.69.0 was published 2026-12-31 Tehran).

## 0.71.0 — Order editing (wave 70)

- Draft and pending-payment orders can be edited from the order
  detail page: one previously unwired operation wired end-to-end
  — PATCH /api/v1/orders/{id} (orders.update). PATCH is a full
  replace server-side, so the app resends the current service,
  plan and selected add-ons unchanged (nothing is wiped) while
  requirements and the closed customization field set (theme,
  template, timeline, content readiness, brand colors,
  languages, goals, notes) are editable; the server reprices.
  Saving a draft keeps it a draft unless the customer chooses
  to submit; saving a pending order resubmits it and generates
  a new agreement snapshot to review and accept (staff cannot
  submit another customer's order, so they only edit drafts).
  Orders with an accepted agreement or issued invoice, and
  paid/completed/cancelled orders, show no edit control —
  matching the server, whose refusals still show verbatim.
  View-only (orders.view) sessions see no edit control.
  Denominator 495/688 -> 496/688 wired. Manifest still only
  INTERNET + USE_BIOMETRIC, cleartext off. Payments untouched.
  No GitHub release for this wave (daily release cadence;
  v0.69.0 was published 2026-12-31 Tehran).

## 0.70.0 — KPI definitions list + dashboard detail (wave 69)

- Inactive KPIs are visible and manageable again, and a single
  dashboard can be inspected fresh: two previously unwired
  operations wired end-to-end — all KPI definitions
  (GET /api/v1/kpis, kpi.view; active AND inactive, ordered by
  key, limit-bounded at 200 with an honest "showing X of Y"
  when the workspace has more) and dashboard detail
  (GET /api/v1/bi/dashboards/{id}, kpi.view; fetched only when
  tapped, showing visibility, metrics, filters, owner and
  timestamps exactly as the server returns them; a private
  dashboard of another user 404s and that error is shown
  verbatim). KPI values are active-only server-side, so before
  this wave deactivating a KPI made it vanish from the app with
  no way back; the new "All KPI definitions" section shows its
  status and, with kpi.manage, re-activate / edit / delete
  through the existing PATCH/DELETE, refreshing only after the
  server confirms. View-only (kpi.view) sessions see statuses
  and dashboard detail but no mutation controls; sessions
  without kpi.view fetch nothing. Also fixes version drift:
  AppConfig.appVersion was still 0.68.0 against pubspec
  0.69.0+69 — now bumped in lockstep and pinned by a guard test
  (pubspec = appVersion = CHANGELOG heading). Denominator
  493/688 -> 495/688 wired. Manifest still only INTERNET +
  USE_BIOMETRIC, cleartext off. Payments untouched. No GitHub
  release for this wave (daily release cadence; v0.69.0 was
  published 2026-12-31 Tehran).

## 0.69.0 — BI/KPI editing and KPI history (wave 68)

- Dashboards, reports and KPI definitions are now editable, and
  KPI snapshot history is viewable: four previously unwired
  operations wired end-to-end — edit a dashboard
  (PATCH /api/v1/bi/dashboards/{id}, kpi.manage, owner only;
  name/visibility/metric selection prefilled, layout merged so
  unedited layout keys survive and filters is never sent), edit
  a report (PATCH /api/v1/bi/reports/{id}, kpi.manage, owner
  only; metrics/period/format/visibility/active prefilled, and
  emptying the cron field uses the server's explicit
  clear-schedule signal), edit a KPI (PATCH /api/v1/kpis/{id},
  kpi.manage; name/description/formula/unit/direction/target/
  warning/period/active prefilled), and KPI history
  (GET /api/v1/kpis/{id}/history, kpi.view; real persisted
  snapshots newest-first, fetched only when expanded, missing
  periods render unavailable, never zero). All three PATCHes
  are COALESCE server-side — omitted/null means unchanged — so
  only fields the user actually changed are sent; a KPI
  target/warning threshold cannot be cleared once set and the
  dialog says so instead of silently keeping it. View-only
  (kpi.view) sessions see no edit/delete/create controls.
  Denominator 489/688 -> 493/688 wired. Manifest still only
  INTERNET + USE_BIOMETRIC, cleartext off. Payments untouched.

## 0.68.0 — Lead completion: create, delete, intelligence, bulk edit (wave 67)

- The wave-66 candidate (accounts/contacts contact-points) turned
  out to be already wired since wave 15, so this wave took the
  next coherent unwired staff slice from a fresh OpenAPI recount
  (688 operations): six operations wired end-to-end — manual lead
  creation (POST /api/v1/leads, leads.create; only business name
  required, blank optionals omitted), soft delete of a lead into
  trash (DELETE /api/v1/leads/{id}, leads.delete; confirmation
  first, server restore deadline shown, deep-linked detail
  navigates back to the list), intelligence profile editing
  (PUT /api/v1/leads/{id}/intelligence, intelligence.update;
  full-profile upsert, so the form echoes every unedited server
  field — evidence citations, revenue/team-size figures, postal
  code — and overrides only what it edits), adding an analysis
  point (POST /api/v1/leads/{id}/analysis-points,
  fields.lead.ai.update), and atomic bulk edit for leads and
  accounts (POST /api/v1/leads/bulk-update leads.bulk_update,
  POST /api/v1/accounts/bulk-update accounts.bulk_update). Bulk
  edit always dry-runs on the server first and shows the exact
  per-item preview; applying is a separate explicit step, and a
  validation failure on any record writes nothing (server
  messages verbatim). The lead bulk-edit tag picker fetches only
  with tags.view. View-only sessions see no mutation controls
  and fetch nothing extra. PUT /leads/{id}/tags/{tag_id} was
  deliberately not wired: it is byte-for-byte the same
  idempotent assign as the already-wired POST. Denominator
  483/688 -> 489/688 wired. Manifest still only INTERNET +
  USE_BIOMETRIC, cleartext off. Payments untouched.

## 0.67.0 — Task detail, edit, trash and restore (wave 66)

- Staff tasks now go beyond list/create/complete, and soft-deleted
  records are recoverable from the app: eight previously unwired
  operations wired end-to-end — fresh task detail
  (GET /api/v1/tasks/{id}), edit title/notes/due date and
  complete/reopen (PATCH /api/v1/tasks/{id}; only changed fields
  are sent, assignee/lead reassignment is not offered), move a
  task to trash (DELETE /api/v1/tasks/{id}; the confirmation shows
  the server-reported restore deadline), the workspace Trash tab
  (GET /api/v1/trash with entity-type filter and load-more; the
  restore window in days comes from the server, never hardcoded),
  and restore for tasks, leads, accounts and contacts
  (POST /api/v1/{tasks,leads,accounts,contacts}/{id}/restore).
  Exact backend permissions: detail tasks.view, edit
  tasks.update, delete/restore task tasks.delete, trash list
  trash.view, restore lead/account/contact
  leads/accounts/contacts.delete — a restore button appears only
  with that entity's delete permission, a view-only session gets
  no mutation controls, and without the gating permission the app
  fetches nothing. PATCH sends no If-Match header (ApiClient has
  no per-request header support; the server treats it as
  optional). Server errors surface verbatim, including an expired
  restore window (409). Denominator 475/688 -> 483/688 wired
  (string-literal floor, true wired higher via generic call
  sites). Manifest still only INTERNET + USE_BIOMETRIC, cleartext
  off. Payments untouched.

## 0.66.0 — B2B RFQ creation, invites and quotations (wave 65)

- B2B commerce now trades, not just lists: six previously
  unwired operations wired end-to-end — create an RFQ as buyer
  (POST /customer/b2b/rfqs; draft or open, line items in
  milli-units, optional budget/currency/delivery/deadline,
  invite verified directory suppliers at creation), fresh RFQ
  detail (GET /customer/b2b/rfqs/{id}), invitation list
  (GET .../invites; suppliers only ever see their own), invite
  another verified supplier while draft/open
  (POST .../invites), submit or draft a priced quotation as an
  invited supplier while the RFQ is open
  (POST .../quotations; unit prices in minor units, lead time,
  terms), and the verified directory profile detail
  (GET /customer/b2b/directory/{id}). Reads need
  `customer.b2b.view`; every mutation and lifecycle action now
  needs the exact backend `customer.b2b.manage` key — a
  view-only session sees no trading controls and the app does
  not even fetch the caller's businesses for pickers. Payload
  builders mirror the server validation (title/items/supplier
  limits, open-needs-a-supplier, no self-invite, ISO currency)
  and server errors surface verbatim. Denominator 469/688 ->
  475/688 wired (OpenAPI grew to 688 with wave 64's Google
  exchange; string-literal floor, true wired higher via
  generic call sites). Manifest still only INTERNET +
  USE_BIOMETRIC, cleartext off. Payments untouched.

## 0.65.0 — Native Google sign-in (wave 64)

- "Continue with Google" now completes inside the app on Android
  and iOS (backend ADR 0064): the app generates a PKCE pair,
  persists the verifier in secure storage with a 10-minute expiry,
  and opens the backend start URL in the system browser (never an
  in-app webview). The backend redirects back to
  `tech.leadtend.app://auth` with a one-time code (64 hex, 2-minute
  expiry, single-use) or a stable error code; the app exchanges
  code + verifier for the same login response as password sign-in,
  session/MFA-challenge cookie captured exactly like login.
  Google is only the first factor: MFA accounts land in the
  existing authenticator step. Deep links are honored only while a
  flow this app started is pending — spoofed, stale, or malformed
  links show an honest unverified error and are never exchanged.
  Error callbacks show specific guidance (including link_required:
  sign in with email + password, then link Google under Account &
  security). Windows keeps an honest fallback dialog offering the
  website instead of starting a flow that cannot return. New
  dependencies: app_links (deep links; Android
  `flutter_deeplinking_enabled=false` so go_router never routes the
  custom scheme) and crypto (SHA-256). Manifest still only
  INTERNET + USE_BIOMETRIC, cleartext off. Real Google
  account/device completion remains the owner's on-device test.

## 0.64.0 — Android UI/UX flagship + customer onboarding (wave 63)

- New customer onboarding ("Get set up" in My Business, route
  /my-business/onboarding): all nine previously unwired
  /customer/onboarding operations wired end-to-end — state
  with the server progress engine (steps, next actions,
  offers, labelled timeframe estimate), email OTP request +
  verify (code by mail, never returned or stored), phone
  capture with the server's honest SMS state (not configured
  today: stored, not verified, never a faked text), phone
  OTP request + verify, exact-match business lookup
  ("Is this your business?", public facts only), business
  claim (candidate claims resend the lookup fields so the
  server re-matches; manual claim supported; ownership stays
  pending until business verification) and needs/goals/
  timeframe capture returning matched service offers.
  Fetching needs `customer.onboarding.view` (no permission,
  no tile, no fetch); every mutation needs
  `customer.onboarding.manage`. Own email/phone are live-only
  and never cached. Denominator 459/687 -> 468/687 wired
  (string-literal floor).
- Android UI/UX flagship pass (defect-hunt first): the
  Android/iOS system font-size setting is no longer discarded
  (in-app text size multiplies it); both color schemes now
  specify every container/inverse/error/tertiary role (FABs,
  tonal buttons, snackbars, badges, tooltips and pickers no
  longer fall back to Material lavender); status-chip and
  segmented-button text use tint-safe shades passing 4.5:1
  on their tints (measured, test-gated); the unread badge
  renders on the phone bottom bar and in a sectioned More
  sheet; staff primary phone destinations are Home, CRM,
  Operations, Activity; Explore tiles/carousel grow with
  text scale; Billing tabs scroll; 60 dropdowns expand so
  long labels cannot overflow dialogs; settings text-size
  selector scrolls; non-interactive scope/event chips became
  plain tags; empty API-key/webhook states gained create
  actions; three popup menus and the approval checkbox got
  identity labels; predictive back opted in. Manifest still
  only INTERNET + USE_BIOMETRIC, cleartext off. Payments
  untouched.

## 0.63.0 — CRM saved views (wave 62)

- Six previously unwired saved-view operations wired
  end-to-end for staff in the CRM records hub, fetching only
  with `crm.views.view` (shared views plus own private
  views; another user's private view answers 404 and is
  never revealed): list with record-type filter (GET
  /crm/views), create (POST /crm/views; name 1–120, private
  or shared, filters/columns/sort from the backend's exact
  per-entity allowlists, max 50 views per owner and record
  type), fresh single-view detail (GET /crm/views/{id}),
  edit (PATCH /crm/views/{id}; record type and owner
  immutable), delete (DELETE /crm/views/{id}) and make
  default (POST /crm/views/{id}/default; owner only, one
  default per record type). Writes need `crm.views.manage`;
  shared writes additionally need manage at all scope, so
  the Shared option and edit/delete on others' shared views
  render only at all scope — the server remains the
  boundary and its 403/404/409/422 messages show verbatim.
  No step-up: the backend does not gate saved-view writes.
  Export now offers a saved-view picker (only with
  `crm.views.view`) that sends `view_id` so the server
  resolves the view's filters for the download. View
  definitions carry no record data and are never cached on
  device. Payments untouched.

## 0.62.0 — CRM custom fields, timeline and export (wave 61)

- Ten previously unwired CRM completeness operations wired
  end-to-end for staff, each section fetching only with its
  exact backend permission: custom-field definitions
  (GET/POST /crm/custom-fields, PATCH
  /crm/custom-fields/{id}, POST .../archive and
  .../unarchive; list needs `crm.custom_fields.view`, schema
  writes `crm.custom_fields.manage` plus a fresh step-up —
  a `step_up_required` answer prompts for password/TOTP and
  retries once; key/entity/type immutable, archive keeps
  stored values), per-record values on the lead, account and
  contact detail pages (GET/PUT /crm/custom-fields/values;
  read needs `crm.custom_fields.view` + entity view, write
  additionally entity update, complete typed set with null
  clearing and required enforced by the server), unified
  record timeline (GET /crm/timeline with kind filter and
  offset paging; `crm.timeline.view` + entity view), and
  permission-scoped list export (POST /crm/export CSV/JSON
  with custom-field columns, `crm.export` + entity view +
  step-up, server row/truncation headers surfaced honestly,
  file handed to the share sheet only) with its append-only
  ledger (GET /crm/exports). Staff record data and export
  files are never cached or stored on device. Payments
  untouched.

## 0.61.0 — webhooks (wave 60)

- Eight previously unwired webhook-endpoint operations wired
  end-to-end in Profile, rendered only with `developer.view` or
  `developer.manage` (the list and delivery logs fetch only with
  `developer.view`; a manage-only session sees an honest notice
  and can still create): list (GET /webhook-endpoints), create
  (POST /webhook-endpoints with name 1–120, HTTPS URL on the
  default port, event types from the server's closed catalog),
  edit/enable/disable (PATCH /webhook-endpoints/{id};
  re-enabling resets the failure counter server-side), delete
  (DELETE /webhook-endpoints/{id}, deliveries cascade), rotate
  signing secret (POST /webhook-endpoints/{id}/rotate-secret
  with 0–72h grace), test ping
  (POST /webhook-endpoints/{id}/test, enabled endpoints only),
  delivery log with status filter
  (GET /webhook-endpoints/{id}/deliveries) and replay of dead
  deliveries (POST .../deliveries/{delivery_id}/replay). Every
  mutation needs `developer.manage` plus a fresh step-up
  server-side; a `step_up_required` answer prompts for
  password/TOTP and retries once. A created or rotated signing
  secret is shown exactly once (copy/share sheet) and then
  dropped — never cached, logged or stored. When the server has
  no signing key configured its 503 is shown honestly, never
  faked. Payments untouched.

## 0.60.0 — two-factor authentication (wave 59)

- Six previously unwired MFA operations wired end-to-end.
  Management lives in Profile for every signed-in account (the
  backend gates it on authentication only, own account, no
  workspace permission): status (GET /auth/mfa, including the
  honest not-configured state when the server has no MFA key),
  enroll (POST /auth/mfa/enroll, fresh step-up required, secret
  and setup link shown exactly once), verify
  (POST /auth/mfa/enroll/verify, recovery codes shown once),
  disable (POST /auth/mfa/disable) and recovery-code
  regeneration (POST /auth/mfa/recovery-codes), the last two
  with password-or-code proof. Sign-in now completes the second
  factor: a `mfa_required` login answer collects an
  authenticator or recovery code and posts it to
  POST /auth/login/mfa (challenge cookie, attempt-capped
  server-side). A wrong-code 401 no longer clears cookies or
  signs the user out — proof failures keep the session and the
  login challenge alive for retry. Secrets and recovery codes
  are never cached, logged or stored. Payments untouched.

## 0.59.0 — API keys (wave 58)

- Five previously unwired API-key operations wired end-to-end
  in Profile, rendered only with `developer.view` or
  `developer.manage` (the list fetches only with
  `developer.view`; a manage-only session sees an honest notice
  and can still create): list metadata (GET /api-keys), create
  (POST /api-keys with name, scopes from the server's closed
  catalog, expiry 1–365 days, rate limit 10–10000/min), rotate
  (POST /api-keys/{id}/rotate with 0/24/72h grace), revoke
  (POST /api-keys/{id}/revoke, terminal) and delete
  (DELETE /api-keys/{id}, usage history cascades). Every
  mutation needs `developer.manage` plus a fresh step-up
  server-side; a `step_up_required` answer prompts for
  password/TOTP and retries once. A created or rotated secret
  is shown exactly once (copy/share sheet) and then dropped —
  never cached, logged or stored. Responses are flat, verified
  in the backend handler. Payments untouched.

## 0.58.0 — data rights (wave 57)

- Five previously unwired data-rights operations wired
  end-to-end in Profile privacy, rendered only with
  `data.export` (nothing fetched without it): status
  (GET /data-rights/status), export bundle
  (POST /data-rights/export, own or workspace scope,
  JSON/CSV), and erasure request create/cancel/execute
  (POST /data-rights/erasure-requests[/{id}/cancel|execute]).
  Export and every erasure mutation require a fresh
  step-up server-side; a `step_up_required` answer prompts
  for password/TOTP and retries once. The export bundle
  contains personal data: it goes straight to the platform
  share sheet and is never cached or logged. Erasure needs
  the exact typed confirmation phrase, runs through the
  server cooling-off period (execute appears only after it
  elapses and stays server-enforced), and shows the
  legal-hold records preserved anonymized. Account erasure
  blocked by owning a shared workspace is shown honestly.
  Payments untouched.

## 0.57.0 — bookings depth (wave 56)

- Thirteen previously unwired booking operations wired
  end-to-end in the staff Bookings tab, now segmented into
  Bookings / Catalog / Waitlist (catalog and waitlist fetch
  only when their segment is selected): booking statistics
  (GET /bookings/stats, honest null no-show rate), hosts
  (GET/POST /bookings/hosts, PUT /bookings/hosts/{id}),
  event types (GET/POST /bookings/event-types,
  PUT /bookings/event-types/{id}), busy blocks
  (GET/POST /bookings/hosts/{id}/busy-blocks,
  DELETE .../busy-blocks/{block_id}, manual blocks only),
  the staff waitlist (GET /bookings/waitlist with status
  filter and pagination), and attendance marking
  (POST /bookings/{id}/complete and /no-show, confirmed
  bookings only). Reads need bookings.view, writes
  bookings.manage; the backend additionally requires the
  platform workspace (catalog writes platform-admin)
  server-side and its refusals surface verbatim. Responses
  are flat, host/event-type/busy-block lists are bare arrays
  (verified in the handlers). Calendar-sync credentials are
  write-only server-side and are never entered in the app:
  saving a host omits them (absent keeps the stored secret)
  and round-trips the sync provider/username. Waitlist
  names/emails are visitor PII: live-only, never cached.
  Payments untouched.

## 0.56.0 — mail delivery ledger (wave 55)

- Four previously unwired operations: the platform mail
  delivery ledger in Operations (GET /mail-outbox behind
  mail.view with status filter, per-status summary and the
  honest SMTP/encryption configuration state), dispatch and
  per-row retry (POST /mail-outbox/dispatch and
  /mail-outbox/{id}/retry behind mail.manage), and the step-up
  re-authentication flow those mutations require
  (POST /auth/step-up: a step_up_required answer prompts for
  password or authenticator code and retries once). The backend
  additionally requires the platform workspace server-side;
  responses are flat (verified in the handler). Recipient
  addresses are staff PII: live-only, never cached, and a
  session without mail.view fetches nothing. Payments
  untouched.

## 0.55.0 — real notification inbox (wave 54)

- Four previously unwired operations wired end-to-end: the
  signed-in user's own notification inbox (GET /notifications
  with All/Unread filter and offset pagination, GET
  /notifications/unread-count driving a navigation badge, POST
  /notifications/{id}/read on tap, POST /notifications/read-all).
  The backend gates all four on authentication only and scopes
  rows to the session user (handler predicate + RLS), so there
  is no permission key and no other user's inbox is reachable;
  responses are flat objects (verified in the handlers, no
  envelope) and read state/totals always follow the server.
  Known web link paths map to app routes; unknown paths do not
  navigate. The derived records timeline stays below the inbox.
  Live-only, never cached; payments untouched.

## 0.54.0 — decision maker, forecast & legal evidence (wave 53)

- Three previously unwired operations, each gated on its exact
  backend RBAC key and fetching nothing without it: contact
  decision-maker flag/role (PATCH /contacts/{id}/decision-maker,
  contacts.update), opportunity forecast inputs (PATCH
  /opportunities/{id}/forecast, opportunities.update; blank
  inputs stay unchanged, unknown service codes refused verbatim)
  and per-user legal evidence (GET /admin/users/{id}/evidence,
  legal.consent.view with workspace-wide scope in the UI plus
  the server's platform-admin gate; audited read, confirm step,
  refusal verbatim). The plain contact/opportunity responses do
  not carry decision-maker or forecast values, so current values
  are shown only as the server reports them after a save —
  never guessed. Customers see and fetch nothing extra;
  payments are untouched.

## 0.53.0 — staff commerce & catalog actions (wave 52)

- Five previously unwired operations, each gated on its exact
  backend RBAC key and fetching nothing without it: staff order
  status transitions (POST /orders/{id}/status, orders.manage;
  only server-allowed transitions render, optional decision
  note, confirm step, refusal verbatim), quote guardrail check
  (POST /pricing-config/check, pricing.view; violations listed
  verbatim, nothing sent or stored), marketed-services catalog
  (GET /services, services.view; searchable, pricing model
  types only — no prices exist there), printable proposal
  (GET /proposal-drafts/{id}/print, proposals.view; readable
  text plus copyable verbatim HTML) and analysis-point delete
  (DELETE /leads/{id}/analysis-points/{point_id},
  fields.lead.ai.update; confirm step). Customers see and fetch
  nothing extra; payments are untouched.

## 0.52.0 — tag management & media library (wave 51)

- New staff Tags & media destination (`/crm/library`) wiring
  five previously unwired operations, each gated on its exact
  backend RBAC key and fetching nothing without it: tag detail
  (GET /tags/{id}, tags.view; fresh fetch on tap with lead
  count), rename/recolor (PATCH /tags/{id}, tags.manage; only
  provided fields sent, blank color keeps the current one
  because the server cannot clear a color, 409 duplicate name
  verbatim), delete tag (DELETE /tags/{id}, tags.manage;
  confirm step, lead assignments cascade), global media library
  (GET /media, media.view with workspace-wide scope; kind/
  license filter and load-more, URLs shown as copyable text
  only) and add media asset (POST /media, media.manage with
  workspace-wide scope; reference URL with provenance and
  license status, duplicate URL 409 verbatim). The tag list
  (GET /tags) pages with load-more. View-only sessions see the
  lists with no manage actions; customers see and fetch
  nothing extra.

## 0.51.0 — lead lifecycle (wave 50)

- Lead lifecycle wiring five previously unwired operations, each
  gated on its exact backend RBAC key and fetching nothing
  without it: duplicate candidates (GET /leads/duplicates,
  leads.duplicates.view; review-only pairs with score/reasons
  and scan counters, no merge action exists or is offered,
  load-more raises the limit), CSV import (POST /leads/import,
  leads.import; paste-CSV with documented headers, confirm step,
  verbatim created/skipped/errors report, duplicates skipped
  never overwritten), convert to account (POST
  /leads/{id}/convert, leads.convert; account + optional
  contact, lead kept unchanged, opportunity creation not offered
  here because it needs a pipeline stage), generate message
  draft (POST /leads/{id}/drafts/generate, ai.drafts.generate;
  awaiting approval, never sent automatically, do-not-contact
  403 verbatim) and generate proposal (POST
  /leads/{id}/proposals/generate, proposals.create; new draft
  version awaiting approval, never sent, 422 verbatim). Draft
  and proposal lists refresh only after server confirmation and
  only for sessions that may view them. Customers see and fetch
  nothing extra.

## 0.50.0 — staff insights & global search (wave 49)

- New staff Insights destination (`/crm/insights`) wiring seven
  previously unwired read operations, each section gated on its
  exact backend RBAC key and fetching nothing without it:
  global search (GET /search, search.view; hits open only with
  the matching leads/accounts/contacts view key), revenue
  summary (GET /revenue/summary, revenue.view; potential /
  forecast / contracted / collected strictly separated, never
  summed), upcoming tasks (GET /tasks/upcoming, tasks.view;
  load-more raises the limit, the endpoint has no offset), geo
  summary (GET /geo/summary, geo.view; workspace counts only,
  no per-lead coordinates requested), relationship graph
  (GET /graph, graph.view; node counts by type + relationship
  list), discovery status (GET /discovery/status,
  discovery.view; read-only, no trigger) and integrations
  status (GET /integrations/status, integrations.view; status
  only, no secrets). Customers see and fetch nothing extra.

## 0.49.0 — lead detail depth (wave 48)

- Lead detail gains contact points (GET/POST
  /leads/{id}/contact-points, PATCH/DELETE
  .../contact-points/{point_id}; view needs
  fields.lead.contact.view, writes fields.lead.contact.update)
  with add/edit/make-primary/delete, media references (GET/POST
  /leads/{id}/media, DELETE .../media/{media_id}; media.view /
  media.manage) shown as copyable text URLs only — the app never
  fetches or renders the remote asset — and per-attribute data
  provenance (GET /leads/{id}/provenance,
  fields.lead.provenance.view). Write-only sessions see an honest
  notice, can still add, and fetch nothing; customers see and
  fetch nothing extra.
- Analysis jobs on the lead page open a detail dialog
  (GET /analysis-jobs/{job_id}, ai.analysis.view) with status,
  attempts, model, timestamps, last error and a capped result
  summary, fetched only on tap.
- Displayed app version corrected to 0.49.0 (AppConfig was stale
  at 0.47.0 while pubspec shipped 0.48.0).

## 0.48.0 — negotiation depth (wave 47)

- Lead detail negotiation section gains the session summary
  (GET .../negotiation/session, negotiation.view; 404 shown as an
  honest "no session yet" and reading never creates one), an
  explicit Start session action (POST .../session,
  negotiation.update), event recording (POST .../events,
  negotiation.update; operator note / lead reply / objection —
  internal record, sends nothing), negotiation assist
  (POST .../assist, negotiation.update; server-computed objection
  suggestions plus a draft in the approval queue, never sent), and
  rehearsal simulation (POST .../simulate, negotiation.view;
  labelled simulation, not persisted as conversation).
- New Negotiation board destination (GET /negotiation/board,
  negotiation.view) with per-stage count chips, stage filter,
  load-more pagination and stale-response guard; opening a lead
  from the board additionally needs leads.view. Customers and
  sessions without these permissions see and fetch nothing extra.

## 0.47.0 — account relationships + coverage enqueue (wave 46)

- Accounts tab gains relationship filter chips (All, Prospect,
  Customer, Partner, Vendor, Competitor, Other) wiring
  GET /accounts/by-relationship (accounts.view) with load-more
  pagination; the account detail gains a Relationship section
  wiring PATCH /accounts/{id}/relationship (accounts.update).
  The plain account response does not carry the relationship
  type, so the detail says "not reported" instead of guessing
  until the server reports one. Search stays on the All view
  because the filtered endpoint has no search parameter.
- AI Analysis tab gains an "Enqueue missing/stale" action wiring
  POST /analysis-coverage/enqueue (analysis_coverage.manage,
  idempotent sweep), reporting the server's exact inserted and
  requeued counts; it works without the coverage view permission.
  Customers and sessions without these permissions see and fetch
  nothing extra.

## 0.46.0 — staff lead bulk actions (wave 45)

- New multi-select mode on the Leads page wiring 3 previously
  unused API operations: bulk assign (leads.bulk_assign;
  assign to a workspace member or unassign), bulk tag
  (leads.bulk_tag; multi-select existing workspace tags), and
  purge expired coordinates (leads.purge_coordinates;
  workspace-wide, exact purged count reported). The assignee
  picker additionally needs team.view and the tag picker
  tags.view — without those keys nothing is fetched and an
  honest notice is shown. Customers and sessions without
  these permissions see no selection UI and fetch nothing.

## 0.45.0 — lead intelligence & sharing (wave 44)

- New permission-gated sections on the lead detail page wiring
  8 previously unused API operations: next best action and
  context export (intelligence.view; export loads on tap and
  can be copied verbatim as JSON), shareable analysis link
  (leads.share_analysis; create/rotate with optional expiry,
  regenerate, revoke — creating a link sends nothing to
  anyone, the full link is shown once at creation for staff
  to copy), and per-lead analysis coverage
  (ai.analysis.view; requeue needs analysis_coverage.manage).
  Customers and sessions without these permissions see and
  fetch nothing.

## 0.44.0 — staff meetings + proposals (wave 43)

- New Operations Meetings tab (meetings.view; create/edit need
  meetings.manage) completing the meetings API group 3/3, and
  Proposals tab (proposals.view; create needs proposals.create,
  edit proposals.update) completing the proposals group 3/3:
  status-filtered lists with load-more pagination, create
  linked to a lead, account, contact or opportunity (meetings)
  or an opportunity, lead or account (proposals), and edit
  title, schedule/location or whole-USD amount/valid-until,
  status and notes. Record-only: creating or editing a meeting
  or proposal sends no invitation or message to anyone; a
  proposal status such as Issued only records what happened
  outside the app. Link IDs are create-only, matching the
  backend schema; clearing a field back to empty is not
  offered. Customers never see or fetch these tabs.

## 0.43.0 — staff conversations (wave 42)

- New Operations Conversations tab (conversations.view;
  create/record need conversations.manage) completing the
  conversations API group 4/4: status-filtered list with
  load-more pagination, create a conversation on a channel
  linked to a lead, account, contact or opportunity, open a
  conversation to read its recorded messages, and record a
  message after an explicit confirmation. Record-only:
  nothing is sent, and approving a message never sends it.
  Customers never see or fetch this tab.

## 0.42.0 — staff contracts (wave 41)

- New Operations Contracts tab (contracts.view; create/edit need
  contracts.manage) completing the contracts API group 3/3:
  status-filtered list with load-more pagination, create a
  contract linked to an opportunity, lead or account, and edit
  title, whole-USD value, status, pricing model, service code,
  start/end dates and notes. Link IDs are create-only, matching
  the backend schema; clearing a field back to empty is not
  offered. Customers never see or fetch this tab.

## 0.41.0 — staff payments lifecycle (wave 40)

- New Operations Payments tab (payments.view; writes need
  payments.manage) with three lazy segments. Recorded payments:
  list with status filter and record a payment against a contract
  picked from the real contracts list (contracts.view; without it
  the tab says so and loads nothing). Checkout ledger: provider
  payments, subscriptions and the unreconciled count.
  Unreconciled: pending provider webhook events with confirmed,
  idempotent reprocess showing the server note verbatim.
- The checkout ledger and unreconciled segments are
  platform-admin only on the server; other staff see the server's
  refusal verbatim instead of a hidden tab. Card checkout remains
  disabled until a provider is approved for LeadTend products —
  recording a payment never charges anyone. Contract create/edit
  arrives in the next wave; this wave only reads contracts for
  the picker.

## 0.40.0 — staff invoice lifecycle (wave 39)

- The Operations Invoices tab now covers the full staff invoice
  lifecycle against the backend contract (payments.view reads,
  payments.manage writes): create a draft with line items, open
  the detail with items and totals, edit a draft (full replace),
  patch notes, delete a draft, move status through the server
  state machine (draft/sent/unpaid/overdue/paid/void, paid and
  void terminal), send to the customer (rotates the share link,
  emails when mail is configured, and shows the server-reported
  email outcome verbatim), and open the printable HTML document
  exactly as the server produces it — shared as HTML, never
  dressed up as a PDF.
- Only drafts can be edited or deleted and order-linked invoices
  stay locked to their order; the server's refusal is shown
  verbatim. Card checkout remains disabled until a payment
  provider is approved for LeadTend products.

## 0.39.0 — business migration server import, contacts & invoices

- The migration center now imports for real against the backend
  contract (ADR 0052): pick contacts/customers/products/inventory/
  accounting/invoices, download the CSV template, upload CSV or
  XLSX, preview every row (create/update/skip/error with reasons)
  before committing, choose skip-or-update for duplicates
  (re-importing the same file is idempotent), export current data
  back to CSV, and see the audit history of past imports. When the
  backend is unreachable the page says so honestly instead of
  claiming an import happened.
- New Contacts & invoices section: your own contacts, customers and
  suppliers, sales invoices with draft/issued/paid/overdue states,
  and a receivables summary (outstanding, overdue, paid, collection
  rate — "—" when nothing is collectable yet, never a fake zero).
- KPI page gains customers/contacts, receivables outstanding,
  collection rate and imported-records cards from the server KPI
  blocks; missing blocks render "—", not zero.

## 0.38.0 — SaaS UI/UX wave, slice B (wave 38)

- Premium KPI presentation everywhere KpiCard renders (customer
  dashboard, My Business KPIs, billing, CRM/BI): gradient surface,
  icon chip, tabular figures, and optional real-data affordances —
  a measured delta chip (direction + good/bad semantics, never
  color-only), a sparkline drawn only from a real series of two or
  more points, and a footer slot (profile completion meter). The
  dashboard order-value card shows the monthly spend sparkline and
  last-month-vs-previous delta from the customer's own orders;
  profit shows its real margin, inventory flags real low stock,
  expenses show their real share of revenue. Absent data stays
  absent — no invented trends.
- One card system across customer surfaces: LtListCard (icon chip,
  title/subtitle, trailing price/status, press feedback, >=56dp
  row) now backs orders, My Services, billing records, upcoming
  meetings, activity, support legal documents, pricing rows,
  releases and roadmap; LtActionTile quick-action grid on the
  dashboard; My Business hub tiles and booking cards (real
  calendar date block) are premium cards; outstanding-balance
  heroes on dashboard/activity.
- Marketing polish from real catalog data only: service cards with
  group eyebrow, discount chip, price/period and View-plans
  affordance; plan tier cards with selected ring, recommended hero
  wash and a selected-plan price summary; article cards with
  category/date/reading-time and Read-article affordance; What's
  New hero on Updates; welcome brand panel and auth scaffold get
  the emerald hero treatment, submit buttons show progress state
  in semantics.
- States: skeleton KPI grid on dashboard/billing/KPI loading (no
  layout jump), compact empty states inside cards, clear-filters
  actions on orders, book/support actions on empty bookings, and
  LtRefresh pull-to-refresh with a semantics label on dashboard,
  My Business, KPIs, orders, My Services, billing tabs, bookings,
  support, services, blog/updates, profile and activity.
- Accessibility: semantics labels on new icon-led actions, delta
  chips state improving/needs-attention in words, progress meters
  announce real percents, addon steppers name the addon, profile
  fields gain icons/autofill/focus order, KPI grid extent is
  text-scaled so 2x text makes room instead of overflowing
  (widget-tested).

## 0.37.0 — customer features, UI/UX & marketing (wave 37)

- Direction change (2026-12-28): customer-facing features, UI/UX and
  marketing ahead of further staff API slices. Public Explore now
  ends with a three-step How-it-works strip, the official
  @leadtendtech social card (Instagram/Facebook/X) and book/support/
  industries/about conversion actions; featured service cards show
  the real tagline, a bookmark toggle and an honest "See plans"
  instead of a blank price. About gains the same social card plus
  services/how-it-works/FAQ/support links; FAQ gains book-a-call and
  how-it-works actions.
- Public search is complete end-to-end: explicit loading, error
  (with retry) and no-results states (never a blank page), a live
  result count, recent/suggested chips that fill the field, and
  recent-search recording from every result kind. "Popular right
  now" was an invented claim and is now "Suggested searches";
  likewise the dashboard's "Popular starting points" is now labelled
  by its real rule (catalog services not yet ordered), and article
  cards show only the server-published reading time instead of an
  invented "Quick read".
- Bookmarks: All/Services/Articles filters with real counts, share
  the saved list, and remove-all behind a confirmation. Pricing
  gains debounced search over name/tagline/group with an honest
  empty state and per-row bookmark toggles. Compare gains swap
  sides, share comparison and a same-service-on-both-sides notice.
  Compare also no longer crashes on phones (Expanded inside an
  unbounded Column threw a layout assertion at mobile width —
  caught by the new compare golden). Industries no longer silently truncates a group at eight — the
  remainder is counted and linked to the full catalog.
- Service catalog cards and the service detail app bar gain bookmark
  toggles; service detail also gains share and compare/pricing/FAQ/
  support next steps. Customer dashboard KPI cards drill down to
  orders/billing/profile when the session holds those permissions
  (plain read-only figures otherwise — no fake affordance), and
  quick actions gain permission-gated Bookings, Billing and Profile.
- Architecture: bookmarks, share and the social card moved to core
  (`core/bookmarks`, `core/domain/bookmark`, design-system public
  widgets) so explore/services/support/customer surfaces share them
  without cross-feature presentation imports or dependency cycles;
  the on-device storage key/format are unchanged, so existing
  bookmarks keep loading.
- KPIs: every KPI card now drills into its source surface
  (accounting, reports, inventory, marketing, orders, bookings),
  the full KPI page gains plain-language insights derived only from
  the server figures (low stock, negative profit, campaigns without
  leads, active orders/bookings) and a shareable KPI summary that
  names missing figures unavailable.
- Business migration center (`/my-business/migration`, hub entry):
  migrate customers/suppliers, products/inventory and accounting
  history from a previous system — published CSV templates
  (copy/share), file pick or paste, on-device parsing with quoted
  cells, per-line validation errors, unknown-column warnings and a
  row preview. Honest scope: the server import endpoint does not
  exist yet (issue #75, filed for the backend contract incl. KPI
  time-range/targets), so validated files hand off via support chat
  and the page says nothing was uploaded.
- Accessibility: quick-action tiles and tappable KPI cards expose
  real button semantics with labels. No new backend contract is
  consumed; everything renders from existing merged/live public and
  customer endpoints or honest unavailable/empty states. No mock
  data, no invented statistics or testimonials.
## 0.36.0 — booking administration

- Staff Bookings tab (Operations, gated by the real
  `bookings.view` / `bookings.manage` permissions) now
  manages bookings, not just lists them: confirm/decline a
  pending request, cancel with an optional reason, and
  reschedule into a slot the server currently offers
  (fetched from real public availability when the dialog
  opens) — transitions mirror the server state machine and
  every action is confirmed before it runs. Visitor/admin
  email notification outcomes from the server are shown on
  each booking, never assumed. Search and status filters
  over loaded bookings.
- Booking availability settings (`GET/PUT
  /bookings/settings`): configured/enabled, IANA timezone,
  working hours, slot/buffer/lead-time/horizon/hold with
  the server's validation ranges mirrored; turning
  "Configured" off clears admin settings back to
  env/unconfigured (warned in the dialog) and the
  effective source is shown honestly. Saving also needs
  platform-admin server-side; its error surfaces verbatim.
  All six remaining backend booking-admin operations are
  wired. Staff bookings are never cached offline.

## 0.35.0 — B2B commerce (customer)

- Customer B2B commerce (`/my-business/b2b`, issue #58):
  live stats, supplier directory with verified badges,
  RFQs, quotations, contracts, purchase orders and
  supplier relationships from the real
  `/api/v1/customer/b2b/*` contract (backend ADR 0048,
  migration 0066), plus the B2B event log. Lifecycle
  actions (open/close/decline/cancel RFQ, accept/withdraw
  quotation, accept/complete/dispute/cancel contract,
  issue/acknowledge/fulfill/cancel PO) confirm first and
  surface real server errors. The Intelligence B2B tab now
  links to the live surface instead of an unavailable
  state. No placeholder documents; empty states are honest.

## 0.34.0 — sender profiles

- Staff Sender profiles (`/crm/sender-profiles`, gated by
  the real `sender_profiles.view` /
  `sender_profiles.manage` permissions): display-identity
  profiles per channel (WhatsApp, Instagram, email) with a
  server-side channel filter, search over loaded profiles,
  default/active badges, profile URL, signature and
  created/updated dates; create/edit/delete with
  confirmation, edit is a full replace (warned in the
  dialog). Display identity only — never credentials — and
  nothing here sends a message, and the UI says so. A
  view-only session is read-only; a manage-without-view
  session fetches no list, sees an honest notice and can
  still create a profile. All four backend sender-profile
  operations are wired. Staff sender profiles are never
  cached offline.

## 0.33.0 — email domain checks

- Staff Email domain checks (`/crm/email-domain-checks`,
  gated by the real `email_domain_checks.view` /
  `email_domain_checks.manage` permissions):
  operator-recorded SPF/DKIM/DMARC status per sending domain
  (unknown/configured/missing/failed) with configured x/3,
  notes, checked/updated dates, search over loaded checks
  and the server checklist shown verbatim; record/edit is an
  upsert by domain with full-replace semantics (warned in the
  dialog), delete asks for confirmation. Statuses are
  recorded, not live-verified — nothing here changes DNS or
  sends mail, and the UI says so. A view-only session is
  read-only; a manage-without-view session fetches no list,
  sees an honest notice and can still record a check. All
  three backend email-domain-check operations are wired.
  Staff domain-check records are never cached offline.

## 0.32.0 — communication templates

- Staff Communication templates
  (`/crm/communication-templates`, gated by the real
  `templates.view` / `templates.manage` permissions):
  record-only message templates by channel (email, WhatsApp,
  Instagram, Telegram, SMS, other) with a server-side channel
  filter, honest loaded/total counts, load-more pagination,
  search over loaded templates, subject or honest "No
  subject", active/inactive badge and updated date; detail
  view with selectable body; create with name, channel,
  optional subject and multiline body (names are unique per
  workspace). Nothing is sent from here and the backend has
  no edit/delete operation for these templates, so none is
  offered. A view-only session is read-only; a
  manage-without-view session fetches no list, sees an honest
  notice and can still create a template. Both backend
  communication-template operations are wired. Staff
  templates are never cached offline.

## 0.31.0 — enrichment jobs

- Staff Enrichment jobs (`/crm/enrichment-jobs`, gated by the
  real `enrichment_jobs.view` / `enrichment_jobs.manage`
  permissions): the durable enrichment/verification queue with
  server-side status filter and honest totals, load-more
  pagination, search over loaded jobs, business name, kind,
  priority, attempts and last error; queue a job for a lead by
  UUID with kind and priority (one in-flight job per kind/lead
  is enforced by the server); update status and last error
  (only changed fields are sent — the server cannot clear a
  stored error, and setting `running` increments attempts).
  A view-only session is read-only; a manage-without-view
  session fetches no list, sees an honest notice and can still
  queue a job. All 3 backend enrichment-jobs operations are
  wired. Staff queue data is never cached offline.

## 0.30.0 — email templates

- Staff Email templates (`/crm/email-templates`, gated by the
  real `templates.view` / `templates.manage` permissions): list
  with client-side search and active/inactive filter over the
  loaded templates (counts labelled honestly), subject or honest
  "No subject", active/inactive badge, server-extracted variable
  chips and updated date; detail view with selectable body;
  create/edit with name, optional subject, multiline body and
  active switch (the full-replace update always sends
  `is_active` explicitly, so an inactive template is never
  silently reactivated, and an empty subject clears the stored
  one); delete with confirmation. A view-only session sees a
  read-only list; a manage-without-view session fetches nothing
  and sees an honest notice. All 4 backend email-template
  operations are wired. Staff templates are never cached
  offline.

## 0.29.0 — BI dashboards, reports, KPIs, usage

- Staff BI hub (`/crm/bi`, gated by the real `kpi.view` /
  `kpi.manage` / `usage.view` permissions; contract issue #58,
  backend PR #126): KPI values with previous-period delta and
  target status (missing renders unavailable, never zero),
  metric catalog with source of truth, KPI library templates
  (unavailable templates show their reason), create/delete KPI,
  UTC daily time series with a labelled forecast (insufficient
  history renders unavailable, never a fabricated projection),
  saved private/workspace-shared dashboards, reports with manual
  run, run history including failures, CSV/XLSX export via the
  share sheet and UTC cron scheduling, and usage analytics
  (workspace or own scope; untracked dimensions such as storage
  bytes are named missing, never zero). Until the backend deploy
  lands the whole section renders an honest not-deployed state.
  Staff figures are never cached offline.

## 0.28.0 — prospecting

- Staff Prospecting (`/crm/prospecting`, gated by the real
  `prospecting.search` / `prospecting.save` /
  `prospecting.history.view` permissions): places-provider status
  (honest unavailable state when no provider key is configured —
  no fallback data), business search with keyword/category/city/
  country and provider pagination, fresh place details, save as
  lead with optional segment override and notes, and workspace
  search history with reuse. All 5 backend prospecting operations
  are wired. Provider results are transient and never cached;
  only prospects explicitly saved become leads, and the server
  stays the duplicate authority (409 shown verbatim).

## 0.27.0 — AI center

- Staff AI center (`/crm/ai`, gated by the real `ai_engine.view` /
  `ai_engine.decide` / `ai_engine.run`, `ai.analysis.view` /
  `ai.analysis.run`, `ai.usage.view` and `analysis_coverage.view`
  permissions): AI Engine status and recent activity, suggestion
  queue with approve/reject, run history with manual trigger,
  lead-analysis coverage and batches with start/detail, provider
  status, AI center approval queue and usage events. All 14
  backend AI operations are wired (only engine status was
  referenced before, from Operations). Approving a suggestion
  applies internal effects only — lead status when the transition
  is still valid, plus an internal follow-up task — and never
  sends anything. Token/cost figures show exactly what the
  provider reported; unreported stays "Not reported", never zero.
  Staff data is never cached offline.

## 0.26.0 — enrichment

- Staff Enrichment (`/crm/enrichment`, gated by the real
  `enrichment.view` / `enrichment.run` permissions): workspace
  coverage counts with the server basis verbatim, website-audit job
  breakdown, latest run with manual refresh by id, decision makers
  evidenced on lead websites, relationship edges with type filters,
  per-lead audit (latest success vs latest attempt), whole-workspace
  run creation and idempotent competitor-edge generation. All 7
  backend enrichment operations are wired; runs queue jobs that
  drain asynchronously and the UI never claims an audit completed.
  The separate enrichment-jobs queue is deliberately not wired.
  Staff data is never cached offline.

## 0.25.0 — outreach planner

- Staff Outreach planner (`/crm/outreach`, gated by the real
  `outreach.view` / `outreach.manage` permissions): planned queue
  with status filters and done/skip/cancel, first-batch candidates
  with server reasons and draft readiness, suppressions per channel
  or all channels, and planning settings (daily cap 3/4, lead-local
  business-hours window). All 9 backend outreach operations are
  wired; planning never sends — there is no send action. Staff data
  is never cached offline.

## 0.24.0 — content admin, RSS, businesses

- Staff Content hub `/content-admin`, permission-gated): article
  management (draft/scheduled/published/archived, featured,
  categories/tags/SEO), moderation queue, RSS feed registration
  with real first-poll outcome, ingestion history, dead-letter
  re-enable; business verification queue with document review.
- Customer My businesses (`/my-business/businesses`): register/edit multiple
  businesses, onboarding progress, team invitations/members,
  secure document upload (PDF/PNG/JPEG), verification submission
  and event history. All data from the backend content/business
  API; no placeholder states.

## 0.23.0 — business operations depth

- My Business gains Quotes & invoices (quotes/invoices/bills/credit
  notes, send/accept/convert/void, payments with idempotency keys,
  receipts, refunds), Purchase & sales orders (confirm/receive/
  fulfill moving stock), Warehouses & variants (multi-warehouse
  stock levels), CRM (parties, tasks/reminders, notes/attachments,
  custom fields, pipeline stages, tags), Marketing depth (segments,
  content calendar, attribution), Tax rates and Reports (P&L, cash
  flow, AR/AP, inventory valuation + low-stock alerts, marketing
  ROI, lead scores with documented formula). All figures are
  server-computed (`/api/v1/customer/ops/...`, backend ADR 0045);
  loading/empty/error/permission states are honest, lists are
  virtualized, touch targets >=48dp. No mock data, no new runtime
  dependencies, no secrets.
## 0.22.0 — BI & Market hub (expansion directive)

- New permission-gated BI & Market hub (`/crm/intelligence`, nav +
  route guard on `analytics.view`): dashboard builder over the real
  /analytics funnel (dimension, chart type, sort, minimum-count
  filter, share %, drill-down to Leads, CSV export of exactly the
  rows shown, device-only saved views labelled as such).
- Market workspace: industry/geography focus with device-only saved
  searches; TAM/SAM/SOM estimator from user inputs only, labelled
  estimate with methodology shown. Competitor comparison and
  opportunity discovery render honest unavailable states (source +
  confidence required before any figure renders).
- B2B tab links live Directory/Opportunities/Orders/Growth;
  RFQ/quotation/proposal/PO/supplier workflows unavailable until
  backend contract (issue #58), no placeholder documents.
- Communication tab: internal vs external rules, human/AI
  labelling, no external send without authorization; live support
  channels linked, unified inbox unavailable (issues #53, #58).
- Time-range/period comparison unavailable (no analytics time
  filter yet) — stated in UI, never estimated.

## 0.21.0 — growth hub: contact triage, saved segments, sender profiles

- New staff Growth hub (`/crm/growth`, permission-gated tabs + route
  guards + nav): contact-submission triage inbox with status/search
  filters, detail with mark-read/archive/convert-to-lead (5/5 backend
  ops); saved segments with full definition editor, matching-lead
  preview and pagination (7/7); sender profiles with channel filter,
  create/edit/delete (4/4). Backend API coverage 152/356 -> 168/356
  operations (denominator: backend OpenAPI at bf2885e).
- Sender profiles are labelled display-identity only everywhere:
  they do not connect a WhatsApp/Instagram/email account, store no
  credential and send nothing. Social connection, support-ticket
  depth and advanced customer profile have no backend contract yet —
  precise gap issues #52-#55, no placeholder UI.
- Integrity audit of every feature path in docs/FEATURE-SOURCES.md:
  source of truth per feature, dead-button/fake-success/hardcoded-
  metric checks, app-ahead-of-contract endpoints and exact blockers.
- Lists virtualized (SliverList.builder), search debounced, tiles
  >=56dp; loading/empty/error/permission/validation/success states on
  every new surface; triage PII never cached offline.
- Tests: payload-contract capture for all 16 operations, validation,
  permission/navigation gating, widget states, golden empty states
  (dark/light x mobile/desktop).

## 0.20.0 — performance benchmark wave

- Repeatable benchmark harness (`tool/benchmark.sh`, docs/PERFORMANCE.md):
  14 key surfaces (Explore, Services, Pricing, Blog, Search, Updates,
  Bookmarks, Login, Dashboard, Activity, My Services, Leads, Directory,
  Pipeline) opened cached + network-simulated, scrolled and typed into.
  Host runs report element census, built-item counts, rebuild counts and
  per-frame pump proxies; the same scripts on a real phone
  (`tool/benchmark.sh device <id>`, profile mode) report true
  FrameTiming build/raster avg/p50/p90/p95/worst and % frames over
  16.7/33.3 ms. CI gates on counts/ratios only (built-item and
  typing-rebuild ceilings), publishes PERF_RESULT JSON as an artifact,
  and never gates on shared-runner milliseconds. Baseline before/after:
  docs/perf/baseline-2026-12-27.md.
- Fixes tied to measured offenders: Pricing built all 79 price cards
  (4,560 elements) -> 7 visible (1,044); Activity built its whole
  ~130-milestone timeline (10,308 elements) -> 7 (917); Bookmarks
  60/60 cards (7,162) -> 11 (2,015); My Services 46/46 (3,528) -> 8
  (1,099); Updates 21/21 (1,998) -> 2 (834); Explore/Dashboard sections
  are lazy slivers with per-section providers (cards 13 -> 7, 10 -> 6).
  Services/Blog/Search typing rebuilt the page and re-filtered per
  keystroke (4,152-6,743 dirty builds per script) -> debounced like
  directory/leads (559-1,319). Compare dropdown items memoized and each
  plans column watches only its own provider; dashboard upcoming
  bookings sorted once in the use case; billing totals cached.
- UI spacing re-audit: section headings inside padded containers no
  longer double-indent past their cards (Updates/Search/article);
  Explore header actions and article app-bar actions get real 12dp
  gaps; pipeline filter chips and login/welcome link wraps 10/8dp ->
  12dp; bookmark/pricing cards that touched now have 12dp gaps;
  QuickTile 1.5px and LeadCard trailing 3px overflows at phone width
  with real Roboto fixed.
- No backend change, no permission change, no mock data in the app
  (benchmark fixtures are test-code only and labelled), no new runtime
  dependencies, no secrets.

## 0.19.0 — customer CRM, KPIs, support chat, articles API

- New "My Business" workspace for signed-in customers (own data
  only): business registration/profile with social links, locations,
  completion ring and missing-fields checklist; accounting (entries
  CRUD, per-currency summaries, by-category/by-month charts);
  inventory (items CRUD, low-stock alerts, stock in/out movements
  and history); marketing (campaigns CRUD, server-computed
  CPL/conversion/ROI — null renders "—"); KPI dashboard with health
  score + breakdown on the hub, the customer dashboard and its own
  page. Contract and degradation rules: docs/CUSTOMER-WORKSPACE.md.
- Online support chat: customer conversation list, new conversation,
  thread with 10s polling while visible/foregrounded, send and
  close; staff inbox with reply and status, gated by
  `support.chat.view/manage`. No fake typing/presence/auto-reply,
  chat content never cached.
- Blog is now server-driven: articles API first with a full in-app
  reader (sections, key takeaways, FAQ, related services, sources);
  the RSS feed is a fallback only when the API call fails.
- LeadTend socials (@leadtendtech Instagram/Facebook/X) in Support
  and More; business social links tappable in the profile.
- Honest degradation until the backend deploy: workspace/chat
  sections are discoverable for signed-in customers and show
  "not available yet" on 404 / "no access" on 403 with retry —
  never a crash, never fake data. Accounting/inventory/marketing/
  chat are never cached on device.

## 0.18.0 — UI/UX + performance wave

- Performance (measured, `test/perf/list_virtualization_test.dart`):
  the services catalog built all 79 cards (plus 79 entrance-animation
  controllers) up front; it now builds only the visible window
  (3 cards on a phone viewport, also after typing in search). Blog
  6 -> 2 cards. Services, blog, orders and the staff directory moved
  from eager `ListView`/`Column`/`shrinkWrap` grids to virtualized
  slivers; entrance animation only for the first screenful.
- Filter/sort/group derivations on services, blog and orders are
  memoized instead of re-running on every rebuild; the article
  reading-progress bar rebuilds alone instead of the whole page per
  scroll pixel; Updates sections each watch only their own provider;
  directory search is debounced (was one network request per
  keystroke); the logo decodes at display size instead of 512px;
  charts and shimmer skeletons are isolated in `RepaintBoundary`s and
  the donut painter deep-compares slices instead of repainting on
  every parent rebuild.
- UI/UX: bigger, roomier controls — 52dp filled/outlined/segmented
  buttons with real padding, taller filter chips, 12dp gaps between
  adjacent actions everywhere (wraps, chip rows, dialog actions,
  page-header actions), card stacks that touched now have 12dp gaps
  (activity, my services, releases, roadmap), softer 14/18dp radii,
  modernized inputs/cards/navigation/dialogs/sheets/menus/tabs/
  switches in the graphite/emerald brand, light and dark.
- No backend change, no permission change, no mock data, no secrets.

## 0.17.0 — sales pipeline: opportunities & pipeline stages (wave 16)

- New permission-gated CRM Pipeline (`/crm/pipeline`) implementing the
  previously unused opportunities + pipeline-stages surface from the
  real OpenAPI audit (333 operations / 253 paths; opportunities 7/8
  and pipeline-stages 5/5 operations now used): searchable,
  status-filtered opportunity list, detail with stage history,
  create/edit/delete, stage move with reason, and stage
  list/detail/create/edit/delete/reorder.
- Exact backend RBAC keys (`opportunities.*`, `pipeline_stages.*`
  from rbac_guard): segments and actions render and fetch only with
  their permission; customers fetch nothing. Account/lead/stage
  pickers fetch lazily on dialog open, only with their view
  permission. Opportunity creation requires a stage plus an account
  or lead link, exactly as the server enforces.
- Deliberately not wired: `PATCH /opportunities/{id}/forecast` —
  probability/service_code are not exposed on OpportunityResponse,
  so the app cannot show current values honestly.
- Honest empty/error states with the backend envelope verbatim;
  refresh only after server confirmation. Staff pipeline data is
  never written to the offline cache. No mock data, no new Android
  permissions, no cleartext, no secrets, no backend change.

## 0.16.0 — staff directory: contacts & accounts (wave 15)

- New permission-gated CRM Directory (`/crm/directory`) implementing
  the previously unused contacts + accounts surface from the real
  OpenAPI audit (333 operations / 253 paths; contacts 10/10 and
  accounts 9/11 operations now used — `by-relationship` and
  `relationship` remain for a later wave): searchable contact/account
  lists, detail pages, create/edit/delete, account picker on contacts,
  linked contacts on accounts, and contact points
  (add/make-primary/do-not-contact/delete) on both aggregates.
- Exact backend RBAC keys (`contacts.*`, `accounts.*` from
  rbac_guard): segments and actions render and fetch only with their
  permission; customers fetch nothing. Contact-point values require
  `fields.lead.contact.view` on top, matching the server's masking.
- Honest empty/error states with the backend envelope verbatim;
  refresh only after server confirmation. Staff PII is never written
  to the offline cache. No mock data, no new Android permissions, no
  cleartext, no secrets, no backend change.

## 0.15.0 — calendar file, contact form & invitation acceptance (wave 14)

- Bookings: "Add to calendar" now downloads the server-generated .ics
  through the authenticated `GET /api/v1/customer/bookings/{id}/ics`
  and hands the file to the platform share sheet. (The own-bookings
  list carries no `ics_url`, so the previous external-link button
  never appeared for own bookings.) Share-unavailable is reported
  honestly instead of pretending the file was delivered.
- Support gains the real public contact form
  (`POST /api/v1/public/contact`): name, email, optional company and
  service interest, message and explicit contact consent, with
  client validation mirroring the backend contract and server errors
  surfaced verbatim. The honeypot field is never sent.
- Workspace invitations can be accepted in-app
  (`POST /api/v1/auth/invitations/accept`, route
  `/accept-invitation?token=…` or paste the token): signed-in invitees
  accept with their session, existing accounts prove ownership with
  their password, new invitees create the account with name +
  password. Mandatory legal acceptance stays granular and unchecked;
  marketing consent separate and unchecked. Success signs you in to
  the joined workspace with its real `/permissions/me` capabilities.
- This completes the customer/public endpoint surface from the wave-13
  audit (333 OpenAPI operations): no customer endpoint remains unused.
  No mock data, no new permissions, no cleartext, no secrets.

## 0.14.0 — account sign-in & privacy (wave 13)

- Profile gains a "Sign-in methods" section listing your own linked
  external accounts (provider, email, linked/last sign-in times) with
  an unlink action behind a confirmation dialog. Unlinking is disabled
  with an honest explanation when the linked account is your only
  sign-in method (no password set); the backend's refusal is still
  surfaced verbatim if it ever disagrees.
- Profile gains a "Privacy & consent" section (shown only with the
  real `legal.consent.view` permission): current document version,
  mandatory documents, whether your acceptance is up to date, your
  append-only acceptance history, an "Accept current documents" action
  when acceptance is missing, and a marketing-email consent switch
  that grants/withdraws through the backend and refreshes only after
  the server confirms. Writes require `legal.consent.record`.
- Endpoint audit (333 operations in the backend OpenAPI): the customer
  surface was already covered except linked identities, legal consent
  and marketing consent — added now — plus booking calendar (.ics)
  download, public contact submission and invitation acceptance,
  which remain for later waves. No mock data, no new permissions, no
  cleartext, no secrets.

## 0.13.0 — share_plus 12 migration (Dependabot #34)

- Native sharing upgraded from share_plus 10.1.4 to 12.0.2. The
  deprecated static `Share.share` API is replaced by the share_plus 12
  `SharePlus.instance.share(ShareParams(...))` API at the single share
  call site, so article and LeadTend share actions keep opening the
  platform share sheet (Android `ACTION_SEND`, iOS
  `UIActivityViewController`, Windows share UI) with the same text and
  subject. The platform `ShareResult` is now returned to callers —
  including an honest `unavailable` status where no share dialog
  exists — instead of being discarded. share_plus 12 requires AGP
  >= 8.12.1, Gradle >= 8.13 and Kotlin 2.2.0 on Android; this app
  already builds with AGP 9.3.1, Gradle 9.9.4 and Kotlin 2.5.0, so no
  toolchain change was needed. No new permissions, no cleartext
  traffic, and nothing but the user-visible text being shared ever
  leaves the app through the share sheet.

## 0.12.0 — flutter_secure_storage 10 migration (Dependabot #35)

- Session storage upgraded from flutter_secure_storage 9.2.4 to
  10.3.4. On Android the deprecated Jetpack
  `EncryptedSharedPreferences` backend is replaced by AES-GCM
  encryption under an RSA-OAEP Android Keystore key; the plugin's
  automatic migration (explicitly enabled, with crash-resistant
  backup copies during the one-time migration) converts the stored
  session on first access, so existing users stay signed in. iOS
  keeps the same Keychain item and `first_unlock` accessibility, and
  Windows keeps the same DPAPI-encrypted storage file, so the
  session survives the upgrade on all three
  platforms. This 10.x release is the required bridge before any
  future 11.x upgrade, which removes the old Android ciphers.
- If a stored session value is nevertheless unreadable or corrupt,
  the app now fails closed to a clean signed-out state: corrupt
  values are removed instead of being re-read on every launch, and a
  transient secure-storage error (e.g. Keychain locked before first
  unlock) neither crashes the app nor deletes the session — the next
  read retries. Android backup of the encrypted store stays disabled
  (Keystore keys do not travel with backups). Biometric app lock is
  unchanged (it gates the UI via local_auth, not the storage cipher).

## 0.11.0 — Offline read cache with honest staleness (issue #14)

- Last-known read models are cached locally and served — always
  labelled "Offline — showing data from <time> (<age>)" with a retry
  action, never presented as live — when the network fails: the public
  services catalog/pricing and service plans (guest scope, 7-day TTL),
  and the signed-in customer's own orders list, billing summary and
  bookings (per-account scope keyed by a hash of the account id,
  48-hour TTL), which also makes the dashboard, My Services and
  Activity readable offline. Pull-to-refresh/retry re-fetches and a
  successful refresh replaces the cache and clears the label. Empty
  cache + offline stays an honest error state; no data is invented.
- Security: credentials/session tokens are never cached (secure
  storage remains session-only; the cache uses SharedPreferences with
  a 512 KB per-entry cap, schema versioning and safe discard of
  corrupt/expired entries). Account payloads are allowlist-projected
  before storage — order requirements/refund reasons/contract hashes,
  the billing customer-portal URL, and booking name/company/message
  and manage/ICS URLs never reach local storage. Staff CRM data
  (leads, approvals, team, audit), order detail/contract/checkout and
  profile are live-only. A 401/403 never serves cache and wipes the
  account scope; logout/account/workspace switch wipes it too, and
  sign-in removes other accounts' entries. Unknown account = no
  account cache read or write (fail closed).

## 0.10.0 — Golden tests pinned in CI + accessibility audit (issue #15)

- Goldens now run in CI, pinned to the one platform where pixel output
  is deterministic (ubuntu-latest): the analyze-test job runs
  `flutter test --tags golden` after the main suite and uploads
  `golden-failures` diff artifacts on failure. Font loading is shared
  (`test/support/golden_fonts.dart`): Roboto/MaterialIcons resolve from
  the Flutter SDK (FLUTTER_ROOT, else walking up from the test
  executable, else the local SDK checkout) and a missing font throws
  instead of silently falling back to the Ahem block font — the old
  per-file loaders pointed at a developer-machine path that does not
  exist on CI runners. The two lead-actions goldens are now tagged
  `golden` and render with real fonts like the rest.
- Accessibility audit (`test/a11y/accessibility_test.dart`, runs in
  the main CI step): WCAG contrast ratios for both themes, Flutter
  tap-target/label/text-contrast guidelines on login, services,
  explore, support and more, 1.3x/2.0x text scaling on mobile and
  desktop without overflow, semantics label/traversal checks, and
  Tab-key focus traversal through the login form (Windows
  keyboard-only evidence).
- Contrast defects fixed: `outline` failed WCAG 1.4.11 non-text 3:1
  (dark 1.85:1, light 2.20:1) — now 3.69:1 / 3.75:1 against surface,
  and input borders use `outline` instead of the faint
  `outlineVariant`. Status-chip, password-strength and chart colors
  were tuned for dark surfaces and failed on white in light theme
  (amber text 2.15:1); light theme now uses dark counterparts that
  pass 4.5:1 as text. The services card grid used a fixed 196px
  cell height and overflowed at 2.0x text; cell extent now grows
  with the user's text scale (text itself is never clamped).
- Displayed app version corrected: `AppConfig.appVersion` was stale
  at 0.4.0, now matches the release (0.10.0).

## 0.9.0 — Riverpod 3 migration

- flutter_riverpod 2.6.1 -> 3.5.0 (closes Dependabot #17). The five
  `StateNotifier` controllers (auth, settings, bookmarks, recent
  searches, approval queue) migrated to the Riverpod 3 `Notifier` /
  `NotifierProvider` API instead of the legacy import; async
  completions now guard on `ref.mounted`.
- `AsyncValue.valueOrNull` (removed in 3.0) -> `.value`;
  `Override`, `ProviderOrFamily` and `FutureProviderFamily` now come
  from `package:flutter_riverpod/misc.dart` (the old
  `AutoDisposeFutureProviderFamily` type no longer exists).
- Behavior preserved deliberately: Riverpod 3 retries failing
  providers automatically (up to 10 times with backoff). The app
  disables that (`noProviderRetry` in the composition root) so a
  failure still surfaces immediately as an honest error state with
  explicit user retry, exactly as before — no silent backend
  hammering behind a loading spinner. Test scopes mirror the app.
- No other behavior change: same providers, same autoDispose
  lifetimes, same permission gating, no new permissions or secrets.

## 0.8.0 — Flutter 3.50.4 / Dart 3.14.4 SDK upgrade

- Toolchain: Flutter 3.38.5 (Dart 3.10.4) -> 3.50.4 (Dart 3.14.4),
  pinned in CI and release workflows. `pubspec.yaml` now requires
  Dart ^3.13.0 / Flutter >=3.50.0 (material_ui needs Dart ^3.13).
- `package:flutter/material.dart` is deprecated in Flutter 3.50, so
  the app migrated to the first-party `material_ui` 1.14.0 package
  (56 import sites). No lint rule was weakened or silenced; analyze
  is clean. The sidebar now uses a real `Material` surface so the
  selected destination color and ink splashes paint visibly (the
  new framework assertion caught them being hidden).
- Unblocked by the SDK jump and landed: local_auth 3.0.2 -> 3.0.4,
  shared_preferences 2.5.5 -> 2.5.6, cupertino_icons 1.0.9 -> 2.0.0,
  flutter_lints 5.0.0 -> 6.0.0 (40 new-lint findings fixed:
  unnecessary underscores, null-aware collection elements).
- Dart 3.13 language version reformats the tree with the new
  formatter style (format-only churn, CI format gate enforces it)
  and enables private named parameters used in two constructors.
- All 26 golden images regenerated: layout and text unchanged; the
  diff is border anti-aliasing from the new renderer, plus the
  now-visible sidebar selection highlight on desktop goldens.
- Android toolchain forced by Flutter 3.50 minimums (Gradle >=9.3.1,
  AGP >=9.1.1, Kotlin >=2.4.10): moved to the Flutter template
  versions Gradle 8.14 -> 9.5.0, AGP 8.11.1 -> 9.3.1, Kotlin
  2.2.20 -> 2.4.20 (not the newest Dependabot majors).
- Still blocked, each needs its own dedicated wave: flutter_riverpod
  3.x, and the newest AGP 9.5.x / Kotlin 2.5 / Gradle 9.9.x beyond
  the template versions. Payments remain
  LeadTend-only with the honest Paddle/MoonPay disabled state;
  no backend change was needed.

## 0.7.0 — Team/roles and pricing admin write actions (staff CRM, issue #12)

- Team administration, each action gated by the exact backend
  permission (verified against the real OpenAPI + RBAC guard):
  invite members with a workspace role (`team.manage`; the token is
  emailed by the server and the mail outcome — sent / not configured
  / failed — is reported honestly), list and revoke invitations,
  change a member's role and remove members with confirm dialogs
  (server guards for owner role / last owner / delegation limits
  surface verbatim), and a roles section (`roles.view`) with custom
  role create/edit/delete (`roles.manage`) using the real permission
  catalog fetched only when the editor opens; system roles stay
  read-only.
- Pricing administration (`pricing.view` reads, `pricing.manage`
  writes): service price create/edit/activate/deactivate/delete with
  provider linkage (Paddle/MoonPay ids) round-tripped verbatim so an
  edit never unlinks checkout; plan tier price/active edits (Basic
  tier price locked with the server rule explained); add-on
  percent/minimum/active edits; approved quote ranges
  create/activate/deactivate/delete with the real service picker from
  `pricing-config`. Sections fetch lazily; read-only staff see no
  actions and customers fetch nothing extra.
- Every mutation confirms first where destructive or role-changing,
  shows progress, surfaces the server error envelope verbatim inside
  the dialog, and refreshes only after server confirmation.

## 0.6.0 — Lead subresource write actions (staff CRM, issue #10)

- Safe write actions on lead detail, each gated by the exact backend
  permission and verified against the real OpenAPI: approve/reject
  message drafts (`ai.drafts.update`) and proposal drafts with review
  note (`proposals.approve`) — approving never sends anything, there
  is no send action; guardrail-checked draft/proposal editing via the
  approval-center endpoints (`approvals.decide`, proposal edit creates
  a new version, content round-trips verbatim); assign/remove tags
  (`tags.assign`, catalog fetched only when the picker opens, create
  with `tags.manage`); link competitors from real same-city/similar
  suggestions with required evidence and unlink (`competitors.manage`);
  update negotiation stage/next action/notes with history refresh
  (`negotiation.update`); run/rerun analysis with honest queued state
  (`ai.analysis.run`).
- Every mutation confirms first (decision/destructive), shows progress,
  surfaces the server error envelope (403/404/409/422) verbatim, and
  refreshes the section only after server confirmation — no optimistic
  fake success. Customers and read-only staff see no write actions and
  fetch nothing extra.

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
