import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/core/config/app_config.dart';
import 'package:leadtend_app/core/design_system/design_system.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/explore/presentation/controllers/explore_controller.dart';
import 'package:leadtend_app/features/explore/presentation/widgets/explore_widgets.dart';
import 'package:leadtend_app/features/services/services.dart';
import 'package:material_ui/material_ui.dart';

/// Public home / explore hub — no account needed. Hero, quick actions,
/// featured real services, latest real blog articles and the updates
/// strip. Every number and card comes from the live public API / RSS.
class ExploreHomePage extends ConsumerWidget {
  const ExploreHomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    final catalog = ref.watch(catalogProvider);
    final articles = ref.watch(articlesProvider);
    final releases = ref.watch(releasesProvider);
    final theme = Theme.of(context);

    return RefreshIndicator(
      onRefresh: () async {
        ref
          ..invalidate(catalogProvider)
          ..invalidate(articlesProvider)
          ..invalidate(releasesProvider);
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          PageBody(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
                  child: Row(
                    children: [
                      const LtLogo(height: 34),
                      const Spacer(),
                      IconButton(
                        tooltip: 'Search',
                        icon: const Icon(Icons.search),
                        onPressed: () => context.push('/search'),
                      ),
                      const SizedBox(width: 4),
                      IconButton(
                        tooltip: 'Bookmarks',
                        icon: const Icon(Icons.bookmark_border),
                        onPressed: () => context.push('/bookmarks'),
                      ),
                      if (session == null) ...[
                        const SizedBox(width: 8),
                        FilledButton(
                          onPressed: () => context.go('/login'),
                          child: const Text('Sign in'),
                        ),
                      ],
                    ],
                  ),
                ),
                FadeSlideIn(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
                    child: Card(
                      clipBehavior: Clip.antiAlias,
                      child: Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              theme.colorScheme.primary.withValues(alpha: 0.22),
                              theme.colorScheme.surface,
                            ],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                        ),
                        padding: const EdgeInsets.all(22),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Digital services & lead management '
                              'for international SMBs',
                              style: theme.textTheme.headlineSmall,
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Websites, local SEO, booking, CRM and '
                              'automation that turn local demand into a '
                              'managed pipeline. Browse everything below '
                              'without an account.',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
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
                                OutlinedButton.icon(
                                  onPressed: () =>
                                      context.push('/how-it-works'),
                                  icon: const Icon(Icons.route_outlined),
                                  label: const Text('How it works'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                const SectionHeading(title: 'Quick actions'),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final columns = constraints.maxWidth >= 900
                          ? 6
                          : constraints.maxWidth >= 600
                          ? 4
                          : 3;
                      final tiles = <QuickTile>[
                        QuickTile(
                          icon: Icons.article_outlined,
                          label: 'Blog',
                          hint: 'Guides & insights',
                          onTap: () => context.go('/blog'),
                        ),
                        QuickTile(
                          icon: Icons.campaign_outlined,
                          label: 'Updates',
                          hint: 'News & releases',
                          onTap: () => context.go('/updates'),
                        ),
                        QuickTile(
                          icon: Icons.price_change_outlined,
                          label: 'Pricing',
                          hint: 'Real published prices',
                          onTap: () => context.push('/pricing'),
                        ),
                        QuickTile(
                          icon: Icons.compare_arrows_outlined,
                          label: 'Compare',
                          hint: 'Plans side by side',
                          onTap: () => context.push('/compare'),
                        ),
                        QuickTile(
                          icon: Icons.help_outline,
                          label: 'FAQ',
                          hint: 'Help center',
                          onTap: () => context.push('/faq'),
                        ),
                        QuickTile(
                          icon: Icons.monitor_heart_outlined,
                          label: 'Status',
                          hint: 'Live service check',
                          onTap: () => context.push('/status'),
                        ),
                      ];
                      return GridView.count(
                        crossAxisCount: columns,
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        mainAxisSpacing: 12,
                        crossAxisSpacing: 12,
                        childAspectRatio: 0.82,
                        children: tiles,
                      );
                    },
                  ),
                ),
                SectionHeading(
                  title: 'Featured services',
                  subtitle: 'From the live published catalog',
                  actionLabel: 'All services',
                  onAction: () => context.go('/services'),
                ),
                catalog.when(
                  loading: () => const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 20),
                    child: SkeletonCardGrid(cards: 4),
                  ),
                  error: (error, _) => Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: ErrorState(
                      failure: error is Failure
                          ? error
                          : const UnknownFailure('Could not load services.'),
                      onRetry: () => ref.invalidate(catalogProvider),
                    ),
                  ),
                  data: (cached) => Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (cached.isStale)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                          child: StaleDataBanner(
                            fetchedAt: cached.fetchedAt,
                            onRetry: () => ref.invalidate(catalogProvider),
                          ),
                        ),
                      SizedBox(
                        height: 168,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          itemCount: cached.value.items.take(10).length,
                          separatorBuilder: (_, _) => const SizedBox(width: 12),
                          itemBuilder: (context, index) {
                            final service = cached.value.items[index];
                            return SizedBox(
                              width: 260,
                              child: Card(
                                clipBehavior: Clip.antiAlias,
                                child: InkWell(
                                  onTap: () =>
                                      context.push('/services/${service.code}'),
                                  child: Padding(
                                    padding: const EdgeInsets.all(16),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        if (service.group != null)
                                          StatusChip(status: service.group),
                                        const SizedBox(height: 8),
                                        Text(
                                          service.name,
                                          style: theme.textTheme.titleSmall,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        const Spacer(),
                                        Text(
                                          service.priceLabel ?? '',
                                          style: theme.textTheme.titleMedium
                                              ?.copyWith(
                                                color:
                                                    theme.colorScheme.primary,
                                              ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ],
                  ),
                ),
                SectionHeading(
                  title: 'Latest from the blog',
                  subtitle: 'Practical guides from the LeadTend team',
                  actionLabel: 'All articles',
                  onAction: () => context.go('/blog'),
                ),
                articles.when(
                  loading: () => const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 20),
                    child: SkeletonList(rows: 2, shrinkWrap: true),
                  ),
                  error: (error, _) => Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: ErrorState(
                      failure: error is Failure
                          ? error
                          : const UnknownFailure('Could not load articles.'),
                      onRetry: () => ref.invalidate(articlesProvider),
                    ),
                  ),
                  data: (items) => items.isEmpty
                      ? const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 20),
                          child: EmptyState(
                            icon: Icons.article_outlined,
                            title: 'No articles yet',
                            message: 'Published articles will appear here.',
                          ),
                        )
                      : Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          child: Column(
                            children: [
                              for (final article in items.take(3)) ...[
                                ArticleCard(article: article, compact: true),
                                const SizedBox(height: 12),
                              ],
                            ],
                          ),
                        ),
                ),
                SectionHeading(
                  title: 'News & updates',
                  actionLabel: 'See updates',
                  onAction: () => context.go('/updates'),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
                  child: Card(
                    child: ListTile(
                      leading: const Icon(Icons.new_releases_outlined),
                      title: releases.when(
                        loading: () => const Text('Checking for updates…'),
                        error: (_, _) => const Text(
                          'LeadTend ${AppConfig.appVersion} — '
                          "what's new",
                        ),
                        data: (items) => Text(
                          items.isEmpty
                              ? 'LeadTend ${AppConfig.appVersion} — '
                                    "what's new"
                              : 'Latest release ${items.first.tag}',
                        ),
                      ),
                      subtitle: const Text(
                        'App releases, product news and the public roadmap',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => context.go('/updates'),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
