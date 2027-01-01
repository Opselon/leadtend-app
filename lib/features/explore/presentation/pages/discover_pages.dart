import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/core/bookmarks/bookmarks.dart';
import 'package:leadtend_app/core/config/app_config.dart';
import 'package:leadtend_app/core/design_system/design_system.dart';
import 'package:leadtend_app/core/domain/bookmark.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/explore/presentation/controllers/explore_controller.dart';
import 'package:leadtend_app/features/explore/presentation/widgets/explore_widgets.dart';
import 'package:leadtend_app/features/services/services.dart';
import 'package:leadtend_app/features/shared_documents/shared_documents.dart';
import 'package:leadtend_app/features/support/support.dart';
import 'package:material_ui/material_ui.dart' hide Page;

Failure _asFailure(Object error, String fallback) =>
    error is Failure ? error : UnknownFailure(fallback);

/// Global public search over real data: services, articles, FAQ, legal.
/// Loading, error and no-result states are explicit — a query that
/// matches nothing never renders a blank page.
class PublicSearchPage extends ConsumerStatefulWidget {
  const PublicSearchPage({super.key});

  @override
  ConsumerState<PublicSearchPage> createState() => _PublicSearchPageState();
}

class _PublicSearchPageState extends ConsumerState<PublicSearchPage> {
  String _query = '';
  Timer? _debounce;
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  // Debounced like directory/leads search: typing must not rebuild the
  // whole page and re-filter every dataset per keystroke (benchmark:
  // ~4,200 dirty rebuilds for 7 keystrokes before this).
  void _onSearch(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 250), () {
      if (mounted) setState(() => _query = value);
    });
  }

  void _setQueryNow(String value) {
    _debounce?.cancel();
    _searchController.text = value;
    _searchController.selection = TextSelection.collapsed(offset: value.length);
    setState(() => _query = value);
  }

  void _recordAndGo(String route) {
    ref.read(recentSearchesProvider.notifier).record(_query);
    context.push(route);
  }

  @override
  Widget build(BuildContext context) {
    final catalog = ref.watch(catalogProvider);
    final articles = ref.watch(articlesProvider);
    final legal = ref.watch(legalDocumentsProvider);
    final recent = ref.watch(recentSearchesProvider);
    final query = _query.trim().toLowerCase();
    bool matches(String text) => text.toLowerCase().contains(query);

    // Null means "not loaded yet" (loading or error), distinct from a
    // loaded empty result — the empty state only shows once every
    // source has answered.
    final serviceHits = query.isEmpty
        ? null
        : catalog.maybeWhen(
            data: (cached) => cached.value.items
                .where(
                  (s) =>
                      matches(s.name) ||
                      matches(s.tagline ?? '') ||
                      matches(s.group ?? ''),
                )
                .take(8)
                .toList(),
            orElse: () => null,
          );
    final articleHits = query.isEmpty
        ? null
        : articles.maybeWhen(
            data: (items) => items
                .where(
                  (a) =>
                      matches(a.title) ||
                      matches(a.description) ||
                      matches(a.category ?? ''),
                )
                .toList(),
            orElse: () => null,
          );
    final faqHits = query.isEmpty
        ? const <(String, String)>[]
        : faqEntries.where((e) => matches(e.$1) || matches(e.$2)).toList();
    final legalHits = query.isEmpty
        ? null
        : legal.maybeWhen(
            data: (data) => data.documents
                .where((d) => matches(d.title) || matches(d.key))
                .toList(),
            orElse: () => null,
          );
    final allLoaded =
        serviceHits != null && articleHits != null && legalHits != null;
    final totalHits =
        (serviceHits?.length ?? 0) +
        (articleHits?.length ?? 0) +
        faqHits.length +
        (legalHits?.length ?? 0);
    final anyError = catalog.hasError || articles.hasError || legal.hasError;

    return Scaffold(
      appBar: AppBar(title: const Text('Search LeadTend')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
        children: [
          PageBody(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SearchField(
                  hint: 'Services, articles, help, legal…',
                  controller: _searchController,
                  onChanged: _onSearch,
                ),
                if (query.isEmpty) ...[
                  if (recent.isNotEmpty) ...[
                    SectionHeading(
                      horizontalPadding: 0,
                      title: 'Recent searches',
                      actionLabel: 'Clear',
                      onAction: () =>
                          ref.read(recentSearchesProvider.notifier).clear(),
                    ),
                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        for (final item in recent)
                          ActionChip(
                            avatar: const Icon(Icons.history, size: 16),
                            label: Text(item),
                            onPressed: () => _setQueryNow(item),
                          ),
                      ],
                    ),
                  ],
                  const SectionHeading(
                    title: 'Suggested searches',
                    subtitle: 'Starting points from the published catalog',
                    horizontalPadding: 0,
                  ),
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      for (final term in const [
                        'Website',
                        'Local SEO',
                        'Booking',
                        'CRM',
                        'AI automation',
                        'E-commerce',
                      ])
                        ActionChip(
                          label: Text(term),
                          onPressed: () => _setQueryNow(term),
                        ),
                    ],
                  ),
                ] else if (!allLoaded && totalHits == 0) ...[
                  const SizedBox(height: 28),
                  if (anyError)
                    ErrorState(
                      failure: const UnknownFailure(
                        'Some search sources could not be loaded. '
                        'Check your connection and try again.',
                      ),
                      onRetry: () {
                        ref
                          ..invalidate(catalogProvider)
                          ..invalidate(articlesProvider)
                          ..invalidate(legalDocumentsProvider);
                      },
                    )
                  else
                    const LoadingState(label: 'Searching…'),
                ] else if (totalHits == 0) ...[
                  const SizedBox(height: 20),
                  EmptyState(
                    icon: Icons.search_off_outlined,
                    title: 'No results for "${_query.trim()}"',
                    message:
                        'Nothing in services, articles, help or legal '
                        'matches. Try different words, or browse the '
                        'full catalog.',
                    action: Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        FilledButton.icon(
                          onPressed: () => context.go('/services'),
                          icon: const Icon(Icons.storefront_outlined),
                          label: const Text('Browse services'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => _setQueryNow(''),
                          icon: const Icon(Icons.clear_outlined),
                          label: const Text('Clear search'),
                        ),
                      ],
                    ),
                  ),
                ] else ...[
                  const SizedBox(height: 14),
                  Semantics(
                    liveRegion: true,
                    child: Text(
                      totalHits == 1 ? '1 result' : '$totalHits results',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  if (serviceHits != null && serviceHits.isNotEmpty) ...[
                    const SectionHeading(
                      title: 'Services',
                      horizontalPadding: 0,
                    ),
                    for (final service in serviceHits)
                      Card(
                        child: ListTile(
                          leading: const Icon(Icons.storefront_outlined),
                          title: Text(service.name),
                          subtitle: Text(service.priceLabel ?? 'See plans'),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () =>
                              _recordAndGo('/services/${service.code}'),
                        ),
                      ),
                  ],
                  if (articleHits != null && articleHits.isNotEmpty) ...[
                    const SectionHeading(
                      title: 'Articles',
                      horizontalPadding: 0,
                    ),
                    for (final article in articleHits) ...[
                      ArticleCard(article: article, compact: true),
                      const SizedBox(height: 10),
                    ],
                  ],
                  if (faqHits.isNotEmpty) ...[
                    const SectionHeading(
                      title: 'Help & FAQ',
                      horizontalPadding: 0,
                    ),
                    for (final entry in faqHits)
                      Card(
                        child: ListTile(
                          leading: const Icon(Icons.help_outline),
                          title: Text(entry.$1),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => _recordAndGo('/faq'),
                        ),
                      ),
                  ],
                  if (legalHits != null && legalHits.isNotEmpty) ...[
                    const SectionHeading(title: 'Legal', horizontalPadding: 0),
                    for (final doc in legalHits)
                      Card(
                        child: ListTile(
                          leading: const Icon(Icons.gavel_outlined),
                          title: Text(doc.title),
                          subtitle: Text('Version ${doc.version ?? '—'}'),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => _recordAndGo('/legal/${doc.key}'),
                        ),
                      ),
                  ],
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class BookmarksPage extends ConsumerStatefulWidget {
  const BookmarksPage({super.key});

  @override
  ConsumerState<BookmarksPage> createState() => _BookmarksPageState();
}

class _BookmarksPageState extends ConsumerState<BookmarksPage> {
  String _kind = 'all';

  Future<void> _confirmClearAll(int count) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remove all bookmarks?'),
        content: Text(
          'All $count saved items will be removed from this device. '
          'This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Remove all'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      await ref.read(bookmarksProvider.notifier).clear();
      if (mounted) showSnack(context, 'All bookmarks removed');
    }
  }

  @override
  Widget build(BuildContext context) {
    final bookmarks = ref.watch(bookmarksProvider);
    final services = bookmarks.where((b) => b.kind != 'article').length;
    final articles = bookmarks.length - services;
    final visible = _kind == 'all'
        ? bookmarks
        : bookmarks
              .where(
                (b) => _kind == 'article'
                    ? b.kind == 'article'
                    : b.kind != 'article',
              )
              .toList();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Bookmarks'),
        actions: [
          if (bookmarks.isNotEmpty) ...[
            IconButton(
              tooltip: 'Share saved list',
              icon: const Icon(Icons.share_outlined),
              onPressed: () => shareText(
                [
                  'My saved LeadTend items:',
                  for (final b in bookmarks)
                    '• ${b.title}${b.subtitle == null ? '' : ' — ${b.subtitle}'}',
                  AppConfig.websiteUrl,
                ].join('\n'),
                subject: 'Saved LeadTend items',
              ),
            ),
            IconButton(
              tooltip: 'Remove all bookmarks',
              icon: const Icon(Icons.delete_sweep_outlined),
              onPressed: () => _confirmClearAll(bookmarks.length),
            ),
          ],
        ],
      ),
      body: bookmarks.isEmpty
          ? EmptyState(
              icon: Icons.bookmark_border,
              title: 'Nothing saved yet',
              message:
                  'Bookmark services and articles to find them here. '
                  'Bookmarks stay on this device.',
              action: FilledButton(
                onPressed: () => context.go('/explore'),
                child: const Text('Explore LeadTend'),
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
                  child: PageBody(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          ChoiceChip(
                            label: Text('All (${bookmarks.length})'),
                            selected: _kind == 'all',
                            onSelected: (_) => setState(() => _kind = 'all'),
                          ),
                          const SizedBox(width: 10),
                          ChoiceChip(
                            label: Text('Services ($services)'),
                            selected: _kind == 'service',
                            onSelected: (_) =>
                                setState(() => _kind = 'service'),
                          ),
                          const SizedBox(width: 10),
                          ChoiceChip(
                            label: Text('Articles ($articles)'),
                            selected: _kind == 'article',
                            onSelected: (_) =>
                                setState(() => _kind = 'article'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: visible.isEmpty
                      ? EmptyState(
                          icon: Icons.bookmark_border,
                          title: _kind == 'article'
                              ? 'No saved articles'
                              : 'No saved services',
                          message:
                              'Items you bookmark will appear here, '
                              'saved on this device only.',
                          action: OutlinedButton(
                            onPressed: () => setState(() => _kind = 'all'),
                            child: const Text('Show all bookmarks'),
                          ),
                        )
                      // Virtualized: only visible bookmarks build.
                      : ListView.builder(
                          padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
                          itemCount: visible.length,
                          itemBuilder: (context, index) {
                            final bookmark = visible[index];
                            return Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: PageBody(
                                child: Card(
                                  child: ListTile(
                                    leading: Icon(
                                      bookmark.kind == 'article'
                                          ? Icons.article_outlined
                                          : Icons.storefront_outlined,
                                    ),
                                    title: Text(bookmark.title),
                                    subtitle: bookmark.subtitle == null
                                        ? null
                                        : Text(bookmark.subtitle!),
                                    trailing: BookmarkButton(
                                      bookmark: bookmark,
                                    ),
                                    onTap: () => context.push(bookmark.route),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
    );
  }
}

/// Pricing explorer over the real published catalog.
class PricingPage extends ConsumerStatefulWidget {
  const PricingPage({super.key});

  @override
  ConsumerState<PricingPage> createState() => _PricingPageState();
}

class _PricingPageState extends ConsumerState<PricingPage> {
  String _period = 'all';
  String _query = '';
  Timer? _debounce;
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearch(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 250), () {
      if (mounted) setState(() => _query = value);
    });
  }

  // Memoized derivation (see ServicesPage): period extraction +
  // filter/sort of the 79-service catalog must not re-run per rebuild.
  Object? _memoPage;
  String? _memoPeriod;
  String? _memoQuery;
  List<String> _memoPeriods = const [];
  List<ServiceOffering> _memoItems = const [];

  ({List<String> periods, List<ServiceOffering> items}) _derive(
    Page<ServiceOffering> page,
  ) {
    if (!identical(_memoPage, page) ||
        _memoPeriod != _period ||
        _memoQuery != _query) {
      _memoPage = page;
      _memoPeriod = _period;
      _memoQuery = _query;
      final query = _query.trim().toLowerCase();
      _memoPeriods = <String>{
        for (final s in page.items)
          if (s.billingPeriod != null) s.billingPeriod!,
      }.toList()..sort();
      _memoItems =
          page.items
              .where((s) => _period == 'all' || s.billingPeriod == _period)
              .where(
                (s) =>
                    query.isEmpty ||
                    s.name.toLowerCase().contains(query) ||
                    (s.tagline ?? '').toLowerCase().contains(query) ||
                    (s.group ?? '').toLowerCase().contains(query),
              )
              .toList()
            ..sort(
              (a, b) => (a.effectivePriceUsd ?? 1 << 30).compareTo(
                b.effectivePriceUsd ?? 1 << 30,
              ),
            );
    }
    return (periods: _memoPeriods, items: _memoItems);
  }

  @override
  Widget build(BuildContext context) {
    final catalog = ref.watch(catalogProvider);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Pricing')),
      body: catalog.when(
        loading: () => const SkeletonList(),
        error: (error, _) => ErrorState(
          failure: _asFailure(error, 'Could not load pricing.'),
          onRetry: () => ref.invalidate(catalogProvider),
        ),
        data: (cached) {
          final page = cached.value;
          final (:periods, :items) = _derive(page);
          final width = MediaQuery.sizeOf(context).width;
          final inset = width > 1220 ? (width - 1180) / 2 : 20.0;
          // Virtualized slivers: only visible price rows build
          // (benchmark: 79/79 cards + 4,560 elements before this).
          return CustomScrollView(
            slivers: [
              SliverPadding(
                padding: EdgeInsets.fromLTRB(inset, 12, inset, 0),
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
                      Text(
                        'Published starting prices in USD. Final scope and '
                        'price are confirmed in your order and contract — '
                        'nothing is charged from this page.',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 14),
                      SearchField(
                        hint: 'Search pricing…',
                        controller: _searchController,
                        onChanged: _onSearch,
                      ),
                      const SizedBox(height: 14),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            ChoiceChip(
                              label: Text('All (${page.items.length})'),
                              selected: _period == 'all',
                              onSelected: (_) =>
                                  setState(() => _period = 'all'),
                            ),
                            for (final period in periods) ...[
                              const SizedBox(width: 10),
                              ChoiceChip(
                                label: Text(Fmt.humanize(period)),
                                selected: _period == period,
                                onSelected: (_) =>
                                    setState(() => _period = period),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                    ],
                  ),
                ),
              ),
              if (items.isEmpty)
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(inset, 0, inset, 28),
                  sliver: SliverToBoxAdapter(
                    child: EmptyState(
                      icon: Icons.search_off_outlined,
                      title: 'No matching services',
                      message:
                          'No published service matches this search and '
                          'billing period.',
                      action: OutlinedButton.icon(
                        onPressed: () {
                          _debounce?.cancel();
                          _searchController.clear();
                          setState(() {
                            _query = '';
                            _period = 'all';
                          });
                        },
                        icon: const Icon(Icons.filter_alt_off_outlined),
                        label: const Text('Clear search & filters'),
                      ),
                    ),
                  ),
                )
              else
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(inset, 0, inset, 28),
                  sliver: SliverList.builder(
                    itemCount: items.length,
                    itemBuilder: (context, index) {
                      final service = items[index];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: LtListCard(
                          icon: Icons.design_services_outlined,
                          title: service.name,
                          subtitle: [
                            if (service.group != null)
                              Fmt.humanize(service.group),
                            Fmt.humanize(service.billingPeriod),
                          ].join(' · '),
                          showChevron: false,
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              // Flexible: the price ellipsizes before
                              // the bookmark target is squeezed out
                              // on narrow phones.
                              Flexible(
                                child: PriceText(
                                  amount: service.priceLabel ?? 'See plans',
                                ),
                              ),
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
                          onTap: () =>
                              context.push('/services/${service.code}'),
                        ),
                      );
                    },
                  ),
                ),
              // Live payment-provider state below the catalog, so
              // prices stay first and the card never pushes the
              // first service below the fold.
              SliverPadding(
                padding: EdgeInsets.fromLTRB(inset, 0, inset, 28),
                sliver: const SliverToBoxAdapter(
                  child: CheckoutProvidersCard(),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Compare two services' real plans side by side.
class ComparePage extends ConsumerStatefulWidget {
  const ComparePage({super.key});

  @override
  ConsumerState<ComparePage> createState() => _ComparePageState();
}

class _ComparePageState extends ConsumerState<ComparePage> {
  String? _left;
  String? _right;

  // Memoized dropdown items: 79 entries x2 pickers were recreated on
  // every page rebuild.
  List<ServiceOffering>? _memoServices;
  List<DropdownMenuItem<String>> _memoItems = const [];

  List<DropdownMenuItem<String>> _items(List<ServiceOffering> services) {
    if (!identical(_memoServices, services)) {
      _memoServices = services;
      _memoItems = [
        for (final s in services)
          DropdownMenuItem(value: s.code, child: Text(s.name)),
      ];
    }
    return _memoItems;
  }

  @override
  Widget build(BuildContext context) {
    final catalog = ref.watch(catalogProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Compare services')),
      body: catalog.when(
        loading: () => const SkeletonList(),
        error: (error, _) => ErrorState(
          failure: _asFailure(error, 'Could not load services.'),
          onRetry: () => ref.invalidate(catalogProvider),
        ),
        data: (cached) {
          final services = cached.value.items;
          _left ??= services.firstOrNull?.code;
          _right ??= services.length > 1 ? services[1].code : _left;
          Widget picker(String? value, ValueChanged<String?> onChanged) {
            return DropdownButtonFormField<String>(
              initialValue: value,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Service'),
              items: _items(services),
              onChanged: onChanged,
            );
          }

          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
            children: [
              PageBody(
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final wide = constraints.maxWidth >= 760;
                    // Expanded only inside the wide Row: in the narrow
                    // Column (unbounded height in the ListView) flex
                    // children throw a layout assertion — compare was
                    // broken on phones before this fix.
                    Widget flex(Widget child) =>
                        wide ? Expanded(child: child) : child;
                    final pickers = [
                      flex(picker(_left, (v) => setState(() => _left = v))),
                      const SizedBox(width: 12, height: 12),
                      flex(picker(_right, (v) => setState(() => _right = v))),
                    ];
                    final columns = [
                      flex(_CompareColumn(code: _left, services: services)),
                      const SizedBox(width: 12, height: 12),
                      flex(_CompareColumn(code: _right, services: services)),
                    ];
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (cached.isStale) ...[
                          StaleDataBanner(
                            fetchedAt: cached.fetchedAt,
                            onRetry: () => ref.invalidate(catalogProvider),
                          ),
                          const SizedBox(height: 14),
                        ],
                        if (wide)
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: pickers,
                          )
                        else
                          Column(children: pickers),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 12,
                          runSpacing: 12,
                          children: [
                            OutlinedButton.icon(
                              onPressed: () => setState(() {
                                final left = _left;
                                _left = _right;
                                _right = left;
                              }),
                              icon: const Icon(Icons.swap_horiz_outlined),
                              label: const Text('Swap sides'),
                            ),
                            OutlinedButton.icon(
                              onPressed: () {
                                ServiceOffering? find(String? code) => services
                                    .where((s) => s.code == code)
                                    .firstOrNull;
                                final left = find(_left);
                                final right = find(_right);
                                shareText(
                                  'Comparing LeadTend services:\n'
                                  '• ${left?.name ?? _left} — '
                                  '${left?.priceLabel ?? 'see plans'}\n'
                                  '• ${right?.name ?? _right} — '
                                  '${right?.priceLabel ?? 'see plans'}\n'
                                  '${AppConfig.websiteUrl}',
                                  subject: 'LeadTend service comparison',
                                );
                              },
                              icon: const Icon(Icons.share_outlined),
                              label: const Text('Share comparison'),
                            ),
                          ],
                        ),
                        if (_left != null && _left == _right) ...[
                          const SizedBox(height: 12),
                          const Card(
                            child: ListTile(
                              leading: Icon(Icons.info_outline),
                              title: Text('Same service on both sides'),
                              subtitle: Text(
                                'Pick a different service on one side '
                                'to compare plans and prices.',
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(height: 16),
                        if (wide)
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: columns,
                          )
                        else
                          Column(children: columns),
                      ],
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// One compare column. Watches only its own service's plans, so a
/// plans fetch landing rebuilds this column, not the whole page.
class _CompareColumn extends ConsumerWidget {
  const _CompareColumn({required this.code, required this.services});
  final String? code;
  final List<ServiceOffering> services;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final code = this.code;
    if (code == null) return const SizedBox.shrink();
    final service = services.where((s) => s.code == code).firstOrNull;
    final plans = ref.watch(servicePlansProvider(code));
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              service?.name ?? code,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            if (service?.tagline != null) ...[
              const SizedBox(height: 6),
              Text(service!.tagline!),
            ],
            const SizedBox(height: 8),
            Text(
              service?.priceLabel ?? '',
              style: Theme.of(context).textTheme.titleLarge
                  ?.copyWith(color: Theme.of(context).colorScheme.primary),
            ),
            const Divider(height: 28),
            plans.when(
              loading: () => const SkeletonList(rows: 2, shrinkWrap: true),
              error: (error, _) =>
                  Text(_asFailure(error, 'Plans unavailable.').message),
              data: (cachedPlans) => cachedPlans.value.tiers.isEmpty
                  ? const Text('No published tiers — scoped in your order.')
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final tier in cachedPlans.value.tiers) ...[
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  tier.name,
                                  style: Theme.of(context).textTheme.titleSmall,
                                ),
                              ),
                              if (tier.recommended)
                                const StatusChip(status: 'recommended'),
                            ],
                          ),
                          Text(
                            '${Fmt.moneyUsd(tier.priceUsd)}'
                            '${tier.billingPeriod == null ? '' : ' / ${Fmt.humanize(tier.billingPeriod)}'}',
                          ),
                          for (final feature in tier.features)
                            Padding(
                              padding: const EdgeInsets.only(left: 4, top: 3),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Icon(Icons.check, size: 16),
                                  const SizedBox(width: 6),
                                  Expanded(child: Text(feature)),
                                ],
                              ),
                            ),
                          const SizedBox(height: 14),
                        ],
                      ],
                    ),
            ),
            FilledButton.tonal(
              onPressed: () => context.push('/services/$code'),
              child: const Text('View service'),
            ),
          ],
        ),
      ),
    );
  }
}

/// FAQ content authored from published LeadTend facts (site, legal,
/// pricing). No invented numbers, guarantees or response times.
const faqEntries = <(String, String)>[
  (
    'Do I need an account to browse services and prices?',
    'No. The full published catalog, starting prices, blog, updates and '
        'legal documents are available without an account. An account is '
        'only needed to place an order and follow your work.',
  ),
  (
    'How does ordering work?',
    'Choose a service and plan, describe your requirements, review and '
        'accept the contract shown in the app, then complete checkout when '
        'a payment provider is available. Your order, contract, invoices '
        'and progress stay visible in your account.',
  ),
  (
    'Are the prices final?',
    'Catalog prices are published starting prices in USD. The final scope '
        'and price for your business are confirmed in your order and '
        'contract before any payment.',
  ),
  (
    'How do I follow the work done for me?',
    'After sign-in, your home shows your services, purchases, invoices, '
        'bookings and a timeline of plan and work milestones taken from '
        'your real records.',
  ),
  (
    'Can I book a call?',
    'Yes — use Book in the app. If online booking slots are not '
        'configured yet, the app says so honestly and routes you to '
        'support channels instead of showing invented times.',
  ),
  (
    'Is my business data private?',
    'Customers only ever see their own data. Access is enforced by the '
        'server with role-based permissions, and the public app contains '
        'no secrets. See the legal center for the published documents.',
  ),
  (
    'Is the app open source?',
    'Yes. This app is open source under Apache-2.0. The LeadTend core '
        'platform (lead discovery, analysis and pricing logic) runs '
        'privately on the server; the app is a thin client.',
  ),
  (
    'How do I get support?',
    'Open Support in the app for the official published channels. '
        'Channels that are not configured are shown as unavailable rather '
        'than guessed.',
  ),
];

class FaqPage extends StatefulWidget {
  const FaqPage({super.key});

  @override
  State<FaqPage> createState() => _FaqPageState();
}

class _FaqPageState extends State<FaqPage> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final query = _query.trim().toLowerCase();
    final entries = faqEntries
        .where(
          (e) =>
              query.isEmpty ||
              e.$1.toLowerCase().contains(query) ||
              e.$2.toLowerCase().contains(query),
        )
        .toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Help & FAQ')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
        children: [
          PageBody(
            maxWidth: 820,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SearchField(
                  hint: 'Search help…',
                  onChanged: (value) => setState(() => _query = value),
                ),
                const SizedBox(height: 14),
                if (entries.isEmpty)
                  const EmptyState(
                    icon: Icons.help_outline,
                    title: 'No matching answers',
                    message: 'Try different words, or contact support.',
                  )
                else
                  for (final entry in entries)
                    Card(
                      child: ExpansionTile(
                        title: Text(entry.$1),
                        childrenPadding: const EdgeInsets.fromLTRB(
                          16,
                          0,
                          16,
                          16,
                        ),
                        expandedCrossAxisAlignment: CrossAxisAlignment.start,
                        children: [Text(entry.$2)],
                      ),
                    ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    FilledButton.icon(
                      onPressed: () => context.go('/support'),
                      icon: const Icon(Icons.support_agent_outlined),
                      label: const Text('Contact support'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => context.go('/book'),
                      icon: const Icon(Icons.event_outlined),
                      label: const Text('Book a call'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => context.push('/how-it-works'),
                      icon: const Icon(Icons.route_outlined),
                      label: const Text('How it works'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class HowItWorksPage extends StatelessWidget {
  const HowItWorksPage({super.key});

  static const _steps = <(IconData, String, String)>[
    (
      Icons.search_outlined,
      'Discover',
      'Browse the published catalog and prices, read the guides, and '
          'compare plans — no account needed.',
    ),
    (
      Icons.analytics_outlined,
      'Analyze',
      'Tell us about your business. We look at your current presence, '
          'leads and follow-up before proposing anything.',
    ),
    (
      Icons.route_outlined,
      'Plan',
      'You get a scoped plan with a contract you can read and accept in '
          'the app. Prices are confirmed before payment.',
    ),
    (
      Icons.build_outlined,
      'Execute',
      'Websites, booking, CRM, automation and campaigns are built and '
          'connected to your real systems.',
    ),
    (
      Icons.insights_outlined,
      'Report',
      'Your account shows services, purchases, invoices, bookings and '
          'the work timeline — from your real records.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('How LeadTend works')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
        children: [
          PageBody(
            maxWidth: 820,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < _steps.length; i++)
                  FadeSlideIn(
                    index: i,
                    child: Card(
                      child: ListTile(
                        leading: CircleAvatar(
                          child: Icon(_steps[i].$1, size: 20),
                        ),
                        title: Text('${i + 1}. ${_steps[i].$2}'),
                        subtitle: Text(_steps[i].$3),
                      ),
                    ),
                  ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    FilledButton.icon(
                      onPressed: () => context.go('/services'),
                      icon: const Icon(Icons.storefront_outlined),
                      label: const Text('Explore services'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => context.go('/book'),
                      icon: const Icon(Icons.event_outlined),
                      label: const Text('Book a call'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Industries / use cases derived from the real catalog groups.
class IndustriesPage extends ConsumerWidget {
  const IndustriesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final catalog = ref.watch(catalogProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Industries & use cases')),
      body: catalog.when(
        loading: () => const SkeletonList(),
        error: (error, _) => ErrorState(
          failure: _asFailure(error, 'Could not load services.'),
          onRetry: () => ref.invalidate(catalogProvider),
        ),
        data: (cached) {
          final page = cached.value;
          final groups = serviceGroups(page.items);
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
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
                    Text(
                      cached.isStale
                          ? 'Built from the last-known catalog — every group '
                                'below is a real set of published services, '
                                'not a logo wall.'
                          : 'Built from the live catalog — every group below '
                                'is a real set of published services, not a '
                                'logo wall.',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 14),
                    for (final group in groups)
                      Builder(
                        builder: (context) {
                          final items = page.items
                              .where((s) => s.group == group)
                              .toList();
                          return Card(
                            child: ExpansionTile(
                              leading: const Icon(Icons.business_outlined),
                              title: Text(Fmt.humanize(group)),
                              subtitle: Text(
                                '${items.length} published services',
                              ),
                              children: [
                                for (final service in items.take(8))
                                  ListTile(
                                    title: Text(service.name),
                                    subtitle: Text(
                                      service.priceLabel ?? 'See plans',
                                    ),
                                    trailing: const Icon(Icons.chevron_right),
                                    onTap: () => context.push(
                                      '/services/${service.code}',
                                    ),
                                  ),
                                if (items.length > 8)
                                  ListTile(
                                    leading: const Icon(
                                      Icons.more_horiz_outlined,
                                    ),
                                    title: Text(
                                      '+${items.length - 8} more in this '
                                      'group',
                                    ),
                                    subtitle: const Text(
                                      'See the full published catalog',
                                    ),
                                    trailing: const Icon(Icons.chevron_right),
                                    onTap: () => context.go('/services'),
                                  ),
                              ],
                            ),
                          );
                        },
                      ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class AboutPage extends StatelessWidget {
  const AboutPage({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('About LeadTend')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
        children: [
          PageBody(
            maxWidth: 820,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Align(
                  alignment: Alignment.centerLeft,
                  child: LtLogo(height: 44),
                ),
                const SizedBox(height: 16),
                Text(
                  'Digital services & lead management for '
                  'international SMBs',
                  style: theme.textTheme.headlineSmall,
                ),
                const SizedBox(height: 10),
                Text(
                  'LeadTend helps small and medium businesses turn local '
                  'demand into a managed pipeline: websites, local SEO, '
                  'online booking, CRM and lead management, AI automation '
                  'with human review, e-commerce and custom systems.',
                  style: theme.textTheme.bodyLarge?.copyWith(height: 1.5),
                ),
                const SizedBox(height: 18),
                SectionCard(
                  title: 'This app',
                  subtitle: 'Version ${AppConfig.appVersion} · open source',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'A thin, role-based client for customers and the '
                        'LeadTend team. The core platform stays private on '
                        'the server; this app contains no secrets and no '
                        'invented data.',
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        children: [
                          OutlinedButton.icon(
                            onPressed: () => openExternal(AppConfig.websiteUrl),
                            icon: const Icon(Icons.language_outlined),
                            label: const Text('leadtend.tech'),
                          ),
                          OutlinedButton.icon(
                            onPressed: () =>
                                openExternal(AppConfig.repositoryUrl),
                            icon: const Icon(Icons.code_outlined),
                            label: const Text('Source on GitHub'),
                          ),
                          OutlinedButton.icon(
                            onPressed: () => shareText(
                              'LeadTend — digital services & lead '
                              'management\n${AppConfig.websiteUrl}',
                              subject: 'LeadTend',
                            ),
                            icon: const Icon(Icons.share_outlined),
                            label: const Text('Share LeadTend'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                const LeadTendSocialsCard(),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    FilledButton.icon(
                      onPressed: () => context.go('/services'),
                      icon: const Icon(Icons.storefront_outlined),
                      label: const Text('Explore services'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => context.push('/how-it-works'),
                      icon: const Icon(Icons.route_outlined),
                      label: const Text('How it works'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => context.push('/faq'),
                      icon: const Icon(Icons.help_outline),
                      label: const Text('Help & FAQ'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () => context.go('/support'),
                      icon: const Icon(Icons.support_agent_outlined),
                      label: const Text('Support'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Live service-health check against real public endpoints.
class StatusPage extends ConsumerWidget {
  const StatusPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final health = ref.watch(healthProvider);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Service status'),
        actions: [
          IconButton(
            tooltip: 'Check again',
            icon: const Icon(Icons.refresh),
            onPressed: () => ref.invalidate(healthProvider),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async => ref.invalidate(healthProvider),
        child: health.when(
          loading: () => const LoadingState(label: 'Checking services…'),
          error: (error, _) => ErrorState(
            failure: _asFailure(error, 'Health check failed.'),
            onRetry: () => ref.invalidate(healthProvider),
          ),
          data: (probes) {
            final allOk = probes.every((p) => p.ok);
            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
              children: [
                PageBody(
                  maxWidth: 820,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Card(
                        child: ListTile(
                          leading: Icon(
                            allOk
                                ? Icons.check_circle_outline
                                : Icons.warning_amber_outlined,
                            color: allOk
                                ? theme.colorScheme.primary
                                : theme.colorScheme.error,
                          ),
                          title: Text(
                            allOk
                                ? 'All checked services are responding'
                                : 'Some services are not responding',
                          ),
                          subtitle: Text(
                            'Checked just now · '
                            '${Fmt.dateTime(probes.firstOrNull?.checkedAt)}',
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      for (final probe in probes)
                        Card(
                          child: ListTile(
                            leading: Icon(
                              probe.ok
                                  ? Icons.check_circle_outline
                                  : Icons.error_outline,
                              color: probe.ok
                                  ? theme.colorScheme.primary
                                  : theme.colorScheme.error,
                            ),
                            title: Text(probe.name),
                            subtitle: Text(probe.detail ?? ''),
                            trailing: Text('${probe.latencyMs} ms'),
                          ),
                        ),
                      const SizedBox(height: 12),
                      Text(
                        'Live checks from this device against public '
                        'LeadTend endpoints. No uptime history is claimed.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

/// More hub: every public section in one place.
class MorePage extends StatelessWidget {
  const MorePage({super.key});

  @override
  Widget build(BuildContext context) {
    final entries = <(IconData, String, String, String)>[
      (Icons.explore_outlined, 'Explore', 'Public home', '/explore'),
      (Icons.article_outlined, 'Blog', 'Guides & insights', '/blog'),
      (
        Icons.campaign_outlined,
        'News & updates',
        'Releases & roadmap',
        '/updates',
      ),
      (Icons.storefront_outlined, 'Services', 'Published catalog', '/services'),
      (Icons.price_change_outlined, 'Pricing', 'Starting prices', '/pricing'),
      (
        Icons.compare_arrows_outlined,
        'Compare',
        'Plans side by side',
        '/compare',
      ),
      (
        Icons.route_outlined,
        'How it works',
        'Discover to report',
        '/how-it-works',
      ),
      (
        Icons.business_outlined,
        'Industries',
        'Use cases by group',
        '/industries',
      ),
      (Icons.event_outlined, 'Book a call', 'Booking & availability', '/book'),
      (
        Icons.link_outlined,
        'Shared link',
        'Invoice or analysis',
        '/shared-link',
      ),
      (Icons.help_outline, 'Help & FAQ', 'Answers & guidance', '/faq'),
      (
        Icons.support_agent_outlined,
        'Support',
        'Official channels',
        '/support',
      ),
      (
        Icons.bookmark_border,
        'Bookmarks',
        'Saved on this device',
        '/bookmarks',
      ),
      (Icons.search, 'Search', 'Everything public', '/search'),
      (Icons.monitor_heart_outlined, 'Service status', 'Live check', '/status'),
      (Icons.info_outline, 'About LeadTend', 'Who we are', '/about'),
      (
        Icons.settings_outlined,
        'Settings',
        'Theme & accessibility',
        '/settings',
      ),
    ];
    return ListView(
      children: [
        const PageHeader(
          title: 'More',
          subtitle: 'Everything public — no account needed',
        ),
        PageBody(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                LayoutBuilder(
                  builder: (context, constraints) {
                    final columns = constraints.maxWidth >= 900
                        ? 4
                        : constraints.maxWidth >= 600
                        ? 3
                        : 2;
                    return GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: columns,
                        mainAxisSpacing: 12,
                        crossAxisSpacing: 12,
                        // Content-height tiles (icon + label + hint), not
                        // near-square cards with a large empty bottom.
                        mainAxisExtent: textScaledExtent(context, 142),
                      ),
                      itemCount: entries.length,
                      itemBuilder: (context, i) => QuickTile(
                        icon: entries[i].$1,
                        label: entries[i].$2,
                        hint: entries[i].$3,
                        onTap: () => context.push(entries[i].$4),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 16),
                const LeadTendSocialsCard(),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
