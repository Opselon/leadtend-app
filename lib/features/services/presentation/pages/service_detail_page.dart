import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/config/app_config.dart';
import 'package:leadtend_app/core/design_system/design_system.dart';
import 'package:leadtend_app/core/domain/bookmark.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/orders/orders.dart';
import 'package:leadtend_app/features/services/domain/entities/service.dart';
import 'package:leadtend_app/features/services/presentation/controllers/services_controller.dart';
import 'package:material_ui/material_ui.dart';

class ServiceDetailPage extends ConsumerStatefulWidget {
  const ServiceDetailPage({super.key, required this.serviceCode});
  final String serviceCode;

  @override
  ConsumerState<ServiceDetailPage> createState() => _ServiceDetailPageState();
}

class _ServiceDetailPageState extends ConsumerState<ServiceDetailPage> {
  String? _tierKey;
  final _selectedAddons = <String, int>{};
  final _customization = <String, String>{};
  final _requirements = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _requirements.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final plansAsync = ref.watch(servicePlansProvider(widget.serviceCode));
    final session = ref.watch(sessionProvider);
    final capabilities = ref.watch(capabilitiesProvider);
    final canOrder = session != null && capabilities.has(Perm.ordersCreate);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Service plans'),
        actions: [
          plansAsync.maybeWhen(
            data: (cached) {
              final name =
                  cached.value.tiers.firstOrNull?.fields.str('service_name') ??
                  Fmt.humanize(widget.serviceCode);
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  BookmarkButton(
                    bookmark: Bookmark(
                      kind: 'service',
                      id: widget.serviceCode,
                      title: name,
                      route: '/services/${widget.serviceCode}',
                    ),
                  ),
                  IconButton(
                    tooltip: 'Share service',
                    icon: const Icon(Icons.share_outlined),
                    onPressed: () => shareText(
                      '$name — LeadTend\n${AppConfig.websiteUrl}',
                      subject: name,
                    ),
                  ),
                ],
              );
            },
            orElse: () => const SizedBox.shrink(),
          ),
        ],
      ),
      body: plansAsync.when(
        data: (cached) {
          final plans = cached.value;
          _tierKey ??=
              plans.tiers
                  .where((t) => t.recommended)
                  .map((t) => t.tierKey)
                  .firstOrNull ??
              plans.tiers.firstOrNull?.tierKey;
          return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              PageBody(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    PageHeader(
                      title:
                          plans.tiers.firstOrNull?.fields.str('service_name') ??
                          Fmt.humanize(widget.serviceCode),
                      subtitle:
                          'Choose a plan. Final pricing is calculated '
                          'by LeadTend on the server — never in the app.',
                    ),
                    if (cached.isStale) ...[
                      StaleDataBanner(
                        fetchedAt: cached.fetchedAt,
                        onRetry: () => ref.invalidate(
                          servicePlansProvider(widget.serviceCode),
                        ),
                      ),
                      const SizedBox(height: 14),
                    ],
                    if (plans.tiers.isEmpty)
                      const EmptyState(
                        icon: Icons.inventory_2_outlined,
                        title: 'No published plans yet',
                        message:
                            'LeadTend has not published plans for '
                            'this service yet. Contact support and we '
                            'will scope it with you.',
                      )
                    else
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final columns = constraints.maxWidth >= 900
                              ? 3
                              : constraints.maxWidth >= 600
                              ? 2
                              : 1;
                          return GridView.builder(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            gridDelegate:
                                SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: columns,
                                  mainAxisSpacing: 14,
                                  crossAxisSpacing: 14,
                                  mainAxisExtent: 300,
                                ),
                            itemCount: plans.tiers.length,
                            itemBuilder: (context, index) {
                              final tier = plans.tiers[index];
                              return _TierCard(
                                tier: tier,
                                selected: _tierKey == tier.tierKey,
                                onTap: () =>
                                    setState(() => _tierKey = tier.tierKey),
                              );
                            },
                          );
                        },
                      ),
                    if (plans.addons.isNotEmpty) ...[
                      const SizedBox(height: 20),
                      SectionCard(
                        title: 'Add-ons',
                        subtitle: 'Optional extras; server pricing applies',
                        child: Column(
                          children: [
                            for (final addon in plans.addons)
                              _AddonTile(
                                addon: addon,
                                readOnly: !canOrder,
                                quantity: _selectedAddons[addon.key] ?? 0,
                                onChanged: (quantity) => setState(() {
                                  if (quantity <= 0) {
                                    _selectedAddons.remove(addon.key);
                                  } else {
                                    _selectedAddons[addon.key] = quantity;
                                  }
                                }),
                              ),
                          ],
                        ),
                      ),
                    ],
                    if (canOrder && plans.customizationFields.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      SectionCard(
                        title: 'Customize',
                        child: Column(
                          children: [
                            for (final field in plans.customizationFields)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 14),
                                child: field.options.isNotEmpty
                                    ? DropdownButtonFormField<String>(
                                        initialValue: _customization[field.key],
                                        decoration: InputDecoration(
                                          labelText: field.label,
                                        ),
                                        items: [
                                          for (final option in field.options)
                                            DropdownMenuItem(
                                              value: option,
                                              child: Text(option),
                                            ),
                                        ],
                                        onChanged: (value) => setState(
                                          () => _customization[field.key] =
                                              value ?? '',
                                        ),
                                      )
                                    : TextField(
                                        maxLines: field.type == 'textarea'
                                            ? 3
                                            : 1,
                                        decoration: InputDecoration(
                                          labelText: field.label,
                                        ),
                                        onChanged: (value) =>
                                            _customization[field.key] = value,
                                      ),
                              ),
                          ],
                        ),
                      ),
                    ],
                    if (canOrder) ...[
                      const SizedBox(height: 16),
                      SectionCard(
                        title: 'Requirements',
                        child: TextField(
                          controller: _requirements,
                          maxLines: 4,
                          decoration: const InputDecoration(
                            hintText: 'Goals, timeline, links, anything we should know…',
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 20),
                    if (session == null)
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          FilledButton.icon(
                            onPressed: () => context.go('/login'),
                            icon: const Icon(Icons.login_outlined),
                            label: const Text('Sign in to order'),
                          ),
                          const SizedBox(height: 10),
                          OutlinedButton.icon(
                            onPressed: () => context.go('/register'),
                            icon: const Icon(Icons.person_add_alt_outlined),
                            label: const Text('Create a free account'),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Browsing is free. Ordering needs an account '
                            'so your plan, agreement and billing stay '
                            'attached to your business.',
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onSurfaceVariant,
                                ),
                          ),
                        ],
                      )
                    else if (!canOrder)
                      const Card(
                        child: ListTile(
                          leading: Icon(Icons.lock_outline),
                          title: Text('Ordering is not enabled for your role'),
                          subtitle: Text(
                            'Your account can browse services. Contact '
                            'support if you need ordering access.',
                          ),
                        ),
                      )
                    else
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: _busy
                                  ? null
                                  : () => _createOrder(submit: false),
                              child: const Text('Save draft'),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: FilledButton(
                              key: const Key('service-order-submit'),
                              onPressed: _busy
                                  ? null
                                  : () => _createOrder(submit: true),
                              child: _busy
                                  ? const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Text('Submit order'),
                            ),
                          ),
                        ],
                      ),
                    const SizedBox(height: 20),
                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        OutlinedButton.icon(
                          onPressed: () => context.push('/compare'),
                          icon: const Icon(Icons.compare_arrows_outlined),
                          label: const Text('Compare services'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => context.push('/pricing'),
                          icon: const Icon(Icons.price_change_outlined),
                          label: const Text('All pricing'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => context.push('/faq'),
                          icon: const Icon(Icons.help_outline),
                          label: const Text('Help & FAQ'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => context.go('/support'),
                          icon: const Icon(Icons.support_agent_outlined),
                          label: const Text('Ask support'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          );
        },
        loading: () => const Padding(
          padding: EdgeInsets.all(20),
          child: PageBody(child: SkeletonCardGrid(cards: 3)),
        ),
        error: (error, _) => ErrorState(
          failure: error is Failure ? error : UnknownFailure(error.toString()),
          onRetry: () =>
              ref.invalidate(servicePlansProvider(widget.serviceCode)),
        ),
      ),
    );
  }

  Future<void> _createOrder({required bool submit}) async {
    final tierKey = _tierKey;
    if (tierKey == null) {
      showSnack(context, 'Choose a plan first.');
      return;
    }
    setState(() => _busy = true);
    final result = await ref
        .read(ordersRepositoryProvider)
        .create(
          serviceCode: widget.serviceCode,
          tierKey: tierKey,
          addons: [
            for (final entry in _selectedAddons.entries)
              (addonKey: entry.key, quantity: entry.value, option: null),
          ],
          customization: {
            for (final entry in _customization.entries)
              if (entry.value.trim().isNotEmpty) entry.key: entry.value.trim(),
          },
          requirements: _requirements.text,
          submit: submit,
        );
    if (!mounted) return;
    setState(() => _busy = false);
    result.fold((order) {
      ref.invalidate(ordersProvider);
      showSnack(context, submit ? 'Order submitted.' : 'Draft saved.');
      context.go('/orders/${order.id}');
    }, (failure) => showSnack(context, failure.message));
  }
}

class _TierCard extends StatelessWidget {
  const _TierCard({
    required this.tier,
    required this.selected,
    required this.onTap,
  });
  final ServiceTier tier;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      button: true,
      selected: selected,
      label:
          '${tier.name} plan, ${Fmt.moneyUsd(tier.priceUsd)} '
          '${Fmt.humanize(tier.billingPeriod)}'
          '${tier.recommended ? ', recommended' : ''}',
      child: Card(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(
            color: selected
                ? theme.colorScheme.primary
                : theme.colorScheme.outlineVariant,
            width: selected ? 2 : 1,
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(tier.name, style: theme.textTheme.titleLarge),
                    ),
                    if (tier.recommended)
                      const StatusChip(status: 'Recommended'),
                    Icon(
                      selected
                          ? Icons.radio_button_checked
                          : Icons.radio_button_unchecked,
                      color: theme.colorScheme.primary,
                    ),
                  ],
                ),
                if (tier.tagline != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    tier.tagline!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                Text(
                  Fmt.moneyUsd(tier.priceUsd),
                  style: theme.textTheme.headlineSmall?.copyWith(
                    color: theme.colorScheme.primary,
                  ),
                ),
                Text(Fmt.humanize(tier.billingPeriod)),
                const SizedBox(height: 12),
                Expanded(
                  child: ListView(
                    physics: const NeverScrollableScrollPhysics(),
                    children: [
                      for (final feature in tier.features)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                Icons.check_circle_outline,
                                size: 17,
                                color: theme.colorScheme.primary,
                              ),
                              const SizedBox(width: 8),
                              Expanded(child: Text(feature)),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AddonTile extends StatelessWidget {
  const _AddonTile({
    required this.addon,
    required this.quantity,
    required this.onChanged,
    this.readOnly = false,
  });
  final ServiceAddon addon;
  final int quantity;
  final ValueChanged<int> onChanged;
  final bool readOnly;

  @override
  Widget build(BuildContext context) {
    final isQuantity = addon.inputType == 'quantity';
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(addon.title),
      subtitle: Text(
        [
          if (addon.description != null) addon.description!,
          if (addon.minPriceUsd != null)
            'From ${Fmt.moneyUsd(addon.minPriceUsd)}',
        ].join(' · '),
      ),
      trailing: readOnly
          ? null
          : isQuantity
          ? Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: 'Decrease',
                  onPressed: quantity > 0
                      ? () => onChanged(quantity - 1)
                      : null,
                  icon: const Icon(Icons.remove_circle_outline),
                ),
                Text('$quantity'),
                IconButton(
                  tooltip: 'Increase',
                  onPressed: () => onChanged(quantity + 1),
                  icon: const Icon(Icons.add_circle_outline),
                ),
              ],
            )
          : Switch(
              value: quantity > 0,
              onChanged: (value) => onChanged(value ? 1 : 0),
            ),
    );
  }
}
