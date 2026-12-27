import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/config/app_config.dart';
import 'package:leadtend_app/core/design_system/design_system.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/explore/domain/entities/explore.dart';
import 'package:leadtend_app/features/explore/presentation/controllers/explore_controller.dart';
import 'package:leadtend_app/features/explore/presentation/widgets/explore_widgets.dart';
import 'package:material_ui/material_ui.dart';

Failure _asFailure(Object error, String fallback) =>
    error is Failure ? error : UnknownFailure(fallback);

/// Blog list from the server articles API (RSS feed only as a
/// fallback when the API call fails). No account needed.
class BlogPage extends ConsumerStatefulWidget {
  const BlogPage({super.key});

  @override
  ConsumerState<BlogPage> createState() => _BlogPageState();
}

class _BlogPageState extends ConsumerState<BlogPage> {
  String _query = '';
  String? _category;

  // Memoized derivation (see ServicesPage): category extraction and
  // filtering re-run only when the data or the filter actually changes.
  List<Article>? _memoItems;
  String? _memoKey;
  List<String> _memoCategories = const [];
  List<Article> _memoFiltered = const [];

  ({List<String> categories, List<Article> filtered}) _derive(
    List<Article> items,
  ) {
    final key = '$_query|$_category';
    if (!identical(_memoItems, items) || _memoKey != key) {
      _memoItems = items;
      _memoKey = key;
      _memoCategories = <String>{
        for (final a in items)
          if (a.category != null) a.category!,
      }.toList()..sort();
      final query = _query.trim().toLowerCase();
      _memoFiltered = items.where((a) {
        if (_category != null && a.category != _category) return false;
        if (query.isEmpty) return true;
        return a.title.toLowerCase().contains(query) ||
            a.description.toLowerCase().contains(query) ||
            (a.category ?? '').toLowerCase().contains(query);
      }).toList();
    }
    return (categories: _memoCategories, filtered: _memoFiltered);
  }

  @override
  Widget build(BuildContext context) {
    final articles = ref.watch(articlesProvider);
    return Column(
      children: [
        const PageHeader(
          title: 'Blog',
          subtitle:
              'Practical guides on websites, local SEO, booking, '
              'CRM and responsible AI automation',
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
          child: PageBody(
            child: SearchField(
              hint: 'Search articles…',
              onChanged: (value) => setState(() => _query = value),
            ),
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: () async => ref.invalidate(articlesProvider),
            child: articles.when(
              loading: () => const SkeletonList(),
              error: (error, _) => ErrorState(
                failure: _asFailure(error, 'Could not load articles.'),
                onRetry: () => ref.invalidate(articlesProvider),
              ),
              data: (items) {
                final (:categories, :filtered) = _derive(items);
                final width = MediaQuery.sizeOf(context).width;
                final inset = width > 1220 ? (width - 1180) / 2 : 20.0;
                final contentWidth = (width - inset * 2).clamp(0, 1180);
                final columns = contentWidth >= 900 ? 2 : 1;
                // Virtualized slivers: only visible article cards build
                // (previously every card + entrance animation was built
                // up front inside a plain ListView).
                return CustomScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  slivers: [
                    SliverPadding(
                      padding: EdgeInsets.fromLTRB(inset, 0, inset, 0),
                      sliver: SliverToBoxAdapter(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (categories.isNotEmpty)
                              SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: Row(
                                  children: [
                                    ChoiceChip(
                                      label: Text('All (${items.length})'),
                                      selected: _category == null,
                                      onSelected: (_) =>
                                          setState(() => _category = null),
                                    ),
                                    for (final category in categories) ...[
                                      const SizedBox(width: 10),
                                      ChoiceChip(
                                        label: Text(category),
                                        selected: _category == category,
                                        onSelected: (_) => setState(
                                          () => _category = category,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            const SizedBox(height: 16),
                          ],
                        ),
                      ),
                    ),
                    if (filtered.isEmpty)
                      SliverPadding(
                        padding: EdgeInsets.fromLTRB(inset, 0, inset, 28),
                        sliver: SliverToBoxAdapter(
                          child: EmptyState(
                            icon: Icons.article_outlined,
                            title: items.isEmpty
                                ? 'No articles yet'
                                : 'No matching articles',
                            message: items.isEmpty
                                ? 'Published articles will appear here.'
                                : 'Try a different search or category.',
                          ),
                        ),
                      )
                    else if (columns == 1)
                      SliverPadding(
                        padding: EdgeInsets.fromLTRB(inset, 0, inset, 28),
                        sliver: SliverList.separated(
                          itemCount: filtered.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 12),
                          itemBuilder: (context, i) {
                            final card = ArticleCard(article: filtered[i]);
                            return i < 6
                                ? FadeSlideIn(index: i, child: card)
                                : card;
                          },
                        ),
                      )
                    else
                      SliverPadding(
                        padding: EdgeInsets.fromLTRB(inset, 0, inset, 28),
                        sliver: SliverGrid.builder(
                          gridDelegate:
                              SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 2,
                                mainAxisSpacing: 12,
                                crossAxisSpacing: 12,
                                mainAxisExtent: textScaledExtent(context, 218),
                              ),
                          itemCount: filtered.length,
                          itemBuilder: (context, i) =>
                              ArticleCard(article: filtered[i]),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

/// Article reader. Full text comes from the articles API
/// (sections, key takeaways, FAQ, related services, sources). When
/// the detail endpoint is unavailable (not deployed yet / RSS
/// fallback row), the reader shows the real summary plus the web
/// link — it never invents body text.
class ArticlePage extends ConsumerStatefulWidget {
  const ArticlePage({super.key, required this.slug});
  final String slug;

  @override
  ConsumerState<ArticlePage> createState() => _ArticlePageState();
}

class _ArticlePageState extends ConsumerState<ArticlePage> {
  final _scroll = ScrollController();

  /// Reading progress in a notifier so scrolling rebuilds only the
  /// 3dp progress bar, not the whole article page on every pixel.
  final _progress = ValueNotifier<double>(0);

  @override
  void initState() {
    super.initState();
    _scroll.addListener(() {
      if (!_scroll.hasClients || _scroll.position.maxScrollExtent == 0) {
        return;
      }
      _progress.value = (_scroll.offset / _scroll.position.maxScrollExtent)
          .clamp(0, 1);
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    _progress.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final articles = ref.watch(articlesProvider);
    final detail = ref.watch(articleDetailProvider(widget.slug));
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Article'),
        actions: [
          articles.maybeWhen(
            data: (items) {
              final article = items
                  .where((a) => a.slug == widget.slug)
                  .firstOrNull;
              if (article == null) return const SizedBox.shrink();
              return Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  BookmarkButton(
                    bookmark: Bookmark(
                      kind: 'article',
                      id: article.slug,
                      title: article.title,
                      route: '/blog/${article.slug}',
                      subtitle: article.category,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Share article',
                    icon: const Icon(Icons.share_outlined),
                    onPressed: () => shareText(
                      '${article.title}\n${article.url}',
                      subject: article.title,
                    ),
                  ),
                ],
              );
            },
            orElse: () => const SizedBox.shrink(),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(3),
          child: ValueListenableBuilder<double>(
            valueListenable: _progress,
            builder: (context, value, _) =>
                LinearProgressIndicator(value: value, minHeight: 3),
          ),
        ),
      ),
      body: articles.when(
        loading: () => const LoadingState(label: 'Loading article…'),
        error: (error, _) => ErrorState(
          failure: _asFailure(error, 'Could not load the article.'),
          onRetry: () => ref.invalidate(articlesProvider),
        ),
        data: (items) {
          final article = items.where((a) => a.slug == widget.slug).firstOrNull;
          if (article == null) {
            return EmptyState(
              icon: Icons.article_outlined,
              title: 'Article not found',
              message:
                  'It may have been moved. Browse the latest '
                  'articles instead.',
              action: FilledButton(
                onPressed: () => context.go('/blog'),
                child: const Text('All articles'),
              ),
            );
          }
          final related = items
              .where(
                (a) =>
                    a.slug != article.slug && (a.category == article.category),
              )
              .toList();
          final moreRelated = related.isEmpty
              ? items.where((a) => a.slug != article.slug).take(2).toList()
              : related.take(2).toList();
          return ListView(
            controller: _scroll,
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
            children: [
              PageBody(
                maxWidth: 760,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (article.category != null)
                          StatusChip(status: article.category),
                        Text(
                          '${Fmt.date(article.publishedAt)} · '
                          '${article.author ?? 'LeadTend Team'} · '
                          '${article.readingMinutes} min read',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Text(article.title, style: theme.textTheme.headlineMedium),
                    const SizedBox(height: 16),
                    Text(
                      article.description,
                      style: theme.textTheme.titleMedium?.copyWith(
                        height: 1.55,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 22),
                    detail.when(
                      loading: () => const Padding(
                        padding: EdgeInsets.only(bottom: 22),
                        child: SkeletonList(rows: 3, shrinkWrap: true),
                      ),
                      // Detail unavailable (endpoint not deployed yet
                      // or RSS row): summary + web link below stay
                      // the honest reader; no invented body text.
                      error: (_, _) => const SizedBox.shrink(),
                      data: (full) => _ArticleBody(detail: full),
                    ),
                    SectionCard(
                      title: 'Read on leadtend.tech',
                      subtitle:
                          'The complete guide is published on '
                          'leadtend.tech',
                      child: Wrap(
                        spacing: 12,
                        runSpacing: 12,
                        children: [
                          FilledButton.icon(
                            onPressed: () => openExternal(article.url),
                            icon: const Icon(Icons.open_in_new),
                            label: const Text('Open full article'),
                          ),
                          OutlinedButton.icon(
                            onPressed: () => shareText(
                              '${article.title}\n${article.url}',
                              subject: article.title,
                            ),
                            icon: const Icon(Icons.share_outlined),
                            label: const Text('Share'),
                          ),
                        ],
                      ),
                    ),
                    if (moreRelated.isNotEmpty) ...[
                      const SectionHeading(title: 'Related articles'),
                      for (final item in moreRelated) ...[
                        ArticleCard(article: item, compact: true),
                        const SizedBox(height: 12),
                      ],
                    ],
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

/// Full in-app article body from the API: sections, key takeaways,
/// FAQ, related services and sources. Empty parts render nothing.
class _ArticleBody extends StatelessWidget {
  const _ArticleBody({required this.detail});
  final ArticleDetail detail;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (!detail.hasBody && detail.keyTakeaways.isEmpty && detail.faqs.isEmpty) {
      return const SizedBox.shrink();
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (detail.article.tags.isNotEmpty) ...[
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              for (final tag in detail.article.tags) Chip(label: Text(tag)),
            ],
          ),
          const SizedBox(height: 18),
        ],
        for (final section in detail.sections) ...[
          if (section.heading != null) ...[
            Text(section.heading!, style: theme.textTheme.titleLarge),
            const SizedBox(height: 10),
          ],
          for (final paragraph in section.paragraphs) ...[
            SelectableText(
              paragraph,
              style: theme.textTheme.bodyLarge?.copyWith(height: 1.65),
            ),
            const SizedBox(height: 14),
          ],
          for (final bullet in section.bullets)
            Padding(
              padding: const EdgeInsets.only(left: 8, bottom: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('•  '),
                  Expanded(
                    child: SelectableText(
                      bullet,
                      style: theme.textTheme.bodyLarge?.copyWith(height: 1.55),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 10),
        ],
        if (detail.keyTakeaways.isNotEmpty) ...[
          SectionCard(
            title: 'Key takeaways',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final takeaway in detail.keyTakeaways)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.check_circle_outline,
                          size: 20,
                          color: theme.colorScheme.primary,
                        ),
                        const SizedBox(width: 10),
                        Expanded(child: SelectableText(takeaway)),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 22),
        ],
        if (detail.faqs.isNotEmpty) ...[
          Text('Frequently asked questions', style: theme.textTheme.titleLarge),
          const SizedBox(height: 10),
          for (final faq in detail.faqs)
            Card(
              child: ExpansionTile(
                title: Text(faq.question),
                childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                expandedCrossAxisAlignment: CrossAxisAlignment.start,
                children: [SelectableText(faq.answer)],
              ),
            ),
          const SizedBox(height: 22),
        ],
        if (detail.relatedServices.isNotEmpty) ...[
          Text('Related services', style: theme.textTheme.titleLarge),
          const SizedBox(height: 10),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              for (final service in detail.relatedServices)
                ActionChip(
                  avatar: const Icon(Icons.storefront_outlined, size: 18),
                  label: Text(service.label),
                  onPressed: () => context.push('/services/${service.slug}'),
                ),
            ],
          ),
          const SizedBox(height: 22),
        ],
        if (detail.sources.isNotEmpty) ...[
          Text('Sources', style: theme.textTheme.titleLarge),
          const SizedBox(height: 10),
          for (final source in detail.sources)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.link_outlined),
              title: Text(source.label),
              subtitle: Text(
                source.url,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              trailing: const Icon(Icons.open_in_new, size: 18),
              onTap: () => openExternal(source.url),
            ),
          const SizedBox(height: 22),
        ],
      ],
    );
  }
}

/// News & updates: latest blog articles (product news), app releases
/// from GitHub, What's New for this version, and the public roadmap.
class UpdatesPage extends ConsumerWidget {
  const UpdatesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Each section below watches only its own provider, so one feed
    // landing does not rebuild the whole page.
    final theme = Theme.of(context);
    return RefreshIndicator(
      onRefresh: () async {
        ref
          ..invalidate(articlesProvider)
          ..invalidate(releasesProvider)
          ..invalidate(roadmapProvider);
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          const PageHeader(
            title: 'News & updates',
            subtitle:
                'Product news, app releases and what we are '
                'building next',
          ),
          PageBody(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SectionCard(
                    title: "What's new in LeadTend ${AppConfig.appVersion}",
                    subtitle: 'This version of the app',
                    trailing: const StatusChip(status: 'installed'),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final line in _whatsNewLines)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 3),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  Icons.check_circle_outline,
                                  size: 18,
                                  color: theme.colorScheme.primary,
                                ),
                                const SizedBox(width: 8),
                                Expanded(child: Text(line)),
                              ],
                            ),
                          ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 12,
                          runSpacing: 12,
                          children: [
                            OutlinedButton.icon(
                              onPressed: () async {
                                await ref
                                    .read(exploreRepositoryProvider)
                                    .markWhatsNewSeen(AppConfig.appVersion);
                                if (context.mounted) {
                                  showSnack(context, 'Marked as seen');
                                }
                              },
                              icon: const Icon(Icons.done_all_outlined),
                              label: const Text('Mark as seen'),
                            ),
                            OutlinedButton.icon(
                              onPressed: () =>
                                  openExternal(AppConfig.repositoryUrl),
                              icon: const Icon(Icons.code_outlined),
                              label: const Text('Open source on GitHub'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SectionHeading(
                    title: 'Latest news',
                    subtitle: 'From the LeadTend blog',
                  ),
                  const _NewsSection(),
                  const SectionHeading(
                    title: 'App releases',
                    subtitle: 'Published on GitHub for this open-source app',
                  ),
                  const _ReleasesSection(),
                  const SectionHeading(
                    title: 'Roadmap',
                    subtitle: 'Open public issues — no invented dates',
                  ),
                  const _RoadmapSection(),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NewsSection extends ConsumerWidget {
  const _NewsSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final articles = ref.watch(articlesProvider);
    return articles.when(
      loading: () => const SkeletonList(rows: 2, shrinkWrap: true),
      error: (error, _) => ErrorState(
        failure: _asFailure(error, 'Could not load news.'),
        onRetry: () => ref.invalidate(articlesProvider),
      ),
      data: (items) => items.isEmpty
          ? const EmptyState(
              icon: Icons.campaign_outlined,
              title: 'No news yet',
              message: 'Published updates will appear here.',
            )
          : Column(
              children: [
                for (final article in items.take(3)) ...[
                  ArticleCard(article: article, compact: true),
                  const SizedBox(height: 12),
                ],
              ],
            ),
    );
  }
}

class _ReleasesSection extends ConsumerWidget {
  const _ReleasesSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final releases = ref.watch(releasesProvider);
    return releases.when(
      loading: () => const SkeletonList(rows: 2, shrinkWrap: true),
      error: (error, _) => ErrorState(
        failure: _asFailure(error, 'Could not load releases.'),
        onRetry: () => ref.invalidate(releasesProvider),
      ),
      data: (items) => items.isEmpty
          ? const EmptyState(
              icon: Icons.new_releases_outlined,
              title: 'No published releases yet',
              message:
                  'Release notes will appear here when '
                  'a version is published on GitHub. You are '
                  'running ${AppConfig.appVersion}.',
            )
          : Column(
              children: [
                for (final release in items.take(5)) ...[
                  Card(
                    child: ListTile(
                      leading: const Icon(Icons.new_releases_outlined),
                      title: Text('${release.tag} — ${release.name}'),
                      subtitle: Text(
                        [
                          Fmt.date(release.publishedAt),
                          if (release.prerelease) 'pre-release',
                        ].join(' · '),
                      ),
                      trailing: const Icon(Icons.open_in_new),
                      onTap: () => openExternal(release.url),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
              ],
            ),
    );
  }
}

class _RoadmapSection extends ConsumerWidget {
  const _RoadmapSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final roadmap = ref.watch(roadmapProvider);
    return roadmap.when(
      loading: () => const SkeletonList(rows: 3, shrinkWrap: true),
      error: (error, _) => ErrorState(
        failure: _asFailure(error, 'Could not load the roadmap.'),
        onRetry: () => ref.invalidate(roadmapProvider),
      ),
      data: (items) => items.isEmpty
          ? const EmptyState(
              icon: Icons.route_outlined,
              title: 'Roadmap is clear',
              message: 'No open public issues right now.',
            )
          : Column(
              children: [
                for (final item in items.take(12)) ...[
                  Card(
                    child: ListTile(
                      leading: CircleAvatar(child: Text('${item.number}')),
                      title: Text(item.title),
                      subtitle: item.labels.isEmpty
                          ? null
                          : Text(item.labels.join(' · ')),
                      trailing: const Icon(Icons.open_in_new),
                      onTap: () => openExternal(item.url),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
              ],
            ),
    );
  }
}

const _whatsNewLines = <String>[
  'Faster everywhere: long lists now build only what is on screen',
  'Roomier buttons and cards — bigger tap targets, real spacing',
  'Modernized design: softer corners, clearer chips and inputs',
  'Smoother scrolling and article reading progress',
  'Directory search no longer fires a request per keystroke',
];
