import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/core/config/app_config.dart';
import 'package:leadtend_app/core/design_system/design_system.dart';
import 'package:leadtend_app/core/domain/bookmark.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/explore/presentation/controllers/explore_controller.dart';
import 'package:leadtend_app/features/explore/presentation/widgets/explore_widgets.dart';
import 'package:leadtend_app/features/services/services.dart';
import 'package:material_ui/material_ui.dart';

/// Public home / explore hub — no account needed. Hero, quick actions,
/// featured real services, latest real blog articles and the updates
/// strip. Every number and card comes from the live public API / RSS.
///
/// Each section watches only its own provider and the page is a
/// virtualized CustomScrollView, so one feed landing rebuilds one
/// section and below-fold sections build when scrolled to (benchmark:
/// whole page watched 4 providers and built 13 cards + 1,692 elements
/// up front before).
class ExploreHomePage extends ConsumerWidget {
  const ExploreHomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final width = MediaQuery.sizeOf(context).width;
    final inset = width > 1220 ? (width - 1180) / 2 : 0.0;
    SliverPadding section(Widget child) => SliverPadding(
      padding: EdgeInsets.symmetric(horizontal: inset),
      sliver: SliverToBoxAdapter(child: child),
    );
    return RefreshIndicator(
      onRefresh: () async {
        ref
          ..invalidate(catalogProvider)
          ..invalidate(articlesProvider)
          ..invalidate(releasesProvider);
      },
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          section(const _ExploreHeader()),
          section(const _ExploreHero()),
          section(const SectionHeading(title: 'Quick actions')),
          section(const _QuickActions()),
          section(
            SectionHeading(
              title: 'Featured services',
              subtitle: 'From the live published catalog',
              actionLabel: 'All services',
              onAction: () => context.go('/services'),
            ),
          ),
          section(const _FeaturedServices()),
          section(
            SectionHeading(
              title: 'Latest from the blog',
              subtitle: 'Practical guides from the LeadTend team',
              actionLabel: 'All articles',
              onAction: () => context.go('/blog'),
            ),
          ),
          section(const _LatestArticles()),
          section(
            SectionHeading(
              title: 'News & updates',
              actionLabel: 'See updates',
              onAction: () => context.go('/updates'),
            ),
          ),
          section(const _UpdatesStrip()),
          section(
            SectionHeading(
              title: 'How LeadTend works',
              subtitle: 'Discover, plan, execute, report',
              actionLabel: 'Full guide',
              onAction: () => context.push('/how-it-works'),
            ),
          ),
          section(const _HowItWorksStrip()),
          section(const _ExploreFooter()),
        ],
      ),
    );
  }
}

class _ExploreHeader extends ConsumerWidget {
  const _ExploreHeader();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    // Top inset is reserved centrally by LtAppFrame (status bar /
    // notch); this padding is purely visual breathing room.
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
      child: Row(
        children: [
          // Narrow phone or large accessibility text: mark only, so
          // the header row never overflows into the actions.
          LtLogo(
            height: 34,
            showWordmark:
                MediaQuery.sizeOf(context).width >= 380 &&
                MediaQuery.textScalerOf(context).scale(1) <= 1.15,
          ),
          const Spacer(),
          IconButton.filledTonal(
            tooltip: 'Search',
            style: IconButton.styleFrom(
              backgroundColor: Theme.of(context)
                  .colorScheme
                  .surfaceContainerHighest,
              foregroundColor: Theme.of(context).colorScheme.onSurface,
            ),
            icon: const Icon(Icons.search),
            onPressed: () => context.push('/search'),
          ),
          const SizedBox(width: 10),
          IconButton.filledTonal(
            tooltip: 'Bookmarks',
            style: IconButton.styleFrom(
              backgroundColor: Theme.of(context)
                  .colorScheme
                  .surfaceContainerHighest,
              foregroundColor: Theme.of(context).colorScheme.onSurface,
            ),
            icon: const Icon(Icons.bookmark_border),
            onPressed: () => context.push('/bookmarks'),
          ),
          if (session == null) ...[
            const SizedBox(width: 10),
            FilledButton(
              onPressed: () => context.go('/login'),
              child: const Text('Sign in'),
            ),
          ],
        ],
      ),
    );
  }
}

class _ExploreHero extends StatelessWidget {
  const _ExploreHero();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return FadeSlideIn(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 0),
        child: PremiumCard(
          hero: true,
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(LtRadius.pill),
                  border: Border.all(
                    color: theme.colorScheme.primary.withValues(alpha: 0.4),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.explore_outlined,
                      size: 14,
                      // Text/icon on the emerald tint need the
                      // high-contrast emerald shade, not primary
                      // (3.07:1 dark / 3.45:1 light on this chip).
                      color: theme.brightness == Brightness.dark
                          ? LtColors.emeraldBright
                          : LtColors.emeraldDeep,
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        'No account needed to explore',
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: theme.brightness == Brightness.dark
                              ? LtColors.emeraldBright
                              : LtColors.emeraldDeep,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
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
                    onPressed: () => context.push('/how-it-works'),
                    icon: const Icon(Icons.route_outlined),
                    label: const Text('How it works'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickActions extends StatelessWidget {
  const _QuickActions();

  @override
  Widget build(BuildContext context) {
    return Padding(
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
            // 0.82 overflowed the tile column by 1.5px at phone width
            // with real Roboto (benchmark layout exception).
            childAspectRatio: 0.78,
            children: tiles,
          );
        },
      ),
    );
  }
}

class _FeaturedServices extends ConsumerWidget {
  const _FeaturedServices();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final catalog = ref.watch(catalogProvider);
    final theme = Theme.of(context);
    return catalog.when(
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
            height: 196,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              itemCount: cached.value.items.take(10).length,
              separatorBuilder: (_, _) => const SizedBox(width: 12),
              itemBuilder: (context, index) {
                final service = cached.value.items[index];
                return SizedBox(
                  width: 260,
                  child: PremiumCard(
                    onTap: () => context.push('/services/${service.code}'),
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            if (service.group != null)
                              StatusChip(status: service.group),
                            const Spacer(),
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
                        Text(
                          service.name,
                          style: theme.textTheme.titleSmall,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (service.tagline != null) ...[
                          const SizedBox(height: 4),
                          Text(
                            service.tagline!,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                        const Spacer(),
                        Text(
                          service.priceLabel ?? 'See plans',
                          style: theme.textTheme.titleMedium?.copyWith(
                            color: theme.colorScheme.primary,
                          ),
                        ),
                      ],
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

class _LatestArticles extends ConsumerWidget {
  const _LatestArticles();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final articles = ref.watch(articlesProvider);
    return articles.when(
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
    );
  }
}

class _UpdatesStrip extends ConsumerWidget {
  const _UpdatesStrip();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final releases = ref.watch(releasesProvider);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
      child: Card(
        child: ListTile(
          leading: const Icon(Icons.new_releases_outlined),
          title: releases.when(
            loading: () => const Text('Checking for updates…'),
            error: (_, _) =>
                const Text('LeadTend ${AppConfig.appVersion} — what\'s new'),
            data: (items) => Text(
              items.isEmpty
                  ? 'LeadTend ${AppConfig.appVersion} — what\'s new'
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
    );
  }
}

/// Three-step summary of the published process; the full five-step
/// guide lives on /how-it-works. No outcome claims.
class _HowItWorksStrip extends StatelessWidget {
  const _HowItWorksStrip();

  static const _steps = <(IconData, String, String)>[
    (
      Icons.search_outlined,
      '1. Discover',
      'Browse real services and starting prices — no account needed.',
    ),
    (
      Icons.route_outlined,
      '2. Plan & order',
      'Pick a plan, read the agreement, and confirm scope before payment.',
    ),
    (
      Icons.insights_outlined,
      '3. Follow the work',
      'Services, invoices, bookings and milestones stay in your account.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final cards = [
            for (final (icon, title, body) in _steps)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(icon, color: Theme.of(context).colorScheme.primary),
                      const SizedBox(height: 10),
                      Text(
                        title,
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        body,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ];
          if (constraints.maxWidth < 700) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < cards.length; i++) ...[
                  if (i > 0) const SizedBox(height: 12),
                  cards[i],
                ],
              ],
            );
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < cards.length; i++) ...[
                if (i > 0) const SizedBox(width: 12),
                Expanded(child: cards[i]),
              ],
            ],
          );
        },
      ),
    );
  }
}

/// Conversion + social footer: official @leadtendtech profiles and the
/// two honest next steps (book a call, contact support).
class _ExploreFooter extends StatelessWidget {
  const _ExploreFooter();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const LeadTendSocialsCard(),
          const SizedBox(height: 14),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              FilledButton.icon(
                onPressed: () => context.go('/book'),
                icon: const Icon(Icons.event_outlined),
                label: const Text('Book a call'),
              ),
              OutlinedButton.icon(
                onPressed: () => context.go('/support'),
                icon: const Icon(Icons.support_agent_outlined),
                label: const Text('Contact support'),
              ),
              OutlinedButton.icon(
                onPressed: () => context.push('/industries'),
                icon: const Icon(Icons.business_outlined),
                label: const Text('Industries'),
              ),
              OutlinedButton.icon(
                onPressed: () => context.push('/about'),
                icon: const Icon(Icons.info_outline),
                label: const Text('About LeadTend'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
