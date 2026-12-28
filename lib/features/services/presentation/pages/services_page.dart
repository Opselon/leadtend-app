import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/core/design_system/design_system.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/core/domain/bookmark.dart';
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
  Timer? _debounce;

  // Debounced like directory/leads search: typing must not rebuild the
  // page and re-filter the catalog per keystroke (benchmark: ~5,400
  // dirty rebuilds for 14 keystrokes before this).
  void _onSearch(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 250), () {
      if (mounted) setState(() => _query = value);
    });
  }

  // Memoized derivation: filtering/sorting/grouping 79 services must
  // not re-run on every rebuild (e.g. each search keystroke rebuild
  // that changes nothing, theme or resize rebuilds).
  List<ServiceOffering>? _memoItems;
  String? _memoKey;
  List<String> _memoGroups = const [];
  Map<String, int> _memoCounts = const {};
  List<ServiceOffering> _memoFiltered = const [];

  ({
    List<String> groups,
    Map<String, int> counts,
    List<ServiceOffering> filtered,
  })
  _derive(List<ServiceOffering> items) {
    final key = '$_query|$_group|$_sort';
    if (!identical(_memoItems, items) || _memoKey != key) {
      _memoItems = items;
      _memoKey = key;
      _memoGroups = serviceGroups(items);
      _memoCounts = serviceGroupCounts(items);
      _memoFiltered = sortServices(
        filterServices(items, query: _query, group: _group),
        _sort,
      );
    }
    return (groups: _memoGroups, counts: _memoCounts, filtered: _memoFiltered);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _clearFilters() {
    _debounce?.cancel();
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
                    onChanged: _onSearch,
                  ),
                ),
                const SizedBox(width: 12),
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
              final (:groups, :counts, :filtered) = _derive(page.items);
              final width = MediaQuery.sizeOf(context).width;
              // PageBody equivalent for slivers: content column is at
              // most 1180 wide, centered, with 20dp page padding.
              final inset = width > 1220 ? (width - 1180) / 2 : 20.0;
              final contentWidth = (width - inset * 2).clamp(0, 1180);
              final columns = contentWidth >= 1000
                  ? 3
                  : contentWidth >= 640
                  ? 2
                  : 1;
              return RefreshIndicator(
                onRefresh: () async => ref.invalidate(catalogProvider),
                // Virtualized: only visible service cards are built.
                // (Previously a shrinkWrap grid inside a ListView built
                // all 79 cards + 79 entrance animations up front.)
                child: CustomScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  slivers: [
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(inset, 0, inset, 0),
                      sliver: SliverToBoxAdapter(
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
                                    const SizedBox(width: 10),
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
                            const SizedBox(height: 16),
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
                          ],
                        ),
                      ),
                    ),
                    if (filtered.isEmpty)
                      SliverPadding(
                        padding: EdgeInsets.fromLTRB(inset, 0, inset, 28),
                        sliver: SliverToBoxAdapter(
                          child: EmptyState(
                            icon: Icons.search_off_outlined,
                            title: 'No matching services',
                            message: 'Try a different search or group.',
                            action: OutlinedButton.icon(
                              onPressed: _clearFilters,
                              icon: const Icon(Icons.filter_alt_off_outlined),
                              label: const Text('Clear search & filters'),
                            ),
                          ),
                        ),
                      )
                    else
                      SliverPadding(
                        padding: EdgeInsets.fromLTRB(inset, 0, inset, 28),
                        sliver: SliverGrid.builder(
                          gridDelegate:
                              SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: columns,
                                mainAxisSpacing: 14,
                                crossAxisSpacing: 14,
                                mainAxisExtent: textScaledExtent(context, 214),
                              ),
                          itemCount: filtered.length,
                          itemBuilder: (context, index) {
                            final card = ServiceCard(service: filtered[index]);
                            // Entrance animation only for the first
                            // screenful; cards scrolled into view later
                            // appear instantly (no per-card controllers
                            // for the whole catalog).
                            return index < 6
                                ? FadeSlideIn(index: index, child: card)
                                : card;
                          },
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
                    BookmarkButton(
                      bookmark: Bookmark(
                        kind: 'service',
                        id: service.code,
                        title: service.name,
                        route: '/services/${service.code}',
                        subtitle: service.priceLabel,
                      ),
                    ),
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
