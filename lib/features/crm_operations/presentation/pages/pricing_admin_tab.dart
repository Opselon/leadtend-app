import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderOrFamily;
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/crm_operations/domain/entities/operations.dart';
import 'package:leadtend_app/features/crm_operations/presentation/controllers/operations_controller.dart';
import 'package:leadtend_app/features/crm_operations/presentation/pages/pricing_item_detail_page.dart';
import 'package:leadtend_app/features/crm_operations/presentation/widgets/admin_form_dialog.dart';
import 'package:leadtend_app/features/crm_operations/presentation/widgets/step_up_retry.dart';
import 'package:material_ui/material_ui.dart';

/// Pricing administration (issue #12): service prices, plan tiers,
/// add-ons and approved quote ranges.
///
/// Reads need `pricing.view`, writes `pricing.manage` (the server
/// additionally requires the platform workspace/admin and audits every
/// change; submitted orders keep their snapshot). Each section fetches
/// only when selected, so opening the tab costs one request and
/// read-only staff trigger no write affordances at all.
class PricingAdminTab extends ConsumerStatefulWidget {
  const PricingAdminTab({super.key});

  @override
  ConsumerState<PricingAdminTab> createState() => _PricingAdminTabState();
}

class _PricingAdminTabState extends ConsumerState<PricingAdminTab> {
  int _section = 0;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 4),
          child: PageBody(
            child: Align(
              alignment: Alignment.centerLeft,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: SegmentedButton<int>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: 0, label: Text('Prices')),
                    ButtonSegment(value: 1, label: Text('Tiers')),
                    ButtonSegment(value: 2, label: Text('Add-ons')),
                    ButtonSegment(value: 3, label: Text('Ranges')),
                    ButtonSegment(value: 4, label: Text('Quote check')),
                    ButtonSegment(value: 5, label: Text('Catalog')),
                  ],
                  selected: {_section},
                  onSelectionChanged: (selection) =>
                      setState(() => _section = selection.first),
                ),
              ),
            ),
          ),
        ),
        Expanded(
          child: switch (_section) {
            1 => const _TiersSection(),
            2 => const _AddonsSection(),
            3 => const _RangesSection(),
            4 => const _QuoteCheckSection(),
            5 => const _CatalogSection(),
            _ => const _PricesSection(),
          },
        ),
      ],
    );
  }
}

bool _canManage(WidgetRef ref) =>
    ref.watch(capabilitiesProvider).has(Perm.pricingManage);

Widget _errorRetry(WidgetRef ref, Object error, ProviderOrFamily provider) {
  return ErrorState(
    failure: error is Failure ? error : UnknownFailure(error.toString()),
    onRetry: () => ref.invalidate(provider),
  );
}

/// Searchable real-service picker backed by `GET /pricing-config`,
/// fetched only when a create dialog opens.
class _ServicePicker extends StatefulWidget {
  const _ServicePicker({
    required this.entries,
    required this.selectedCode,
    required this.onSelected,
  });
  final List<PricingConfigEntry> entries;
  final String? selectedCode;
  final ValueChanged<String> onSelected;

  @override
  State<_ServicePicker> createState() => _ServicePickerState();
}

class _ServicePickerState extends State<_ServicePicker> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final query = _query.trim().toLowerCase();
    final visible = widget.entries
        .where(
          (e) =>
              query.isEmpty ||
              e.serviceTitle.toLowerCase().contains(query) ||
              e.serviceCode.toLowerCase().contains(query),
        )
        .toList(growable: false);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          decoration: const InputDecoration(
            labelText: 'Search services',
            prefixIcon: Icon(Icons.search),
          ),
          onChanged: (value) => setState(() => _query = value),
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 220,
          child: visible.isEmpty
              ? const Center(child: Text('No services match the search.'))
              : ListView.builder(
                  itemCount: visible.length,
                  itemBuilder: (context, index) {
                    final entry = visible[index];
                    return RadioListTile<String>(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      value: entry.serviceCode,
                      // ignore: deprecated_member_use
                      groupValue: widget.selectedCode,
                      title: Text(entry.serviceTitle),
                      subtitle: Text(
                        '${entry.serviceCode}'
                        '${entry.quotable ? ' · quotable' : ''}',
                      ),
                      // ignore: deprecated_member_use
                      onChanged: (value) {
                        if (value != null) widget.onSelected(value);
                      },
                    );
                  },
                ),
        ),
      ],
    );
  }
}

Future<List<PricingConfigEntry>?> _loadConfig(
  BuildContext context,
  WidgetRef ref,
) async {
  final result = await ref.read(operationsRepositoryProvider).pricingConfig();
  if (!context.mounted) return null;
  final failure = result.failureOrNull;
  if (failure != null) {
    showSnack(context, failure.message);
    return null;
  }
  return result.valueOrNull ?? const [];
}

// ---------------------------------------------------------------------
// Service prices
// ---------------------------------------------------------------------

class _PricesSection extends ConsumerStatefulWidget {
  const _PricesSection();

  @override
  ConsumerState<_PricesSection> createState() => _PricesSectionState();
}

class _PricesSectionState extends ConsumerState<_PricesSection> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final canManage = _canManage(ref);
    final pricing = ref.watch(pricingAdminProvider);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
          child: PageBody(
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    decoration: const InputDecoration(
                      labelText: 'Search service prices',
                      prefixIcon: Icon(Icons.search),
                    ),
                    onChanged: (value) => setState(() => _query = value),
                  ),
                ),
                if (canManage) ...[
                  const SizedBox(width: 12),
                  FilledButton.icon(
                    onPressed: () => _create(context, ref),
                    icon: const Icon(Icons.add),
                    label: const Text('New price'),
                  ),
                ],
              ],
            ),
          ),
        ),
        Expanded(
          child: pricing.when(
            data: (page) {
              final query = _query.trim().toLowerCase();
              final items = page.items
                  .where(
                    (r) =>
                        query.isEmpty ||
                        (r.fields.str('service_name') ?? '')
                            .toLowerCase()
                            .contains(query) ||
                        (r.fields.str('service_code') ?? '')
                            .toLowerCase()
                            .contains(query),
                  )
                  .toList(growable: false);
              if (items.isEmpty) {
                return const EmptyState(
                  icon: Icons.sell_outlined,
                  title: 'No service prices',
                  message: 'Published service prices will appear here.',
                );
              }
              return RefreshIndicator(
                onRefresh: () async => ref.invalidate(pricingAdminProvider),
                child: ListView.builder(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
                  itemCount: items.length,
                  itemBuilder: (context, index) {
                    final record = items[index];
                    final f = record.fields;
                    final active = f.boolean('is_active') == true;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: PageBody(
                        child: Card(
                          child: ListTile(
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) =>
                                    ServicePriceDetailPage(id: record.id),
                              ),
                            ),
                            title: Text(
                              f.str('service_name') ??
                                  f.str('service_code') ??
                                  'Service',
                            ),
                            subtitle: Text(
                              '${Fmt.moneyUsd(f.integer('effective_price_usd'))}'
                              ' · ${Fmt.humanize(f.str('billing_period'))}'
                              ' · ${Fmt.humanize(f.str('price_type'))}'
                              '${(f.integer('discount_percent') ?? 0) > 0 ? ' · ${f.integer('discount_percent')}% off ${Fmt.moneyUsd(f.integer('base_price_usd'))}' : ''}',
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                StatusChip(
                                  status: active ? 'active' : 'inactive',
                                ),
                                if (canManage)
                                  PopupMenuButton<String>(
                                    tooltip: 'Price actions',
                                    onSelected: (action) {
                                      if (action == 'edit') {
                                        _edit(context, ref, record);
                                      } else if (action == 'toggle') {
                                        _toggleActive(context, ref, record);
                                      } else if (action == 'delete') {
                                        _delete(context, ref, record);
                                      }
                                    },
                                    itemBuilder: (context) => [
                                      const PopupMenuItem(
                                        value: 'edit',
                                        child: Text('Edit price'),
                                      ),
                                      PopupMenuItem(
                                        value: 'toggle',
                                        child: Text(
                                          active ? 'Deactivate' : 'Activate',
                                        ),
                                      ),
                                      const PopupMenuItem(
                                        value: 'delete',
                                        child: Text('Delete'),
                                      ),
                                    ],
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              );
            },
            loading: () => const SkeletonList(),
            error: (error, _) => _errorRetry(ref, error, pricingAdminProvider),
          ),
        ),
      ],
    );
  }

  ServicePriceInput _inputFrom(
    JsonRecord? record, {
    required int basePriceUsd,
    required int discountPercent,
    required String billingPeriod,
    required String priceType,
    required bool isActive,
    String? serviceCode,
  }) {
    final f = record?.fields;
    return ServicePriceInput(
      serviceCode: serviceCode,
      basePriceUsd: basePriceUsd,
      discountPercent: discountPercent,
      billingPeriod: billingPeriod,
      priceType: priceType,
      isActive: isActive,
      // Untouched fields round-trip verbatim so an edit never wipes
      // provider linkage, ordering or notes.
      sortOrder: f?.integer('sort_order') ?? 0,
      paddlePriceId: f?.str('paddle_price_id'),
      moonpayPaylinkId: f?.str('moonpay_paylink_id'),
      moonpayPaylinkUrl: f?.str('moonpay_paylink_url'),
      notes: f?.str('notes'),
    );
  }

  Future<void> _create(BuildContext context, WidgetRef ref) async {
    final entries = await _loadConfig(context, ref);
    if (entries == null || !context.mounted) return;
    String? serviceCode;
    final basePrice = TextEditingController();
    final discount = TextEditingController(text: '0');
    var billingPeriod = 'one_time';
    var priceType = 'starting';
    var isActive = true;
    final saved = await showAdminFormDialog(
      context,
      title: 'New service price',
      submitLabel: 'Create price',
      onDispose: () {
        basePrice.dispose();
        discount.dispose();
      },
      builder: () => StatefulBuilder(
        builder: (context, setDialogState) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _ServicePicker(
              entries: entries,
              selectedCode: serviceCode,
              onSelected: (code) => setDialogState(() => serviceCode = code),
            ),
            const SizedBox(height: 12),
            AdminIntField(controller: basePrice, label: 'Base price (USD)'),
            const SizedBox(height: 12),
            AdminIntField(
              controller: discount,
              label: 'Discount percent (0–90)',
            ),
            const SizedBox(height: 12),
            _periodAndType(
              billingPeriod: billingPeriod,
              priceType: priceType,
              onPeriod: (v) => setDialogState(() => billingPeriod = v),
              onType: (v) => setDialogState(() => priceType = v),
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
        if (serviceCode == null) {
          return const ValidationFailure('Choose a service.');
        }
        if (price == null) {
          return const ValidationFailure('Base price must be positive.');
        }
        if (discountValue == null || discountValue < 0 || discountValue > 90) {
          return const ValidationFailure('Discount must be 0–90.');
        }
        final result = await runWithStepUpRetry(
          context,
          ref,
          reason: 'Creating a service price',
          action: () => ref
              .read(operationsRepositoryProvider)
              .createServicePrice(
                _inputFrom(
                  null,
                  serviceCode: serviceCode,
                  basePriceUsd: price,
                  discountPercent: discountValue,
                  billingPeriod: billingPeriod,
                  priceType: priceType,
                  isActive: isActive,
                ),
              ),
        );
        return result.failureOrNull;
      },
    );
    if (!saved || !context.mounted) return;
    ref.invalidate(pricingAdminProvider);
    showSnack(context, 'Service price created.');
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
              'Submitted orders keep their price snapshot; this changes '
              'the published catalog price only. Provider links stay '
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
            _periodAndType(
              billingPeriod: billingPeriod,
              priceType: priceType,
              onPeriod: (v) => setDialogState(() => billingPeriod = v),
              onType: (v) => setDialogState(() => priceType = v),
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
        if (price == null) {
          return const ValidationFailure('Base price must be positive.');
        }
        if (discountValue == null || discountValue < 0 || discountValue > 90) {
          return const ValidationFailure('Discount must be 0–90.');
        }
        final result = await runWithStepUpRetry(
          context,
          ref,
          reason: 'Changing a service price',
          action: () => ref
              .read(operationsRepositoryProvider)
              .updateServicePrice(
                record.id,
                _inputFrom(
                  record,
                  basePriceUsd: price,
                  discountPercent: discountValue,
                  billingPeriod: billingPeriod,
                  priceType: priceType,
                  isActive: isActive,
                ),
              ),
        );
        return result.failureOrNull;
      },
    );
    if (!saved || !context.mounted) return;
    ref.invalidate(pricingAdminProvider);
    showSnack(context, 'Service price updated.');
  }

  Future<void> _toggleActive(
    BuildContext context,
    WidgetRef ref,
    JsonRecord record,
  ) async {
    final f = record.fields;
    final active = f.boolean('is_active') == true;
    final name = f.str('service_name') ?? f.str('service_code') ?? 'Service';
    final confirmed = await confirmDialog(
      context,
      title: active ? 'Deactivate price?' : 'Activate price?',
      message: active
          ? 'The published price for $name will stop being offered. '
                'Existing orders keep their snapshot.'
          : 'The price for $name will be published again.',
      confirmLabel: active ? 'Deactivate' : 'Activate',
      destructive: active,
    );
    if (!confirmed || !context.mounted) return;
    final result = await runWithStepUpRetry(
      context,
      ref,
      reason: 'Changing a service price',
      action: () => ref
          .read(operationsRepositoryProvider)
          .updateServicePrice(
            record.id,
            _inputFrom(
              record,
              basePriceUsd: f.integer('base_price_usd') ?? 0,
              discountPercent: f.integer('discount_percent') ?? 0,
              billingPeriod: f.str('billing_period') ?? 'one_time',
              priceType: f.str('price_type') ?? 'starting',
              isActive: !active,
            ),
          ),
    );
    if (!context.mounted) return;
    result.fold((_) {
      ref.invalidate(pricingAdminProvider);
      showSnack(context, active ? 'Price deactivated.' : 'Price active.');
    }, (failure) => showSnack(context, failure.message));
  }

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    JsonRecord record,
  ) async {
    final name =
        record.fields.str('service_name') ??
        record.fields.str('service_code') ??
        'Service';
    final confirmed = await confirmDialog(
      context,
      title: 'Delete service price?',
      message:
          'The price record for $name will be deleted. Prefer '
          'deactivating if you may publish it again. Existing orders '
          'keep their snapshot.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!confirmed || !context.mounted) return;
    final result = await runWithStepUpRetry(
      context,
      ref,
      reason: 'Deleting a service price',
      action: () =>
          ref.read(operationsRepositoryProvider).deleteServicePrice(record.id),
    );
    if (!context.mounted) return;
    result.fold((_) {
      ref.invalidate(pricingAdminProvider);
      showSnack(context, 'Service price deleted.');
    }, (failure) => showSnack(context, failure.message));
  }
}

Widget _periodAndType({
  required String billingPeriod,
  required String priceType,
  required ValueChanged<String> onPeriod,
  required ValueChanged<String> onType,
}) {
  return Row(
    children: [
      Expanded(
        child: DropdownButtonFormField<String>(
          isExpanded: true,
          initialValue: billingPeriod,
          decoration: const InputDecoration(labelText: 'Billing period'),
          items: const [
            DropdownMenuItem(value: 'one_time', child: Text('One time')),
            DropdownMenuItem(value: 'monthly', child: Text('Monthly')),
            DropdownMenuItem(value: 'yearly', child: Text('Yearly')),
            DropdownMenuItem(value: 'hourly', child: Text('Hourly')),
          ],
          onChanged: (v) {
            if (v != null) onPeriod(v);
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
            DropdownMenuItem(value: 'starting', child: Text('Starting at')),
            DropdownMenuItem(value: 'fixed', child: Text('Fixed')),
          ],
          onChanged: (v) {
            if (v != null) onType(v);
          },
        ),
      ),
    ],
  );
}

// ---------------------------------------------------------------------
// Plan tiers
// ---------------------------------------------------------------------

class _TiersSection extends ConsumerStatefulWidget {
  const _TiersSection();

  @override
  ConsumerState<_TiersSection> createState() => _TiersSectionState();
}

class _TiersSectionState extends ConsumerState<_TiersSection> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final canManage = _canManage(ref);
    final tiers = ref.watch(pricingTiersProvider);
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
          child: PageBody(
            child: TextField(
              decoration: const InputDecoration(
                labelText: 'Search plan tiers',
                prefixIcon: Icon(Icons.search),
              ),
              onChanged: (value) => setState(() => _query = value),
            ),
          ),
        ),
        Expanded(
          child: tiers.when(
            data: (page) {
              final query = _query.trim().toLowerCase();
              final items = page.items
                  .where(
                    (r) =>
                        query.isEmpty ||
                        (r.fields.str('service_name') ?? '')
                            .toLowerCase()
                            .contains(query) ||
                        (r.fields.str('service_code') ?? '')
                            .toLowerCase()
                            .contains(query) ||
                        (r.fields.str('name') ?? '').toLowerCase().contains(
                          query,
                        ),
                  )
                  .toList(growable: false);
              if (items.isEmpty) {
                return const EmptyState(
                  icon: Icons.layers_outlined,
                  title: 'No plan tiers',
                  message: 'Service plan tiers will appear here.',
                );
              }
              return RefreshIndicator(
                onRefresh: () async => ref.invalidate(pricingTiersProvider),
                child: ListView.builder(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
                  itemCount: items.length,
                  itemBuilder: (context, index) {
                    final record = items[index];
                    final f = record.fields;
                    final active = f.boolean('is_active') == true;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: PageBody(
                        child: Card(
                          child: ListTile(
                            title: Text(
                              '${f.str('service_name') ?? f.str('service_code') ?? 'Service'}'
                              ' · ${f.str('name') ?? Fmt.humanize(f.str('tier_key'))}',
                            ),
                            subtitle: Text(
                              '${Fmt.moneyUsd(f.integer('price_usd'))}'
                              ' · ${Fmt.humanize(f.str('billing_period'))}'
                              '${f.boolean('is_recommended') == true ? ' · Recommended' : ''}',
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                StatusChip(
                                  status: active ? 'active' : 'inactive',
                                ),
                                if (canManage)
                                  IconButton(
                                    tooltip: 'Edit tier price',
                                    icon: const Icon(Icons.edit_outlined),
                                    onPressed: () =>
                                        _edit(context, ref, record),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              );
            },
            loading: () => const SkeletonList(),
            error: (error, _) => _errorRetry(ref, error, pricingTiersProvider),
          ),
        ),
      ],
    );
  }

  Future<void> _edit(
    BuildContext context,
    WidgetRef ref,
    JsonRecord record,
  ) async {
    final f = record.fields;
    final isBasic = f.str('tier_key') == 'basic';
    final price = TextEditingController(
      text: '${f.integer('price_usd') ?? ''}',
    );
    var isActive = f.boolean('is_active') ?? true;
    final saved = await showAdminFormDialog(
      context,
      title: 'Edit plan tier',
      submitLabel: 'Save tier',
      onDispose: price.dispose,
      builder: () => StatefulBuilder(
        builder: (context, setDialogState) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '${f.str('service_name') ?? f.str('service_code') ?? 'Service'}'
              ' · ${f.str('name') ?? Fmt.humanize(f.str('tier_key'))}',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 12),
            AdminIntField(
              controller: price,
              label: 'Tier price (USD)',
              enabled: !isBasic,
              helperText: isBasic
                  ? 'Basic follows the published service price; edit '
                        'the service price instead.'
                  : null,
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
        final value = parsePositiveInt(price.text);
        if (value == null) {
          return const ValidationFailure('Tier price must be positive.');
        }
        final result = await runWithStepUpRetry(
          context,
          ref,
          reason: 'Changing a pricing tier',
          action: () => ref
              .read(operationsRepositoryProvider)
              .updatePricingTier(
                record.id,
                priceUsd: value,
                isActive: isActive,
                paddlePriceId: f.str('paddle_price_id'),
                moonpayPaylinkId: f.str('moonpay_paylink_id'),
                moonpayPaylinkUrl: f.str('moonpay_paylink_url'),
              ),
        );
        return result.failureOrNull;
      },
    );
    if (!saved || !context.mounted) return;
    ref.invalidate(pricingTiersProvider);
    showSnack(context, 'Plan tier updated.');
  }
}

// ---------------------------------------------------------------------
// Add-ons
// ---------------------------------------------------------------------

class _AddonsSection extends ConsumerWidget {
  const _AddonsSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final canManage = _canManage(ref);
    final addons = ref.watch(pricingAddonsProvider);
    return addons.when(
      data: (page) {
        if (page.items.isEmpty) {
          return const EmptyState(
            icon: Icons.extension_outlined,
            title: 'No add-ons',
            message: 'The add-on catalog will appear here.',
          );
        }
        return RefreshIndicator(
          onRefresh: () async => ref.invalidate(pricingAddonsProvider),
          child: ListView.builder(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
            itemCount: page.items.length,
            itemBuilder: (context, index) {
              final record = page.items[index];
              final f = record.fields;
              final active = f.boolean('is_active') == true;
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: PageBody(
                  child: Card(
                    child: ListTile(
                      title: Text(f.str('title') ?? f.str('addon_key') ?? ''),
                      subtitle: Text(
                        '${f.integer('price_percent') ?? '—'}% of plan price'
                        ' · minimum ${Fmt.moneyUsd(f.integer('min_price_usd'))}'
                        '${f.str('category') == null ? '' : ' · ${f.str('category')}'}',
                      ),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          StatusChip(status: active ? 'active' : 'inactive'),
                          if (canManage)
                            IconButton(
                              tooltip: 'Edit add-on price',
                              icon: const Icon(Icons.edit_outlined),
                              onPressed: () => _edit(context, ref, record),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        );
      },
      loading: () => const SkeletonList(),
      error: (error, _) => _errorRetry(ref, error, pricingAddonsProvider),
    );
  }

  Future<void> _edit(
    BuildContext context,
    WidgetRef ref,
    JsonRecord record,
  ) async {
    final f = record.fields;
    final percent = TextEditingController(
      text: '${f.integer('price_percent') ?? ''}',
    );
    final minimum = TextEditingController(
      text: '${f.integer('min_price_usd') ?? ''}',
    );
    var isActive = f.boolean('is_active') ?? true;
    final saved = await showAdminFormDialog(
      context,
      title: 'Edit add-on price',
      submitLabel: 'Save add-on',
      onDispose: () {
        percent.dispose();
        minimum.dispose();
      },
      builder: () => StatefulBuilder(
        builder: (context, setDialogState) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              f.str('title') ?? f.str('addon_key') ?? 'Add-on',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            if (f.str('description') != null) ...[
              const SizedBox(height: 4),
              Text(f.str('description')!),
            ],
            const SizedBox(height: 12),
            AdminIntField(
              controller: percent,
              label: 'Price percent of plan (1–100)',
            ),
            const SizedBox(height: 12),
            AdminIntField(controller: minimum, label: 'Minimum price (USD)'),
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
        final percentValue = int.tryParse(percent.text.trim());
        final minimumValue = parsePositiveInt(minimum.text);
        if (percentValue == null || percentValue < 1 || percentValue > 100) {
          return const ValidationFailure('Price percent must be 1–100.');
        }
        if (minimumValue == null) {
          return const ValidationFailure('Minimum price must be positive.');
        }
        final result = await runWithStepUpRetry(
          context,
          ref,
          reason: 'Changing a pricing add-on',
          action: () => ref
              .read(operationsRepositoryProvider)
              .updatePricingAddon(
                f.str('addon_key') ?? '',
                pricePercent: percentValue,
                minPriceUsd: minimumValue,
                isActive: isActive,
              ),
        );
        return result.failureOrNull;
      },
    );
    if (!saved || !context.mounted) return;
    ref.invalidate(pricingAddonsProvider);
    showSnack(context, 'Add-on updated.');
  }
}

// ---------------------------------------------------------------------
// Approved quote ranges
// ---------------------------------------------------------------------

class _RangesSection extends ConsumerWidget {
  const _RangesSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final canManage = _canManage(ref);
    final ranges = ref.watch(pricingRangesProvider);
    return Column(
      children: [
        if (canManage)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
            child: PageBody(
              child: Align(
                alignment: Alignment.centerRight,
                child: FilledButton.icon(
                  onPressed: () => _create(context, ref),
                  icon: const Icon(Icons.add),
                  label: const Text('New range'),
                ),
              ),
            ),
          ),
        Expanded(
          child: ranges.when(
            data: (items) {
              if (items.isEmpty) {
                return const EmptyState(
                  icon: Icons.price_change_outlined,
                  title: 'No quote ranges',
                  message:
                      'Services without an active approved range are '
                      'not quotable.',
                );
              }
              return RefreshIndicator(
                onRefresh: () async => ref.invalidate(pricingRangesProvider),
                child: ListView.builder(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
                  itemCount: items.length,
                  itemBuilder: (context, index) {
                    final range = items[index];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: PageBody(
                        child: Card(
                          child: ListTile(
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) =>
                                    PricingRangeDetailPage(id: range.id),
                              ),
                            ),
                            title: Text(Fmt.humanize(range.serviceCode)),
                            subtitle: Text(
                              '${Fmt.moneyUsd(range.minUsd)} – '
                              '${Fmt.moneyUsd(range.maxUsd)}'
                              '${range.notes == null ? '' : ' · ${range.notes}'}',
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                StatusChip(
                                  status: range.isActive
                                      ? 'active'
                                      : 'inactive',
                                ),
                                if (canManage)
                                  PopupMenuButton<String>(
                                    tooltip: 'Range actions',
                                    onSelected: (action) {
                                      if (action == 'toggle') {
                                        _toggle(context, ref, range);
                                      } else if (action == 'delete') {
                                        _delete(context, ref, range);
                                      }
                                    },
                                    itemBuilder: (context) => [
                                      PopupMenuItem(
                                        value: 'toggle',
                                        child: Text(
                                          range.isActive
                                              ? 'Deactivate'
                                              : 'Activate',
                                        ),
                                      ),
                                      const PopupMenuItem(
                                        value: 'delete',
                                        child: Text('Delete'),
                                      ),
                                    ],
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              );
            },
            loading: () => const SkeletonList(),
            error: (error, _) => _errorRetry(ref, error, pricingRangesProvider),
          ),
        ),
      ],
    );
  }

  Future<void> _create(BuildContext context, WidgetRef ref) async {
    final entries = await _loadConfig(context, ref);
    if (entries == null || !context.mounted) return;
    String? serviceCode;
    final minUsd = TextEditingController();
    final maxUsd = TextEditingController();
    final notes = TextEditingController();
    final saved = await showAdminFormDialog(
      context,
      title: 'New quote range',
      submitLabel: 'Create range',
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
            const Text(
              'Only services with an active approved range may be quoted '
              'a figure.',
            ),
            const SizedBox(height: 12),
            _ServicePicker(
              entries: entries,
              selectedCode: serviceCode,
              onSelected: (code) => setDialogState(() => serviceCode = code),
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
              decoration: const InputDecoration(labelText: 'Notes (optional)'),
            ),
          ],
        ),
      ),
      onSubmit: () async {
        final min = parsePositiveInt(minUsd.text);
        final max = parsePositiveInt(maxUsd.text);
        if (serviceCode == null) {
          return const ValidationFailure('Choose a service.');
        }
        if (min == null || max == null) {
          return const ValidationFailure('Min and max must be positive.');
        }
        if (max < min) {
          return const ValidationFailure('Max must be at least the min.');
        }
        final result = await runWithStepUpRetry(
          context,
          ref,
          reason: 'Creating a quote range',
          action: () => ref
              .read(operationsRepositoryProvider)
              .createPricingRange(
                serviceCode: serviceCode!,
                minUsd: min,
                maxUsd: max,
                notes: notes.text,
              ),
        );
        return result.failureOrNull;
      },
    );
    if (!saved || !context.mounted) return;
    ref.invalidate(pricingRangesProvider);
    showSnack(context, 'Quote range created.');
  }

  Future<void> _toggle(
    BuildContext context,
    WidgetRef ref,
    PricingRange range,
  ) async {
    final confirmed = await confirmDialog(
      context,
      title: range.isActive ? 'Deactivate range?' : 'Activate range?',
      message: range.isActive
          ? '${Fmt.humanize(range.serviceCode)} will stop being quotable '
                'until an active range exists again.'
          : '${Fmt.humanize(range.serviceCode)} becomes quotable inside '
                '${Fmt.moneyUsd(range.minUsd)} – ${Fmt.moneyUsd(range.maxUsd)}.',
      confirmLabel: range.isActive ? 'Deactivate' : 'Activate',
      destructive: range.isActive,
    );
    if (!confirmed || !context.mounted) return;
    final result = await runWithStepUpRetry(
      context,
      ref,
      reason: 'Changing a quote range',
      action: () => ref
          .read(operationsRepositoryProvider)
          .setPricingRangeActive(range.id, isActive: !range.isActive),
    );
    if (!context.mounted) return;
    result.fold((_) {
      ref.invalidate(pricingRangesProvider);
      showSnack(
        context,
        range.isActive ? 'Range deactivated.' : 'Range active.',
      );
    }, (failure) => showSnack(context, failure.message));
  }

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    PricingRange range,
  ) async {
    final confirmed = await confirmDialog(
      context,
      title: 'Delete quote range?',
      message:
          'The approved range for ${Fmt.humanize(range.serviceCode)} '
          '(${Fmt.moneyUsd(range.minUsd)} – ${Fmt.moneyUsd(range.maxUsd)}) '
          'will be deleted.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!confirmed || !context.mounted) return;
    final result = await runWithStepUpRetry(
      context,
      ref,
      reason: 'Deleting a quote range',
      action: () =>
          ref.read(operationsRepositoryProvider).deletePricingRange(range.id),
    );
    if (!context.mounted) return;
    result.fold((_) {
      ref.invalidate(pricingRangesProvider);
      showSnack(context, 'Quote range deleted.');
    }, (failure) => showSnack(context, failure.message));
  }
}

/// Quote guardrail check (
/// `POST /api/v1/pricing-config/check`, pricing.view — the tab
/// itself already requires that key). The text is checked
/// against approved ranges only; nothing is sent or stored.
class _QuoteCheckSection extends ConsumerStatefulWidget {
  const _QuoteCheckSection();

  @override
  ConsumerState<_QuoteCheckSection> createState() => _QuoteCheckSectionState();
}

class _QuoteCheckSectionState extends ConsumerState<_QuoteCheckSection> {
  final _text = TextEditingController();
  bool _busy = false;
  PricingCheckResult? _result;
  String? _error;
  int _generation = 0;

  @override
  void dispose() {
    _generation++;
    _text.dispose();
    super.dispose();
  }

  Future<void> _check() async {
    final text = _text.text.trim();
    if (text.isEmpty || _busy) return;
    final generation = ++_generation;
    setState(() {
      _busy = true;
      _error = null;
    });
    final result = await ref
        .read(operationsRepositoryProvider)
        .checkPricingText(text);
    if (!mounted || generation != _generation) return;
    setState(() {
      _busy = false;
      _result = result.valueOrNull;
      _error = result.failureOrNull?.message;
    });
  }

  @override
  Widget build(BuildContext context) {
    final result = _result;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
      children: [
        PageBody(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Paste quote text to check every figure against '
                'the approved pricing ranges. Nothing is sent or '
                'stored — this only reports guardrail violations.',
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _text,
                maxLines: 6,
                decoration: const InputDecoration(
                  labelText: 'Quote text',
                  hintText: 'e.g. Website build: 2500 USD fixed',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerLeft,
                child: FilledButton.icon(
                  onPressed: _busy ? null : _check,
                  icon: const Icon(Icons.fact_check_outlined),
                  label: Text(_busy ? 'Checking…' : 'Check text'),
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 16),
                NoticeBanner(message: _error!, isError: true),
              ],
              if (result != null) ...[
                const SizedBox(height: 16),
                NoticeBanner(
                  message: result.quotableAsWritten
                      ? 'Quotable as written — every figure is '
                            'inside an approved range.'
                      : 'Not quotable as written — '
                            '${result.violations.length} guardrail '
                            'violation(s) below.',
                  isError: !result.quotableAsWritten,
                ),
                for (final violation in result.violations)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.warning_amber_outlined),
                    title: Text(Fmt.humanize(violation.code)),
                    subtitle: Text(violation.detail),
                  ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// Marketed-services catalog (`GET /api/v1/services`,
/// services.view). Pricing model types only — the backend
/// deliberately carries no prices here. Without `services.view`
/// this fetches nothing and says so.
class _CatalogSection extends ConsumerStatefulWidget {
  const _CatalogSection();

  @override
  ConsumerState<_CatalogSection> createState() => _CatalogSectionState();
}

class _CatalogSectionState extends ConsumerState<_CatalogSection> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final caps = ref.watch(capabilitiesProvider);
    if (!caps.has(Perm.servicesView)) {
      return const EmptyState(
        icon: Icons.lock_outline,
        title: 'No catalog access',
        message:
            'Your role does not include the services catalog '
            '(services.view). Nothing was fetched.',
      );
    }
    final catalog = ref.watch(servicesCatalogProvider);
    return catalog.when(
      data: (items) {
        final query = _query.trim().toLowerCase();
        final visible = items
            .where(
              (s) =>
                  query.isEmpty ||
                  s.title.toLowerCase().contains(query) ||
                  s.code.toLowerCase().contains(query),
            )
            .toList(growable: false);
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
              child: PageBody(
                child: TextField(
                  decoration: InputDecoration(
                    labelText: 'Search ${items.length} services',
                    prefixIcon: const Icon(Icons.search),
                  ),
                  onChanged: (value) => setState(() => _query = value),
                ),
              ),
            ),
            Expanded(
              child: visible.isEmpty
                  ? const EmptyState(
                      icon: Icons.miscellaneous_services_outlined,
                      title: 'No services match',
                      message: 'Try a different search.',
                    )
                  : RefreshIndicator(
                      onRefresh: () async =>
                          ref.invalidate(servicesCatalogProvider),
                      child: ListView.builder(
                        physics: const AlwaysScrollableScrollPhysics(),
                        padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
                        itemCount: visible.length,
                        itemBuilder: (context, index) {
                          final service = visible[index];
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: PageBody(
                              child: Card(
                                child: ListTile(
                                  title: Text(service.title),
                                  subtitle: Text(
                                    [
                                      service.code,
                                      if (service.group != null)
                                        Fmt.humanize(service.group),
                                      if (service.tagline != null)
                                        service.tagline!,
                                      if (service.pricingModels.isNotEmpty)
                                        'Pricing: '
                                            '${service.pricingModels.map(Fmt.humanize).join(', ')}',
                                    ].join('\n'),
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
            ),
          ],
        );
      },
      loading: () => const LoadingState(),
      error: (error, _) => _errorRetry(ref, error, servicesCatalogProvider),
    );
  }
}
