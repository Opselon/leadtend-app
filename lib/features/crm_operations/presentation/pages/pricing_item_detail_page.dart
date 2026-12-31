// Service-price and pricing-range detail + full-replacement
// edit for pricing staff.
//
// Reason: tapping a price or an approved quote range must show
// the record fresh from the server (never just the list row)
// and let pricing.manage staff replace it through the PUT
// operations, with provider linkage and the immutable service
// code preserved. Dependencies: backend
// `GET|PUT /api/v1/service-prices/{id}` (read pricing.view +
// platform workspace, write pricing.manage + platform admin)
// and `GET|PUT /api/v1/pricing-ranges/{id}` (read pricing.view,
// write pricing.manage + re-approval, 409 on a second active
// range); both writes need a fresh step-up (middleware), so a
// `step_up_required` answer prompts for password/TOTP and
// retries once via the operations repository. No pricing.view = zero fetch (manage-only
// included — the detail provider is not even watched);
// view-only staff see no edit affordance; figures are
// live-only and never cached; a failed refresh keeps the
// loaded record visible but stale and pauses editing until a
// retry succeeds; server refusals show verbatim in the dialog.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/crm_operations/domain/entities/operations.dart';
import 'package:leadtend_app/features/crm_operations/presentation/controllers/operations_controller.dart';
import 'package:leadtend_app/features/crm_operations/presentation/widgets/admin_form_dialog.dart';
import 'package:material_ui/material_ui.dart';

/// Runs [action]; on `step_up_required`, prompts for proof and
/// retries exactly once. The proof is sent once, never stored.
Future<Result<T>> _withStepUp<T>(
  BuildContext context,
  WidgetRef ref,
  Future<Result<T>> Function() action,
) async {
  var result = await action();
  if (result.failureOrNull?.code == 'step_up_required' && context.mounted) {
    final proof = await showDialog<({String? password, String? code})>(
      context: context,
      builder: (_) => const _StepUpDialog(),
    );
    if (proof != null && context.mounted) {
      final stepped = await ref
          .read(operationsRepositoryProvider)
          .stepUp(password: proof.password, code: proof.code);
      if (context.mounted && stepped.isOk) result = await action();
    }
  }
  return result;
}

class _StepUpDialog extends StatefulWidget {
  const _StepUpDialog();

  @override
  State<_StepUpDialog> createState() => _StepUpDialogState();
}

class _StepUpDialogState extends State<_StepUpDialog> {
  final _password = TextEditingController();
  final _code = TextEditingController();

  @override
  void dispose() {
    _password.dispose();
    _code.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Confirm it is you'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            'This pricing change needs a fresh confirmation. '
            'Enter your password or your authenticator code.',
          ),
          const SizedBox(height: 14),
          TextField(
            key: const Key('stepup-password'),
            controller: _password,
            obscureText: true,
            autofillHints: const [AutofillHints.password],
            decoration: const InputDecoration(labelText: 'Password'),
          ),
          const SizedBox(height: 10),
          TextField(
            key: const Key('stepup-code'),
            controller: _code,
            keyboardType: TextInputType.number,
            autofillHints: const [AutofillHints.oneTimeCode],
            decoration: const InputDecoration(labelText: 'Authenticator code'),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(
          key: const Key('stepup-confirm'),
          onPressed: () => Navigator.pop(context, (
            password: _password.text.isEmpty ? null : _password.text,
            code: _code.text.trim().isEmpty ? null : _code.text.trim(),
          )),
          child: const Text('Confirm'),
        ),
      ],
    );
  }
}

Widget _noViewAccess() => const EmptyState(
  icon: Icons.lock_outline,
  title: 'No pricing access',
  message:
      'Your role does not include pricing.view, so this record '
      'was not fetched.',
);

Widget _staleBanner(String message, VoidCallback retry) => Column(
  crossAxisAlignment: CrossAxisAlignment.stretch,
  children: [
    NoticeBanner(
      message:
          'Refresh failed: $message Showing the last loaded '
          'record; editing is paused until a fresh load succeeds.',
      isError: true,
    ),
    const SizedBox(height: 10),
    Align(
      alignment: Alignment.centerLeft,
      child: OutlinedButton.icon(
        onPressed: retry,
        icon: const Icon(Icons.refresh),
        label: const Text('Try again'),
      ),
    ),
    const SizedBox(height: 16),
  ],
);

String _failureMessage(Object error) =>
    error is Failure ? error.message : error.toString();

// ---------------------------------------------------------------------
// Service price detail
// ---------------------------------------------------------------------

/// Fresh detail for one service price; [id] is the record id
/// from the pricing list. Edit replaces the whole record via
/// PUT, prefilled from this fresh GET.
class ServicePriceDetailPage extends ConsumerWidget {
  const ServicePriceDetailPage({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final caps = ref.watch(capabilitiesProvider);
    if (!caps.has(Perm.pricingView)) {
      // Gate before watching the detail provider: zero fetch.
      return Scaffold(
        appBar: AppBar(title: const Text('Service price')),
        body: _noViewAccess(),
      );
    }
    final canManage = caps.has(Perm.pricingManage);
    final detail = ref.watch(servicePriceDetailProvider(id));
    final record = detail.value;
    final stale = detail.hasError && record != null;
    final fresh = record != null && !detail.isLoading && !detail.hasError;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Service price'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh),
            onPressed: () => ref.invalidate(servicePriceDetailProvider(id)),
          ),
        ],
      ),
      body: record == null
          ? detail.hasError
                ? ErrorState(
                    failure: detail.error is Failure
                        ? detail.error! as Failure
                        : UnknownFailure(_failureMessage(detail.error!)),
                    onRetry: () =>
                        ref.invalidate(servicePriceDetailProvider(id)),
                  )
                : const SkeletonList()
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
              children: [
                PageBody(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (stale)
                        _staleBanner(
                          _failureMessage(detail.error!),
                          () => ref.invalidate(servicePriceDetailProvider(id)),
                        ),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              record.fields.str('service_name') ??
                                  record.fields.str('service_code') ??
                                  'Service',
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                          ),
                          StatusChip(
                            status: record.fields.boolean('is_active') == true
                                ? 'active'
                                : 'inactive',
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      if (canManage) ...[
                        Align(
                          alignment: Alignment.centerLeft,
                          child: FilledButton.icon(
                            key: const Key('edit-service-price'),
                            onPressed: fresh
                                ? () => _edit(context, ref, record)
                                : null,
                            icon: const Icon(Icons.edit_outlined),
                            label: const Text('Edit price'),
                          ),
                        ),
                        const SizedBox(height: 8),
                      ],
                      DetailRows(rows: _rows(record)),
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  List<(String, String?)> _rows(JsonRecord record) {
    final f = record.fields;
    return [
      ('Service code', f.str('service_code')),
      ('Service group', f.str('service_group')),
      ('Tagline', f.str('tagline')),
      ('Published price', f.str('price_label')),
      ('Effective price', Fmt.moneyUsd(f.integer('effective_price_usd'))),
      ('Base price', Fmt.moneyUsd(f.integer('base_price_usd'))),
      (
        'Discount',
        f.integer('discount_percent') == null
            ? null
            : '${f.integer('discount_percent')}%',
      ),
      ('Billing period', Fmt.humanize(f.str('billing_period'))),
      ('Price type', Fmt.humanize(f.str('price_type'))),
      ('Currency', f.str('currency')),
      (
        'Sort order',
        f.integer('sort_order') == null ? null : '${f.integer('sort_order')}',
      ),
      ('Paddle price id', f.str('paddle_price_id')),
      ('MoonPay paylink id', f.str('moonpay_paylink_id')),
      ('MoonPay paylink URL', f.str('moonpay_paylink_url')),
      ('Notes', f.str('notes')),
      ('Created', Fmt.dateTime(record.createdAt)),
      ('Updated', Fmt.dateTime(record.updatedAt)),
      ('Record id', record.id),
    ];
  }

  Future<void> _edit(
    BuildContext context,
    WidgetRef ref,
    JsonRecord record,
  ) async {
    final f = record.fields;
    final basePrice = TextEditingController(
      text: '${f.integer('base_price_usd') ?? ''}',
    );
    final discount = TextEditingController(
      text: '${f.integer('discount_percent') ?? 0}',
    );
    final sortOrder = TextEditingController(
      text: '${f.integer('sort_order') ?? 0}',
    );
    final notes = TextEditingController(text: f.str('notes') ?? '');
    var billingPeriod = f.str('billing_period') ?? 'one_time';
    var priceType = f.str('price_type') ?? 'starting';
    var isActive = f.boolean('is_active') ?? true;
    final saved = await showAdminFormDialog(
      context,
      title: 'Edit service price',
      submitLabel: 'Save price',
      onDispose: () {
        basePrice.dispose();
        discount.dispose();
        sortOrder.dispose();
        notes.dispose();
      },
      builder: () => StatefulBuilder(
        builder: (context, setDialogState) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              f.str('service_name') ?? f.str('service_code') ?? 'Service',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 4),
            const Text(
              'This replaces the whole published price. Submitted '
              'orders keep their snapshot, and provider links stay '
              'untouched.',
            ),
            const SizedBox(height: 12),
            AdminIntField(controller: basePrice, label: 'Base price (USD)'),
            const SizedBox(height: 12),
            AdminIntField(
              controller: discount,
              label: 'Discount percent (0–90)',
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: billingPeriod,
                    decoration: const InputDecoration(
                      labelText: 'Billing period',
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: 'one_time',
                        child: Text('One time'),
                      ),
                      DropdownMenuItem(
                        value: 'monthly',
                        child: Text('Monthly'),
                      ),
                      DropdownMenuItem(value: 'yearly', child: Text('Yearly')),
                      DropdownMenuItem(value: 'hourly', child: Text('Hourly')),
                    ],
                    onChanged: (v) {
                      if (v != null) setDialogState(() => billingPeriod = v);
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: priceType,
                    decoration: const InputDecoration(labelText: 'Price type'),
                    items: const [
                      DropdownMenuItem(
                        value: 'starting',
                        child: Text('Starting at'),
                      ),
                      DropdownMenuItem(value: 'fixed', child: Text('Fixed')),
                    ],
                    onChanged: (v) {
                      if (v != null) setDialogState(() => priceType = v);
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            AdminIntField(controller: sortOrder, label: 'Sort order'),
            const SizedBox(height: 12),
            TextField(
              controller: notes,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'Notes (optional)'),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Active'),
              value: isActive,
              onChanged: (v) => setDialogState(() => isActive = v),
            ),
          ],
        ),
      ),
      onSubmit: () async {
        final price = parsePositiveInt(basePrice.text);
        final discountValue = int.tryParse(discount.text.trim());
        final sortValue = int.tryParse(sortOrder.text.trim());
        if (price == null) {
          return const ValidationFailure('Base price must be positive.');
        }
        if (discountValue == null || discountValue < 0 || discountValue > 90) {
          return const ValidationFailure('Discount must be 0–90.');
        }
        if (sortValue == null) {
          return const ValidationFailure('Sort order must be a whole number.');
        }
        final result = await _withStepUp(
          context,
          ref,
          () => ref
              .read(operationsRepositoryProvider)
              .replaceServicePrice(
                record.id,
                ServicePriceInput(
                  // Immutable server-side; sent so the PUT body
                  // carries exactly the PriceInput fields.
                  serviceCode: f.str('service_code'),
                  basePriceUsd: price,
                  discountPercent: discountValue,
                  billingPeriod: billingPeriod,
                  priceType: priceType,
                  isActive: isActive,
                  sortOrder: sortValue,
                  // Provider linkage round-trips verbatim from
                  // the fresh GET so an edit never wipes it.
                  paddlePriceId: f.str('paddle_price_id'),
                  moonpayPaylinkId: f.str('moonpay_paylink_id'),
                  moonpayPaylinkUrl: f.str('moonpay_paylink_url'),
                  notes: notes.text.trim().isEmpty ? null : notes.text.trim(),
                ),
              ),
        );
        return result.failureOrNull;
      },
    );
    if (!saved || !context.mounted) return;
    ref.invalidate(servicePriceDetailProvider(id));
    ref.invalidate(pricingAdminProvider);
    showSnack(context, 'Service price updated.');
  }
}

// ---------------------------------------------------------------------
// Pricing range detail
// ---------------------------------------------------------------------

/// Fresh detail for one approved quote range; [id] is the
/// record id from the ranges list. Edit replaces the whole
/// range via PUT (re-approval), prefilled from this fresh GET.
class PricingRangeDetailPage extends ConsumerWidget {
  const PricingRangeDetailPage({super.key, required this.id});

  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final caps = ref.watch(capabilitiesProvider);
    if (!caps.has(Perm.pricingView)) {
      return Scaffold(
        appBar: AppBar(title: const Text('Quote range')),
        body: _noViewAccess(),
      );
    }
    final canManage = caps.has(Perm.pricingManage);
    final detail = ref.watch(pricingRangeDetailProvider(id));
    final range = detail.value;
    final stale = detail.hasError && range != null;
    final fresh = range != null && !detail.isLoading && !detail.hasError;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Quote range'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh),
            onPressed: () => ref.invalidate(pricingRangeDetailProvider(id)),
          ),
        ],
      ),
      body: range == null
          ? detail.hasError
                ? ErrorState(
                    failure: detail.error is Failure
                        ? detail.error! as Failure
                        : UnknownFailure(_failureMessage(detail.error!)),
                    onRetry: () =>
                        ref.invalidate(pricingRangeDetailProvider(id)),
                  )
                : const SkeletonList()
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
              children: [
                PageBody(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (stale)
                        _staleBanner(
                          _failureMessage(detail.error!),
                          () => ref.invalidate(pricingRangeDetailProvider(id)),
                        ),
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              Fmt.humanize(range.serviceCode),
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                          ),
                          StatusChip(
                            status: range.isActive ? 'active' : 'inactive',
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      if (canManage) ...[
                        Align(
                          alignment: Alignment.centerLeft,
                          child: FilledButton.icon(
                            key: const Key('edit-pricing-range'),
                            onPressed: fresh
                                ? () => _edit(context, ref, range)
                                : null,
                            icon: const Icon(Icons.edit_outlined),
                            label: const Text('Edit range'),
                          ),
                        ),
                        const SizedBox(height: 8),
                      ],
                      DetailRows(rows: _rows(range)),
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  List<(String, String?)> _rows(PricingRange range) {
    final f = range.fields;
    return [
      ('Service code', range.serviceCode),
      ('Minimum', Fmt.moneyUsd(range.minUsd)),
      ('Maximum', Fmt.moneyUsd(range.maxUsd)),
      ('Currency', range.currency),
      ('Notes', range.notes),
      ('Approved by', range.approvedBy),
      ('Approved', Fmt.dateTime(range.approvedAt)),
      ('Created', Fmt.dateTime(f.date('created_at'))),
      ('Updated', Fmt.dateTime(f.date('updated_at'))),
      ('Record id', range.id),
    ];
  }

  Future<void> _edit(
    BuildContext context,
    WidgetRef ref,
    PricingRange range,
  ) async {
    final minUsd = TextEditingController(text: '${range.minUsd ?? ''}');
    final maxUsd = TextEditingController(text: '${range.maxUsd ?? ''}');
    final notes = TextEditingController(text: range.notes ?? '');
    var isActive = range.isActive;
    final saved = await showAdminFormDialog(
      context,
      title: 'Edit quote range',
      submitLabel: 'Save range',
      onDispose: () {
        minUsd.dispose();
        maxUsd.dispose();
        notes.dispose();
      },
      builder: () => StatefulBuilder(
        builder: (context, setDialogState) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              Fmt.humanize(range.serviceCode),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 4),
            const Text(
              'Saving replaces the whole range and re-approves it. '
              'Only services with an active approved range may be '
              'quoted a figure.',
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: AdminIntField(controller: minUsd, label: 'Min (USD)'),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: AdminIntField(controller: maxUsd, label: 'Max (USD)'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: notes,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'Notes (optional)'),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Active'),
              value: isActive,
              onChanged: (v) => setDialogState(() => isActive = v),
            ),
          ],
        ),
      ),
      onSubmit: () async {
        final min = parsePositiveInt(minUsd.text);
        final max = parsePositiveInt(maxUsd.text);
        if (min == null || max == null) {
          return const ValidationFailure('Min and max must be positive.');
        }
        if (max < min) {
          return const ValidationFailure('Max must be at least the min.');
        }
        final result = await _withStepUp(
          context,
          ref,
          () => ref
              .read(operationsRepositoryProvider)
              .replacePricingRange(
                range.id,
                minUsd: min,
                maxUsd: max,
                notes: notes.text,
                isActive: isActive,
              ),
        );
        return result.failureOrNull;
      },
    );
    if (!saved || !context.mounted) return;
    ref.invalidate(pricingRangeDetailProvider(id));
    ref.invalidate(pricingRangesProvider);
    showSnack(context, 'Quote range updated.');
  }
}
