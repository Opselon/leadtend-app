/// Permission-driven capability gate. Pure Dart.
///
/// The backend is the security boundary (RBAC + RLS + rate limits + audit).
/// This gate only decides what the UI renders: navigation, routes and
/// actions appear only when the session actually holds the permission.
/// There are no hardcoded identity checks anywhere in the app.
final class GrantedPermission {
  const GrantedPermission({required this.key, required this.scope});
  final String key;

  /// `all`, `assigned` or `own`.
  final String scope;
}

final class Capabilities {
  const Capabilities({
    required this.roleKey,
    required this.roleName,
    required this.permissions,
  });

  const Capabilities.none()
    : roleKey = '',
      roleName = '',
      permissions = const [];

  final String roleKey;
  final String roleName;
  final List<GrantedPermission> permissions;

  bool has(String key) => permissions.any((p) => p.key == key);
  bool hasAny(Iterable<String> keys) => keys.any(has);
  String? scopeOf(String key) {
    for (final p in permissions) {
      if (p.key == key) return p.scope;
    }
    return null;
  }

  bool get isCustomer => roleKey == 'customer';

  /// The customer's own business workspace (business profile, accounting,
  /// inventory, marketing, KPIs, support chat). Visible to signed-in
  /// customers even before the backend grants the new permission keys:
  /// each section degrades to an honest "not available yet" state when
  /// its endpoint answers 404/403, so the feature stays discoverable
  /// while the backend rolls out. The backend remains the boundary.
  bool get hasCustomerWorkspace =>
      isCustomer ||
      hasAny(const [
        'customer.business.view',
        'customer.accounting.view',
        'customer.inventory.view',
        'customer.marketing.view',
        'customer.kpis.view',
        'customer.support.view',
        'customer.crm.view',
      ]);

  /// Staff support-chat inbox: permission-gated only, never shown to
  /// customers or by role name.
  bool get hasSupportInbox => has('support.chat.view');

  /// Staff content management (articles/RSS): permission-gated only.
  bool get hasContentAdmin => has('content.articles.view');

  /// Registered businesses/onboarding for the signed-in account.
  bool get hasBusinesses => isCustomer || has('customer.businesses.view');

  /// Customer B2B commerce: same audience as registered
  /// businesses; the backend scopes every record to the
  /// caller's businesses and remains the boundary.
  bool get hasB2b => hasBusinesses || has('customer.b2b.view');

  /// May trade (create RFQs, invite, quote, lifecycle actions).
  /// Exact backend key; never inferred from the customer role.
  bool get hasB2bManage => has('customer.b2b.manage');

  /// True when the session can see any internal CRM module. Derived from
  /// permissions only, never from the role name alone.
  bool get hasCrmAccess => hasAny(const [
    'dashboard.view',
    'leads.view',
    'analytics.view',
    'approvals.view',
    'tasks.view',
    'team.view',
    'audit_logs.view',
    'ai_engine.view',
    'contacts.view',
    'accounts.view',
    'contact_submissions.view',
    'segments.view',
    'sender_profiles.view',
    'outreach.view',
    'enrichment.view',
    'prospecting.search',
    'prospecting.save',
    'prospecting.history.view',
    'ai.analysis.view',
    'ai.usage.view',
    'ai.budgets.manage',
    'analysis_coverage.view',
    'analysis_coverage.manage',
    'kpi.view',
    'usage.view',
    'data.erasure.admin',
    'templates.view',
    'templates.manage',
    'enrichment_jobs.view',
    'enrichment_jobs.manage',
    'conversations.view',
    'meetings.view',
    'proposals.view',
    'tags.view',
    'tags.manage',
    'media.view',
    'media.manage',
    'mail.view',
    'crm.custom_fields.view',
    'crm.custom_fields.manage',
    'crm.timeline.view',
    'crm.export',
    'crm.views.view',
    'crm.views.manage',
  ]);

  /// BI hub (dashboards/reports/KPIs/usage, contract issue #58):
  /// visible with either view key; each tab gates on its own key
  /// and write actions additionally need `kpi.manage`.
  bool get hasBiAccess => hasAny(const ['kpi.view', 'usage.view']);

  /// AI center (engine / analysis / usage): visible with any of
  /// its view permissions; each tab/section then gates on its own
  /// exact key and fetches nothing without it.
  bool get hasAiAccess => hasAny(const [
    'ai_engine.view',
    'ai.analysis.view',
    'ai.usage.view',
    'ai.budgets.manage',
    'analysis_coverage.view',
    'analysis_coverage.manage',
  ]);

  /// Prospecting (search / save / history): visible with any of
  /// its three keys; each tab/action then gates on its own exact
  /// key and fetches nothing without it.
  bool get hasProspectingAccess => hasAny(const [
    'prospecting.search',
    'prospecting.save',
    'prospecting.history.view',
  ]);

  /// Growth hub (contact triage / saved segments / sender profiles):
  /// visible with any of its three view permissions.
  bool get hasGrowthAccess => hasAny(const [
    'contact_submissions.view',
    'segments.view',
    'sender_profiles.view',
  ]);

  /// Email templates: visible with either key (mirroring
  /// prospecting's save-only pattern); the list itself fetches
  /// only with `templates.view`, write actions additionally need
  /// `templates.manage`, and a manage-without-view session sees
  /// an honest notice and fetches nothing.
  bool get hasEmailTemplatesAccess =>
      hasAny(const ['templates.view', 'templates.manage']);

  /// Enrichment jobs: visible with either key; the queue list
  /// fetches only with `enrichment_jobs.view`, queue/patch need
  /// `enrichment_jobs.manage`, and a manage-without-view session
  /// fetches nothing and sees an honest notice (it can still
  /// queue a job).
  bool get hasEnrichmentJobsAccess =>
      hasAny(const ['enrichment_jobs.view', 'enrichment_jobs.manage']);

  /// Communication templates: visible with either key (same
  /// templates.* keys as email templates); the list fetches
  /// only with `templates.view`, create needs
  /// `templates.manage`, and a manage-without-view session
  /// fetches nothing, sees an honest notice and can still
  /// create a template.
  bool get hasCommunicationTemplatesAccess =>
      hasAny(const ['templates.view', 'templates.manage']);

  /// Email domain checks: visible with either key; the list
  /// fetches only with `email_domain_checks.view`,
  /// record/delete need `email_domain_checks.manage`, and a
  /// manage-without-view session fetches nothing, sees an
  /// honest notice and can still record a check.
  bool get hasEmailDomainChecksAccess =>
      hasAny(const ['email_domain_checks.view', 'email_domain_checks.manage']);

  /// Sender profiles: visible with either key; the list
  /// fetches only with `sender_profiles.view`,
  /// create/update/delete need `sender_profiles.manage`, and
  /// a manage-without-view session fetches nothing, sees an
  /// honest notice and can still create a profile.
  bool get hasSenderProfilesAccess =>
      hasAny(const ['sender_profiles.view', 'sender_profiles.manage']);

  /// Staff insights & global search (waves 49, 76): visible with
  /// any of its view keys or `discovery.manage`; each section
  /// then gates on its own exact key and fetches nothing
  /// without it. A manage-only session sees an honest notice
  /// for the discovery budget and never edits blind.
  bool get hasInsightsAccess => hasAny(const [
    'search.view',
    'revenue.view',
    'tasks.view',
    'geo.view',
    'graph.view',
    'discovery.view',
    'discovery.manage',
    'integrations.view',
  ]);

  /// Tag management & global media library (wave 51): visible
  /// with any of its four keys; each section then gates on its
  /// own exact key (media additionally needs scope `all` for the
  /// global library) and fetches nothing without it.
  bool get hasLibraryAccess =>
      hasAny(const ['tags.view', 'tags.manage', 'media.view', 'media.manage']);

  /// CRM completeness hub (waves 61–62): visible with any of
  /// its six keys; each section then gates on its own exact
  /// key (definitions list `crm.custom_fields.view`, schema
  /// writes `crm.custom_fields.manage`, saved views
  /// `crm.views.view`/`crm.views.manage`, ledger/download
  /// `crm.export`) and fetches nothing without it. Record
  /// values/timeline live on the lead/account/contact detail
  /// pages and additionally need the entity view/update keys
  /// there.
  bool get hasCrmCompletenessAccess => hasAny(const [
    'crm.custom_fields.view',
    'crm.custom_fields.manage',
    'crm.timeline.view',
    'crm.export',
    'crm.views.view',
    'crm.views.manage',
  ]);
}

/// Well-known permission keys used for UI gating. The catalog itself is
/// server-owned; unknown keys simply never match.
abstract final class Perm {
  static const dashboardView = 'dashboard.view';
  static const leadsView = 'leads.view';
  static const leadsUpdate = 'leads.update';
  static const leadsStatus = 'leads.status';

  // Lead subresource read permissions (exact backend RBAC keys).
  static const intelligenceView = 'intelligence.view';
  static const negotiationView = 'negotiation.view';
  static const competitorsView = 'competitors.view';
  static const tagsView = 'tags.view';
  static const aiDraftsView = 'ai.drafts.view';
  static const proposalsView = 'proposals.view';
  static const serviceMatchesView = 'service_matches.view';
  static const aiAnalysisView = 'ai.analysis.view';
  static const leadAiFieldsView = 'fields.lead.ai.view';

  // Lead subresource write permissions (exact backend RBAC keys,
  // verified against the backend rbac_guard route table).
  static const aiDraftsUpdate = 'ai.drafts.update';
  static const proposalsApprove = 'proposals.approve';
  static const tagsAssign = 'tags.assign';
  static const tagsManage = 'tags.manage';
  static const competitorsManage = 'competitors.manage';
  static const negotiationUpdate = 'negotiation.update';
  static const aiAnalysisRun = 'ai.analysis.run';
  // Lead intelligence & sharing (wave 44, exact rbac_guard keys).
  // intelligenceView/aiAnalysisView above; creating a share link
  // never sends anything — it only returns a link to copy.
  static const leadsShareAnalysis = 'leads.share_analysis';
  static const analysisCoverageManage = 'analysis_coverage.manage';
  // Staff lead bulk actions (wave 45, exact rbac_guard keys).
  // The assignee picker additionally needs teamView and the tag
  // picker tagsView; without those, no picker fetch fires.
  // Lead lifecycle (wave 50, exact rbac_guard keys):
  // duplicates:102, import:98, convert:116, drafts/generate:152,
  // proposals/generate:156 (proposalsCreate below already exists).
  static const leadsDuplicatesView = 'leads.duplicates.view';
  // Duplicate-review queue writes (wave 77): scan/dismiss/merge;
  // merge additionally needs a fresh step-up (middleware).
  static const leadsDuplicatesManage = 'leads.duplicates.manage';
  static const leadsImport = 'leads.import';
  static const leadsConvert = 'leads.convert';
  static const aiDraftsGenerate = 'ai.drafts.generate';
  static const leadsBulkAssign = 'leads.bulk_assign';
  static const leadsBulkTag = 'leads.bulk_tag';
  static const leadsPurgeCoordinates = 'leads.purge_coordinates';
  static const analyticsView = 'analytics.view';
  static const revenueView = 'revenue.view';
  // Staff insights & global search (exact backend rbac_guard
  // keys, wave 49). revenueView/tasksView already exist.
  static const searchView = 'search.view';
  static const geoView = 'geo.view';
  static const graphView = 'graph.view';
  static const discoveryView = 'discovery.view';
  // Discovery budget write (wave 76, exact rbac_guard key;
  // PUT additionally needs a fresh step-up).
  static const discoveryManage = 'discovery.manage';
  static const integrationsView = 'integrations.view';
  static const ordersView = 'orders.view';
  static const ordersCreate = 'orders.create';
  static const ordersUpdate = 'orders.update';
  static const ordersManage = 'orders.manage';
  static const paymentsView = 'payments.view';
  static const paymentsManage = 'payments.manage';
  static const contractsView = 'contracts.view';
  static const contractsManage = 'contracts.manage';
  // Staff conversations (exact backend rbac_guard keys, wave 42).
  // Record-only: messages are stored, never sent.
  static const conversationsView = 'conversations.view';
  static const conversationsManage = 'conversations.manage';
  // Staff meetings + proposals (exact backend rbac_guard keys,
  // wave 43). Record-only: creating/patching sends nothing.
  // proposalsView already exists above (lead subresources).
  static const meetingsView = 'meetings.view';
  static const meetingsManage = 'meetings.manage';
  static const proposalsCreate = 'proposals.create';
  static const proposalsUpdate = 'proposals.update';
  static const pricingView = 'pricing.view';
  // Staff commerce & catalog actions (wave 52, exact rbac_guard
  // keys): GET /services services.view; DELETE analysis point
  // fields.lead.ai.update (rbac_guard.rs:168).
  static const servicesView = 'services.view';
  static const leadAiFieldsUpdate = 'fields.lead.ai.update';
  static const pricingManage = 'pricing.manage';
  static const bookingsView = 'bookings.view';
  static const bookingsManage = 'bookings.manage';
  static const approvalsView = 'approvals.view';
  static const approvalsDecide = 'approvals.decide';
  static const tasksView = 'tasks.view';
  static const tasksCreate = 'tasks.create';
  static const tasksComplete = 'tasks.complete';
  // Task detail/edit/trash + restore (wave 66, exact rbac_guard
  // keys): GET task tasks.view, PATCH tasks.update, DELETE and
  // restore task tasks.delete, GET trash trash.view, restore
  // lead/account/contact leads/accounts/contacts.delete.
  static const tasksUpdate = 'tasks.update';
  static const tasksDelete = 'tasks.delete';
  static const trashView = 'trash.view';
  static const leadsDelete = 'leads.delete';
  // Lead completion (wave 67, exact rbac_guard keys): create
  // leads.create, bulk edit leads.bulk_update /
  // accounts.bulk_update, intelligence upsert
  // intelligence.update. Delete reuses leadsDelete above and
  // analysis-point create leadAiFieldsUpdate.
  static const leadsCreate = 'leads.create';
  static const leadsBulkUpdate = 'leads.bulk_update';
  static const accountsBulkUpdate = 'accounts.bulk_update';
  static const intelligenceUpdate = 'intelligence.update';
  static const teamView = 'team.view';
  static const teamManage = 'team.manage';
  static const rolesView = 'roles.view';
  static const rolesManage = 'roles.manage';
  static const auditLogsView = 'audit_logs.view';
  static const aiEngineView = 'ai_engine.view';
  static const customerProfileView = 'customer.profile.view';
  static const customerProfileUpdate = 'customer.profile.update';
  static const customerBillingView = 'customer.billing.view';
  // Wave 72 (exact rbac_guard keys): upgrade-options is view;
  // cancel / plan-change / upgrade are manage.
  static const customerBillingManage = 'customer.billing.manage';
  static const customerBookingsView = 'customer.bookings.view';
  static const customerBookingsManage = 'customer.bookings.manage';
  // CRM directory (exact backend rbac_guard keys, wave 15).
  static const contactsView = 'contacts.view';
  static const contactsCreate = 'contacts.create';
  static const contactsUpdate = 'contacts.update';
  static const contactsDelete = 'contacts.delete';
  static const accountsView = 'accounts.view';
  static const accountsCreate = 'accounts.create';
  static const accountsUpdate = 'accounts.update';
  static const accountsDelete = 'accounts.delete';
  // CRM pipeline (exact backend rbac_guard keys, wave 16).
  static const opportunitiesView = 'opportunities.view';
  static const opportunitiesCreate = 'opportunities.create';
  static const opportunitiesUpdate = 'opportunities.update';
  static const opportunitiesDelete = 'opportunities.delete';
  static const pipelineStagesView = 'pipeline_stages.view';
  static const pipelineStagesManage = 'pipeline_stages.manage';

  /// Contact-field values (emails/phones) are gated separately by the
  /// server; contacts.view alone never exposes them.
  static const leadContactView = 'fields.lead.contact.view';
  // Lead detail depth (wave 48, exact rbac_guard keys).
  static const leadContactUpdate = 'fields.lead.contact.update';
  static const mediaView = 'media.view';
  static const mediaManage = 'media.manage';
  static const leadProvenanceView = 'fields.lead.provenance.view';
  static const legalConsentView = 'legal.consent.view';
  static const legalConsentRecord = 'legal.consent.record';
  // Customer workspace: the customer's own business data (wave 19).
  // Own-data only; the backend scopes every row to the signed-in
  // customer. Sections render for signed-in customers and degrade
  // honestly until the backend grants these keys (see
  // Capabilities.hasCustomerWorkspace); write actions additionally
  // require the matching manage/update key when permissions exist.
  static const customerBusinessView = 'customer.business.view';
  static const customerBusinessUpdate = 'customer.business.update';
  static const customerAccountingView = 'customer.accounting.view';
  static const customerAccountingManage = 'customer.accounting.manage';
  static const customerInventoryView = 'customer.inventory.view';
  static const customerInventoryManage = 'customer.inventory.manage';
  static const customerMarketingView = 'customer.marketing.view';
  static const customerMarketingManage = 'customer.marketing.manage';
  static const customerContactsView = 'customer.contacts.view';
  static const customerContactsManage = 'customer.contacts.manage';
  static const customerInvoicesView = 'customer.invoices.view';
  static const customerInvoicesManage = 'customer.invoices.manage';
  static const customerMigrationView = 'customer.migration.view';
  static const customerMigrationManage = 'customer.migration.manage';
  static const customerKpisView = 'customer.kpis.view';
  static const customerSupportView = 'customer.support.view';
  static const customerSupportManage = 'customer.support.manage';
  static const customerCrmView = 'customer.crm.view';
  static const customerCrmManage = 'customer.crm.manage';
  // Staff support-chat inbox (wave 19): permission-gated only.
  static const supportChatView = 'support.chat.view';
  static const supportChatManage = 'support.chat.manage';
  // Growth hub (exact backend rbac_guard keys, master wave).
  // Triage additionally requires the platform workspace server-side.
  static const contactSubmissionsView = 'contact_submissions.view';
  static const contactSubmissionsManage = 'contact_submissions.manage';
  static const segmentsView = 'segments.view';
  static const segmentsManage = 'segments.manage';
  static const segmentsExecute = 'segments.execute';
  static const senderProfilesView = 'sender_profiles.view';
  static const senderProfilesManage = 'sender_profiles.manage';
  // Outreach planner (exact backend rbac_guard keys, wave 25).
  // Planning never sends.
  static const outreachView = 'outreach.view';
  static const outreachManage = 'outreach.manage';
  // Enrichment (exact backend rbac_guard keys, wave 26).
  static const enrichmentView = 'enrichment.view';
  static const enrichmentRun = 'enrichment.run';
  // AI center (exact backend rbac_guard keys, wave 27).
  // aiEngineView/aiAnalysisView/aiAnalysisRun above; approval
  // never sends anything externally.
  static const aiEngineDecide = 'ai_engine.decide';
  static const aiEngineRun = 'ai_engine.run';
  static const aiUsageView = 'ai.usage.view';
  // AI token budget (wave 75, exact rbac_guard keys): GET
  // /ai/budget ai.usage.view; PUT /ai/budget ai.budgets.manage
  // + fresh step-up (middleware). Reads never step up.
  static const aiBudgetsManage = 'ai.budgets.manage';
  static const analysisCoverageView = 'analysis_coverage.view';
  // Prospecting (exact backend rbac_guard keys, wave 28).
  // Provider status has no rbac_guard entry.
  static const prospectingSearch = 'prospecting.search';
  static const prospectingSave = 'prospecting.save';
  static const prospectingHistoryView = 'prospecting.history.view';
  // Content engine + business registration (backend ADR 0045).
  static const contentArticlesView = 'content.articles.view';
  static const customerB2bView = 'customer.b2b.view';
  static const customerB2bManage = 'customer.b2b.manage';
  static const contentArticlesManage = 'content.articles.manage';
  static const contentArticlesPublish = 'content.articles.publish';
  static const contentArticlesModerate = 'content.articles.moderate';
  static const contentRssView = 'content.rss.view';
  static const contentRssManage = 'content.rss.manage';
  // BI / KPI / usage (exact backend rbac_guard keys, PR #126).
  static const kpiView = 'kpi.view';
  static const kpiManage = 'kpi.manage';
  static const usageView = 'usage.view';
  // Email + communication templates (exact backend rbac_guard
  // keys, waves 30 and 32).
  static const templatesView = 'templates.view';
  static const templatesManage = 'templates.manage';
  // Enrichment jobs (exact backend rbac_guard keys, wave 31).
  static const enrichmentJobsView = 'enrichment_jobs.view';
  static const enrichmentJobsManage = 'enrichment_jobs.manage';
  // Email domain checks (exact backend rbac_guard keys, wave 33).
  static const emailDomainChecksView = 'email_domain_checks.view';
  static const emailDomainChecksManage = 'email_domain_checks.manage';
  static const customerBusinessesView = 'customer.businesses.view';
  static const customerBusinessesManage = 'customer.businesses.manage';
  static const businessVerificationView = 'business.verification.view';
  static const businessVerificationManage = 'business.verification.manage';
  // Mail delivery ledger (wave 55, exact rbac_guard keys):
  // GET /mail-outbox mail.view; dispatch/retry mail.manage.
  // Both additionally require the platform workspace and the
  // mutations a fresh step-up, enforced server-side.
  static const mailView = 'mail.view';
  static const mailManage = 'mail.manage';
  // Data rights (wave 57, exact rbac_guard keys): export own data
  // (workspace needs all-scope) and request account/workspace
  // erasure. Mutations additionally require a fresh step-up,
  // enforced server-side.
  static const dataExport = 'data.export';
  static const dataErasureRequest = 'data.erasure.request';
  // Platform-admin erasure + dead-letter (wave 74, exact
  // rbac_guard keys): /admin/erasure-requests data.erasure.admin
  // (handler additionally requires platform admin; every mutation
  // a fresh step-up), GET /admin/dead-letter usage.view (handler
  // additionally requires platform admin). Server stays boundary.
  static const dataErasureAdmin = 'data.erasure.admin';
  // Developer platform API keys + webhooks (waves 58/60, exact
  // rbac_guard keys): GET /api-keys and /webhook-endpoints
  // developer.view; every mutation developer.manage. Every
  // mutation additionally requires a fresh step-up, enforced
  // server-side.
  static const developerView = 'developer.view';
  // Observability summary (exact rbac_guard key): GET
  // /observability/summary observability.view; the handler
  // additionally requires the platform workspace server-side.
  static const observabilityView = 'observability.view';
  static const developerManage = 'developer.manage';
  // CRM completeness (wave 61, exact rbac_guard keys):
  // definitions list crm.custom_fields.view; schema writes
  // crm.custom_fields.manage + step-up; values read view +
  // entity view, values write view (guard floor) + entity
  // update; timeline crm.timeline.view + entity view; export
  // download + ledger crm.export (download + entity view,
  // step-up gated).
  static const crmCustomFieldsView = 'crm.custom_fields.view';
  static const crmCustomFieldsManage = 'crm.custom_fields.manage';
  static const crmTimelineView = 'crm.timeline.view';
  static const crmExport = 'crm.export';
  // CRM saved views (wave 62, exact rbac_guard keys): list/get
  // crm.views.view; create/patch/delete/default
  // crm.views.manage (shared writes additionally need manage
  // at all scope, enforced server-side; no step-up).
  static const crmViewsView = 'crm.views.view';
  static const crmViewsManage = 'crm.views.manage';
  // Customer onboarding (wave 63, exact rbac_guard keys):
  // GET /customer/onboarding customer.onboarding.view; email/
  // phone OTP, phone save, business lookup/claim and needs save
  // customer.onboarding.manage (no step-up). The page renders and
  // fetches only with view; mutation controls only with manage.
  static const customerOnboardingView = 'customer.onboarding.view';
  static const customerOnboardingManage = 'customer.onboarding.manage';
  // Workspace creation (wave 71, exact rbac_guard key):
  // POST /workspaces workspace.create; GET /workspaces is
  // authenticated-only. Customer role is denied this key
  // server-side, so customers never see the create control.
  static const workspaceCreate = 'workspace.create';
}
