import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/crm_prospecting/domain/entities/prospecting.dart';
import 'package:leadtend_app/features/crm_prospecting/domain/usecases/prospecting_usecases.dart';
import 'package:leadtend_app/features/crm_prospecting/presentation/controllers/prospecting_controller.dart';
import 'package:leadtend_app/features/crm_prospecting/presentation/widgets/prospecting_dialogs.dart';
import 'package:material_ui/material_ui.dart';

/// Staff prospecting (wave 28): places search, place details,
/// save-as-lead, provider status and search history — all 5
/// backend prospecting operations. Exact rbac_guard keys:
/// `prospecting.search` (search + details), `prospecting.save`,
/// `prospecting.history.view`; provider status has no rbac_guard
/// entry and is only fetched inside this gated page. Results are
/// transient provider data — never cached, persisted only when a
/// prospect is explicitly saved as a lead.
class ProspectingPage extends ConsumerStatefulWidget {
  const ProspectingPage({super.key});

  @override
  ConsumerState<ProspectingPage> createState() => _ProspectingPageState();
}

class _ProspectingPageState extends ConsumerState<ProspectingPage> {
  int _tab = 0;
  final _query = TextEditingController();
  final _country = TextEditingController();
  final _city = TextEditingController();
  final _category = TextEditingController();

  @override
  void dispose() {
    _query.dispose();
    _country.dispose();
    _city.dispose();
    _category.dispose();
    super.dispose();
  }

  void _prefill(SearchHistoryEntry entry) {
    _query.text = entry.queryText;
    _country.text = entry.country ?? '';
    _city.text = entry.city ?? '';
    _category.text = entry.category ?? '';
    setState(() => _tab = 0);
  }

  @override
  Widget build(BuildContext context) {
    final caps = ref.watch(capabilitiesProvider);
    if (!caps.hasProspectingAccess) {
      return const EmptyState(
        icon: Icons.lock_outline,
        title: 'No access',
        message:
            'Your role does not include prospecting. Ask a workspace '
            'admin if you need access.',
      );
    }
    final canSearch = caps.has(Perm.prospectingSearch);
    final canHistory = caps.has(Perm.prospectingHistoryView);
    final tabs = <(String, IconData)>[
      if (canSearch) ('Search', Icons.travel_explore_outlined),
      if (canHistory) ('History', Icons.history_outlined),
    ];
    final tab = _tab.clamp(0, tabs.isEmpty ? 0 : tabs.length - 1);
    final width = MediaQuery.sizeOf(context).width;
    final inset = width > 1220 ? (width - 1180) / 2 : 0.0;
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: EdgeInsets.symmetric(horizontal: inset),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const PageHeader(
                  title: 'Prospecting',
                  subtitle:
                      'Find local businesses through the places '
                      'provider and save prospects as leads. Results '
                      'are transient until you save them.',
                ),
                const Padding(
                  padding: EdgeInsets.fromLTRB(20, 8, 20, 4),
                  child: _ProviderCard(),
                ),
                if (tabs.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
                    // Segmented labels wrap mid-word on phones
                    // (wave-25 golden defect hunt); narrow widths
                    // get single-line choice chips instead.
                    child: width < 640
                        ? Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (var i = 0; i < tabs.length; i++)
                                ChoiceChip(
                                  avatar: Icon(tabs[i].$2, size: 18),
                                  label: Text(tabs[i].$1),
                                  selected: tab == i,
                                  onSelected: (_) => setState(() => _tab = i),
                                ),
                            ],
                          )
                        : SegmentedButton<int>(
                            showSelectedIcon: false,
                            segments: [
                              for (var i = 0; i < tabs.length; i++)
                                ButtonSegment(
                                  value: i,
                                  icon: Icon(tabs[i].$2),
                                  label: Text(tabs[i].$1),
                                ),
                            ],
                            selected: {tab},
                            onSelectionChanged: (s) =>
                                setState(() => _tab = s.first),
                          ),
                  ),
              ],
            ),
          ),
        ),
        SliverPadding(
          padding: EdgeInsets.fromLTRB(inset, 0, inset, 32),
          sliver: tabs.isEmpty
              ? const SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(20, 12, 20, 0),
                    child: NoticeBanner(
                      message:
                          'Your role can save prospects as leads but '
                          'cannot search or view search history, so '
                          'there is nothing to browse here. Ask a '
                          'workspace admin for prospecting.search.',
                    ),
                  ),
                )
              : (canSearch && tab == 0)
              ? _SearchTab(
                  query: _query,
                  country: _country,
                  city: _city,
                  category: _category,
                )
              : _HistoryTab(onReuse: canSearch ? _prefill : null),
        ),
      ],
    );
  }
}

class _ProviderCard extends ConsumerWidget {
  const _ProviderCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(providerStatusProvider);
    return status.when(
      loading: () => const SectionCard(
        title: 'Places provider',
        child: LoadingState(label: 'Checking provider…'),
      ),
      error: (error, _) => SectionCard(
        title: 'Places provider',
        child: NoticeBanner(
          message: prospectingFailure(error).message,
          isError: true,
        ),
      ),
      data: (data) => SectionCard(
        title: 'Places provider',
        subtitle: data.attribution,
        trailing: StatusChip(
          status: data.isAvailable ? data.provider : 'unavailable',
        ),
        child: Text(
          data.isAvailable
              ? 'Searches run against ${Fmt.humanize(data.provider)} '
                    'and are recorded in this workspace\u2019s history. '
                    'Only prospects you save become leads.'
              : 'No places provider is configured on the server, so '
                    'search is unavailable. There is no fallback data '
                    '— an admin must configure a provider API key.',
        ),
      ),
    );
  }
}

class _SearchTab extends ConsumerStatefulWidget {
  const _SearchTab({
    required this.query,
    required this.country,
    required this.city,
    required this.category,
  });
  final TextEditingController query;
  final TextEditingController country;
  final TextEditingController city;
  final TextEditingController category;

  @override
  ConsumerState<_SearchTab> createState() => _SearchTabState();
}

class _SearchTabState extends ConsumerState<_SearchTab> {
  String? _validationError;

  void _runSearch() {
    final input = ProspectingSearchInput(
      query: widget.query.text,
      country: widget.country.text,
      city: widget.city.text,
      category: widget.category.text,
    );
    final error = validateProspectingSearch(input);
    setState(() => _validationError = error);
    if (error != null) return;
    ref.read(prospectingSearchProvider.notifier).search(input);
  }

  @override
  Widget build(BuildContext context) {
    final caps = ref.watch(capabilitiesProvider);
    final canSave = caps.has(Perm.prospectingSave);
    final provider = ref.watch(providerStatusProvider).value;
    final search = ref.watch(prospectingSearchProvider);
    final saved = ref.watch(savedPlacesProvider);
    final providerUnavailable = provider != null && !provider.isAvailable;
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
      sliver: SliverToBoxAdapter(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SectionCard(
              title: 'Search businesses',
              subtitle:
                  'Keyword, or category + city. Country is a '
                  '2-letter code.',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: widget.query,
                    textInputAction: TextInputAction.search,
                    onSubmitted: (_) => _runSearch(),
                    decoration: const InputDecoration(
                      labelText: 'Keyword',
                      hintText: 'e.g. dentist',
                      prefixIcon: Icon(Icons.search_outlined),
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      SizedBox(
                        width: 220,
                        child: TextField(
                          controller: widget.category,
                          decoration: const InputDecoration(
                            labelText: 'Category',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      SizedBox(
                        width: 220,
                        child: TextField(
                          controller: widget.city,
                          decoration: const InputDecoration(
                            labelText: 'City',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      SizedBox(
                        width: 140,
                        child: TextField(
                          controller: widget.country,
                          maxLength: 2,
                          textCapitalization: TextCapitalization.characters,
                          decoration: const InputDecoration(
                            labelText: 'Country',
                            hintText: 'DE',
                            counterText: '',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (_validationError != null) ...[
                    const SizedBox(height: 12),
                    NoticeBanner(message: _validationError!, isError: true),
                  ],
                  const SizedBox(height: 16),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: FilledButton.icon(
                      onPressed: search.loading || providerUnavailable
                          ? null
                          : _runSearch,
                      icon: const Icon(Icons.travel_explore_outlined),
                      label: Text(search.loading ? 'Searching…' : 'Search'),
                    ),
                  ),
                  if (providerUnavailable) ...[
                    const SizedBox(height: 12),
                    const NoticeBanner(
                      message:
                          'Search is disabled while no places '
                          'provider is configured.',
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),
            if (search.failure != null) ...[
              NoticeBanner(message: search.failure!.message, isError: true),
              const SizedBox(height: 16),
            ],
            if (!search.searched && !search.loading)
              const SectionCard(
                title: 'Results',
                child: Text(
                  'No search yet. Provider results appear here and '
                  'are not stored unless you save a prospect as a '
                  'lead.',
                ),
              )
            else if (search.results.isEmpty && !search.loading)
              const SectionCard(
                title: 'Results',
                child: Text(
                  'The provider returned no businesses for this '
                  'search. Try a broader keyword or another city.',
                ),
              )
            else
              SectionCard(
                title: 'Results (${search.results.length})',
                subtitle: search.attribution,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final place in search.results)
                      _PlaceTile(
                        place: place,
                        provider: search.provider,
                        canSave: canSave,
                        saved: saved.contains(place.placeId),
                      ),
                    if (search.nextPageToken != null) ...[
                      const SizedBox(height: 12),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: OutlinedButton.icon(
                          onPressed: search.loading
                              ? null
                              : () => ref
                                    .read(prospectingSearchProvider.notifier)
                                    .loadNextPage(),
                          icon: const Icon(Icons.expand_more_outlined),
                          label: Text(
                            search.loading ? 'Loading…' : 'Load more',
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _PlaceTile extends ConsumerWidget {
  const _PlaceTile({
    required this.place,
    required this.provider,
    required this.canSave,
    required this.saved,
  });
  final PlaceSummary place;
  final String provider;
  final bool canSave;
  final bool saved;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(place.name, style: theme.textTheme.titleMedium),
                      if (placeSubtitle(place).isNotEmpty)
                        Text(
                          placeSubtitle(place),
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
                StatusChip(status: place.derivedSegment),
              ],
            ),
            const SizedBox(height: 8),
            DetailRows(rows: placeRows(place)),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: () => showPlaceDetails(
                    context,
                    ref,
                    place,
                    provider: provider,
                    canSave: canSave && !saved,
                  ),
                  icon: const Icon(Icons.info_outline),
                  label: const Text('Details'),
                ),
                if (saved)
                  const Chip(
                    avatar: Icon(Icons.check_circle_outline, size: 18),
                    label: Text('Saved as lead'),
                  )
                else if (canSave)
                  FilledButton.icon(
                    onPressed: () => showSaveProspect(
                      context,
                      ref,
                      place,
                      provider: provider,
                    ),
                    icon: const Icon(Icons.person_add_outlined),
                    label: const Text('Save as lead'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _HistoryTab extends ConsumerWidget {
  const _HistoryTab({this.onReuse});
  final void Function(SearchHistoryEntry entry)? onReuse;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(searchHistoryProvider);
    final limit = ref.watch(historyLimitProvider);
    return history.when(
      loading: () => const SliverToBoxAdapter(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: LoadingState(label: 'Loading search history…'),
        ),
      ),
      error: (error, _) => SliverToBoxAdapter(
        child: ErrorState(
          failure: prospectingFailure(error),
          onRetry: () => ref.invalidate(searchHistoryProvider),
        ),
      ),
      data: (entries) => SliverPadding(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
        sliver: SliverToBoxAdapter(
          child: SectionCard(
            title: 'Search history (${entries.length})',
            subtitle:
                'Searches recorded in this workspace. Only the '
                'search parameters, provider and result count are '
                'stored — never the raw results.',
            trailing: IconButton(
              tooltip: 'Refresh',
              onPressed: () => ref.invalidate(searchHistoryProvider),
              icon: const Icon(Icons.refresh_outlined),
            ),
            child: entries.isEmpty
                ? const Text('No searches recorded yet in this workspace.')
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final entry in entries)
                        Card(
                          margin: const EdgeInsets.only(bottom: 12),
                          child: ListTile(
                            leading: const Icon(Icons.history_outlined),
                            title: Text(
                              entry.queryText.isEmpty
                                  ? '(category / city search)'
                                  : entry.queryText,
                            ),
                            subtitle: Text(
                              [
                                if (entry.category != null) entry.category!,
                                if (entry.city != null) entry.city!,
                                if (entry.country != null) entry.country!,
                                Fmt.humanize(entry.provider),
                                '${entry.resultCount} results',
                                if (entry.createdAt != null)
                                  Fmt.dateTime(entry.createdAt),
                              ].join(' · '),
                            ),
                            trailing: onReuse == null
                                ? null
                                : TextButton.icon(
                                    onPressed: () => onReuse!(entry),
                                    icon: const Icon(Icons.replay_outlined),
                                    label: const Text('Reuse'),
                                  ),
                          ),
                        ),
                      if (entries.length >= limit && limit < 200)
                        Align(
                          alignment: Alignment.centerLeft,
                          child: OutlinedButton.icon(
                            onPressed: () => ref
                                .read(historyLimitProvider.notifier)
                                .loadMore(),
                            icon: const Icon(Icons.expand_more_outlined),
                            label: const Text('Load more'),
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
