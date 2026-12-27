import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/core/design_system/design_system.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/services/domain/entities/service.dart';
import 'package:leadtend_app/features/services/domain/usecases/services_usecases.dart';
import 'package:leadtend_app/features/services/presentation/controllers/services_controller.dart';
import 'package:material_ui/material_ui.dart';

/// Public catalog: the real published services and starting prices,
/// browsable without an account. Search, group filter and sort run over
/// the fetched catalog; prices are exactly what the backend publishes.
class ServicesPage extends ConsumerStatefulWidget {
  const ServicesPage({super.key});

  @override
  ConsumerState<ServicesPage> createState() => _ServicesPageState();
}

class _ServicesPageState extends ConsumerState<ServicesPage> {
  String _query = '';
  String? _group;
  ServiceSort _sort = ServiceSort.featured;
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _clearFilters() {
    _searchController.clear();
    setState(() {
      _query = '';
      _group = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final catalog = ref.watch(catalogProvider);
    return Column(
      children: [
        const PageHeader(
          title: 'Services',
          subtitle:
              'Published LeadTend services and starting prices — '
              'no account needed to browse',
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
          child: PageBody(
            child: Row(
              children: [
                Expanded(
                  child: SearchField(
                    hint: 'Search services…',
                    controller: _searchController,
                    onChanged: (value) => setState(() => _query = value),
                  ),
                ),
                const SizedBox(width: 10),
                _SortMenu(
                  sort: _sort,
                  onChanged: (sort) => setState(() => _sort = sort),
                ),
              ],
            ),
          ),
        ),
        Expanded(
          child: catalog.when(
            data: (cached) {
              final page = cached.value;
              final groups = serviceGroups(page.items);
              final counts = serviceGroupCounts(page.items);
              final filtered = sortServices(
                filterServices(page.items, query: _query, group: _group),
                _sort,
              );
              return RefreshIndicator(
                onRefresh: () async => ref.invalidate(catalogProvider),
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
                  children: [
                    PageBody(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (cached.isStale) ...[
                            StaleDataBanner(
                              fetchedAt: cached.fetchedAt,
                              onRetry: () => ref.invalidate(catalogProvider),
                            ),
                            const SizedBox(height: 14),
                          ],
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: [
                                ChoiceChip(
                                  label: Text('All (${page.total})'),
                                  selected: _group == null,
                                  onSelected: (_) =>
                                      setState(() => _group = null),
                                ),
                                for (final group in groups) ...[
                                  const SizedBox(width: 8),
                                  ChoiceChip(
                                    label: Text(
                                      '${Fmt.humanize(group)} '
                                      '(${counts[group] ?? 0})',
                                    ),
                                    selected: _group == group,
                                    onSelected: (_) =>
                                        setState(() => _group = group),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),
                          Semantics(
                            liveRegion: true,
                            child: Text(
                              filtered.length == page.total
                                  ? '${page.total} services'
                                  : '${filtered.length} of ${page.total} '
                                        'services',
                              style: Theme.of(context).textTheme.bodySmall
                                  ?.copyWith(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurfaceVariant,
                                  ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          if (filtered.isEmpty)
                            EmptyState(
                              icon: Icons.search_off_outlined,
                              title: 'No matching services',
                              message: 'Try a different search or group.',
                              action: OutlinedButton.icon(
                                onPressed: _clearFilters,
                                icon: const Icon(Icons.filter_alt_off_outlined),
                                label: const Text('Clear search & filters'),
                              ),
                            )
                          else
                            LayoutBuilder(
                              builder: (context, constraints) {
                                final columns = constraints.maxWidth >= 1000
                                    ? 3
                                    : constraints.maxWidth >= 640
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
                                        mainAxisExtent: textScaledExtent(
                                          context,
                                          196,
                                        ),
                                      ),
                                  itemCount: filtered.length,
                                  itemBuilder: (context, index) => FadeSlideIn(
                                    index: index,
                                    child: ServiceCard(
                                      service: filtered[index],
                                    ),
                                  ),
                                );
                              },
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
            loading: () => const Padding(
              padding: EdgeInsets.fromLTRB(20, 8, 20, 28),
              child: PageBody(child: SkeletonCardGrid()),
            ),
            error: (error, _) => ErrorState(
              failure: error is Failure
                  ? error
                  : UnknownFailure(error.toString()),
              onRetry: () => ref.invalidate(catalogProvider),
            ),
          ),
        ),
      ],
    );
  }
}

class _SortMenu extends StatelessWidget {
  const _SortMenu({required this.sort, required this.onChanged});
  final ServiceSort sort;
  final ValueChanged<ServiceSort> onChanged;

  static const _labels = {
    ServiceSort.featured: 'Featured',
    ServiceSort.nameAsc: 'Name A–Z',
    ServiceSort.priceAsc: 'Price: low to high',
    ServiceSort.priceDesc: 'Price: high to low',
  };

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<ServiceSort>(
      tooltip: 'Sort services',
      initialValue: sort,
      onSelected: onChanged,
      itemBuilder: (context) => [
        for (final entry in _labels.entries)
          PopupMenuItem(
            value: entry.key,
            child: Row(
              children: [
                Icon(
                  entry.key == sort
                      ? Icons.radio_button_checked
                      : Icons.radio_button_unchecked,
                  size: 19,
                ),
                const SizedBox(width: 10),
                Text(entry.value),
              ],
            ),
          ),
      ],
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: BoxDecoration(
          border: Border.all(
            color: Theme.of(context).colorScheme.outlineVariant,
          ),
          borderRadius: BorderRadius.circular(LtRadius.control),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.sort, size: 20),
            const SizedBox(width: 8),
            Text(_labels[sort]!),
            const Icon(Icons.arrow_drop_down),
          ],
        ),
      ),
    );
  }
}

class ServiceCard extends StatelessWidget {
  const ServiceCard({super.key, required this.service});
  final ServiceOffering service;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final price = service.priceLabel ?? Fmt.moneyUsd(service.effectivePriceUsd);
    return Semantics(
      button: true,
      label: '${service.name}. $price. View plans.',
      child: Card(
        child: InkWell(
          borderRadius: BorderRadius.circular(LtRadius.card),
          hoverColor: theme.colorScheme.primary.withValues(alpha: 0.05),
          onTap: () => context.push('/services/${service.code}'),
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.design_services_outlined,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        Fmt.humanize(service.group),
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if ((service.discountPercent ?? 0) > 0)
                      StatusChip(status: '-${service.discountPercent}%'),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  service.name,
                  style: theme.textTheme.titleMedium,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 6),
                Expanded(
                  child: Text(
                    service.tagline ?? '',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        price,
                        style: theme.textTheme.titleMedium?.copyWith(
                          color: theme.colorScheme.primary,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (service.priceLabel == null)
                      Text(
                        Fmt.humanize(service.billingPeriod),
                        style: theme.textTheme.bodySmall,
                      ),
                    const Icon(Icons.chevron_right),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
