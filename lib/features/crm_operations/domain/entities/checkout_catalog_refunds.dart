// Checkout catalog sync + refund executions (platform-admin
// payments administration).
//
// Reason: the provider catalog that checkout prices against and
// the refund executions against paid orders are server-owned
// state staff must see and act on without leaving the app;
// provider activation itself stays a server/partner decision and
// a disabled provider is reported verbatim, never simulated.
// Dependencies: core JsonMap tolerant parsing only — this file
// is pure Dart domain, no Flutter/network imports.
import 'package:leadtend_app/core/domain/json_record.dart';

/// One provider's catalog-sync configuration state
/// (`GET /payments/checkout/catalog-sync`, `payments.view` +
/// platform admin). [disabledReason] is the server's own words
/// when the provider has no sync keys configured.
final class CatalogSyncProviderState {
  const CatalogSyncProviderState(this.name, this.fields);
  final String name;
  final JsonMap fields;
  bool get syncConfigured => fields.boolean('sync_configured') ?? false;
  String? get disabledReason => fields.str('disabled_reason');
  bool get checkoutEnabled => fields.boolean('checkout_enabled') ?? false;
}

/// Link-ledger count for one provider/status pair.
final class CatalogLinkCount {
  const CatalogLinkCount(this.fields);
  final JsonMap fields;
  String? get provider => fields.str('provider');
  String? get status => fields.str('status');
  int get count => fields.integer('count') ?? 0;
}

/// Outcome counts of one catalog-sync run summary. Missing
/// counters stay 0 only because the server always writes the
/// full summary shape; an absent summary renders no counts.
final class CatalogSyncSummary {
  const CatalogSyncSummary(this.fields);
  final JsonMap fields;
  bool get present => fields.isNotEmpty;
  int get total => fields.integer('total') ?? 0;
  int get created => fields.integer('created') ?? 0;
  int get validated => fields.integer('validated') ?? 0;
  int get wouldCreate => fields.integer('would_create') ?? 0;
  int get mismatch => fields.integer('mismatch') ?? 0;
  int get errors => fields.integer('errors') ?? 0;
  int get disabled => fields.integer('disabled') ?? 0;
}

/// One recorded catalog-sync run (latest 10, newest first).
final class CatalogSyncRun {
  const CatalogSyncRun(this.fields);
  final JsonMap fields;
  String? get id => fields.str('id');
  String? get provider => fields.str('provider');
  bool get dryRun => fields.boolean('dry_run') ?? false;
  String? get status => fields.str('status');
  CatalogSyncSummary get summary =>
      CatalogSyncSummary(fields.nested('summary'));
  DateTime? get startedAt => fields.date('started_at');
  DateTime? get finishedAt => fields.date('finished_at');
}

/// `GET /api/v1/payments/checkout/catalog-sync` payload.
final class CatalogSyncStatus {
  const CatalogSyncStatus(this.fields);
  final JsonMap fields;

  List<CatalogSyncProviderState> get providers {
    final raw = fields.nested('providers');
    return [
      for (final entry in raw.entries)
        CatalogSyncProviderState(entry.key, asJsonMap(entry.value)),
    ];
  }

  List<CatalogLinkCount> get links => fields
      .nestedList('links')
      .map(CatalogLinkCount.new)
      .toList(growable: false);

  List<CatalogSyncRun> get runs =>
      fields.nestedList('runs').map(CatalogSyncRun.new).toList(growable: false);
}

/// Input for `POST /api/v1/payments/checkout/catalog-sync`
/// (`payments.manage` + platform admin + fresh step-up).
/// [dryRun] validates only and creates nothing at the provider;
/// [catalogKey] optionally narrows to one catalog item
/// (`service:<code>` / `tier:<code>:<tier>`).
final class CatalogSyncInput {
  const CatalogSyncInput({
    required this.provider,
    required this.dryRun,
    this.catalogKey,
  });
  final String provider;
  final bool dryRun;
  final String? catalogKey;
}

/// Server-confirmed result of one catalog-sync run.
final class CatalogSyncRunResult {
  const CatalogSyncRunResult(this.fields);
  final JsonMap fields;
  String? get runId => fields.str('run_id');
  String? get provider => fields.str('provider');
  bool get dryRun => fields.boolean('dry_run') ?? false;
  String? get status => fields.str('status');
  CatalogSyncSummary get summary =>
      CatalogSyncSummary(fields.nested('summary'));
}

/// One refund execution against a paid order
/// (`GET /payments/checkout/refunds`, `payments.view` +
/// platform admin; latest 100, newest first). A refund is
/// reconciled only when the provider webhook applies it —
/// [status] is the server's word, never assumed here.
final class RefundExecution {
  const RefundExecution(this.fields);
  final JsonMap fields;
  String? get id => fields.str('id');
  String? get orderId => fields.str('order_id');
  String? get provider => fields.str('provider');
  String? get providerPaymentId => fields.str('provider_payment_id');
  String? get providerAdjustmentId => fields.str('provider_adjustment_id');
  int? get amountMinor => fields.integer('amount_minor');
  String? get currency => fields.str('currency');
  String? get reason => fields.str('reason');
  String? get status => fields.str('status');
  String? get lastError => fields.str('last_error');
  DateTime? get createdAt => fields.date('created_at');
  DateTime? get updatedAt => fields.date('updated_at');
}

/// Input for `POST /api/v1/payments/checkout/refunds`
/// (`payments.manage` + platform admin + fresh step-up).
/// [amountMinor] null refunds the full remaining paid amount;
/// [idempotencyKey] makes a retry replay the same execution
/// instead of refunding twice.
final class RefundExecutionInput {
  const RefundExecutionInput({
    required this.orderId,
    required this.reason,
    required this.idempotencyKey,
    this.amountMinor,
  });
  final String orderId;
  final int? amountMinor;
  final String reason;
  final String idempotencyKey;
}

/// Outcome counts of one billing-notice dispatch run
/// (`POST /payments/checkout/notices/dispatch`,
/// `payments.manage` + platform admin + fresh step-up, no
/// request body; the server claims at most 50 due notices).
/// [notConfigured] rows stay queued in the durable outbox
/// because SMTP is not configured — never reported as sent.
final class BillingNoticeDispatchOutcome {
  const BillingNoticeDispatchOutcome(this.fields);
  final JsonMap fields;
  int get claimed => fields.integer('claimed') ?? 0;
  int get sent => fields.integer('sent') ?? 0;
  int get failed => fields.integer('failed') ?? 0;
  int get notConfigured => fields.integer('not_configured') ?? 0;
  int get dead => fields.integer('dead') ?? 0;
}

/// Server-confirmed refund execution outcome. [replayed] is
/// true when the idempotency key matched an earlier execution;
/// [confirmation] is the server's reconciliation note verbatim.
final class RefundExecutionResult {
  const RefundExecutionResult(this.fields);
  final JsonMap fields;
  RefundExecution get refund => RefundExecution(fields.nested('refund'));
  bool get replayed => fields.boolean('replayed') ?? false;
  String? get confirmation => fields.str('confirmation');
}
