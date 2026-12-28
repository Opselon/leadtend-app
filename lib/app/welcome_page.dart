import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/core/design_system/design_system.dart';
import 'package:leadtend_app/features/settings/settings.dart';
import 'package:material_ui/material_ui.dart';

/// First-run brand moment (public, pre-login). Real value proposition only:
/// no invented stats, testimonials or logos. Shown once; returning users
/// skip it via the persisted `onboardingSeen` preference, and it stays
/// reachable from sign-in and settings at any time.
class WelcomePage extends ConsumerWidget {
  const WelcomePage({super.key});

  static const _values = <(IconData, String, String)>[
    (
      Icons.storefront_outlined,
      'Real services, published prices',
      'Browse the full LeadTend catalog with plan pricing before you '
          'create an account.',
    ),
    (
      Icons.dashboard_outlined,
      'Your plan and work in one place',
      'Purchases, agreements, bookings and billing for your business, '
          'tracked as the work happens.',
    ),
    (
      Icons.support_agent_outlined,
      'Talk to a person',
      'Official support channels and legal documents, published in the '
          'open — unavailable channels say so.',
    ),
  ];

  void _leave(BuildContext context, WidgetRef ref, String path) {
    unawaited(
      ref.read(settingsControllerProvider.notifier).markOnboardingSeen(),
    );
    context.go(path);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final wide = constraints.maxWidth >= 900;
            final brand = _BrandPanel(values: _values, wide: wide);
            final actions = _Actions(
              onCreate: () => _leave(context, ref, '/register'),
              onSignIn: () => _leave(context, ref, '/login'),
              onExplore: () => _leave(context, ref, '/services'),
              onBook: () => _leave(context, ref, '/book'),
              onSupport: () => _leave(context, ref, '/support'),
            );
            if (wide) {
              return Row(
                children: [
                  Expanded(flex: 6, child: brand),
                  Expanded(
                    flex: 5,
                    child: Center(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.all(40),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 420),
                          child: actions,
                        ),
                      ),
                    ),
                  ),
                ],
              );
            }
            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 28, 24, 32),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      brand,
                      const SizedBox(height: 28),
                      actions,
                      const SizedBox(height: 12),
                      Text(
                        'No account needed to browse services, pricing, '
                        'support and legal documents.',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _BrandPanel extends StatelessWidget {
  const _BrandPanel({required this.values, required this.wide});
  final List<(IconData, String, String)> values;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        FadeSlideIn(child: LtLogo(height: wide ? 54 : 48)),
        const SizedBox(height: 26),
        FadeSlideIn(
          index: 1,
          child: Text(
            'LEADTEND FOR SMALL BUSINESS',
            style: theme.textTheme.labelSmall?.copyWith(
              color: scheme.primary,
              fontWeight: FontWeight.w800,
              letterSpacing: 1.2,
            ),
          ),
        ),
        const SizedBox(height: 10),
        FadeSlideIn(
          index: 1,
          child: Text(
            'Business growth,\ntended.',
            style: theme.textTheme.displaySmall,
          ),
        ),
        const SizedBox(height: 12),
        FadeSlideIn(
          index: 2,
          child: Text(
            'LeadTend helps small businesses get found, win customers and '
            'keep every project, payment and meeting organized in one app.',
            style: theme.textTheme.bodyLarge?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ),
        const SizedBox(height: 28),
        for (var i = 0; i < values.length; i++) ...[
          FadeSlideIn(
            index: 3 + i,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                IconChip(icon: values[i].$1, size: 46),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(values[i].$2, style: theme.textTheme.titleSmall),
                      const SizedBox(height: 2),
                      Text(
                        values[i].$3,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (i < values.length - 1) const SizedBox(height: 18),
        ],
      ],
    );
    if (!wide) {
      return PremiumCard(
        hero: true,
        padding: const EdgeInsets.all(24),
        child: content,
      );
    }
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            scheme.primary.withValues(alpha: 0.16),
            scheme.surface.withValues(alpha: 0.0),
          ],
        ),
      ),
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(56),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: content,
          ),
        ),
      ),
    );
  }
}

class _Actions extends StatelessWidget {
  const _Actions({
    required this.onCreate,
    required this.onSignIn,
    required this.onExplore,
    required this.onBook,
    required this.onSupport,
  });
  final VoidCallback onCreate;
  final VoidCallback onSignIn;
  final VoidCallback onExplore;
  final VoidCallback onBook;
  final VoidCallback onSupport;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        FadeSlideIn(
          index: 4,
          child: FilledButton.icon(
            key: const Key('welcome-create'),
            onPressed: onCreate,
            icon: const Icon(Icons.person_add_alt_outlined),
            label: const Text('Create account'),
          ),
        ),
        const SizedBox(height: 12),
        FadeSlideIn(
          index: 5,
          child: OutlinedButton.icon(
            key: const Key('welcome-signin'),
            onPressed: onSignIn,
            icon: const Icon(Icons.login_outlined),
            label: const Text('Sign in'),
          ),
        ),
        const SizedBox(height: 12),
        FadeSlideIn(
          index: 6,
          child: TextButton.icon(
            key: const Key('welcome-explore'),
            onPressed: onExplore,
            icon: const Icon(Icons.storefront_outlined),
            label: const Text('Explore services & pricing'),
          ),
        ),
        const SizedBox(height: 10),
        FadeSlideIn(
          index: 7,
          child: Wrap(
            alignment: WrapAlignment.center,
            spacing: 12,
            runSpacing: 12,
            children: [
              TextButton.icon(
                onPressed: onBook,
                icon: const Icon(Icons.event_outlined, size: 19),
                label: const Text('Book a meeting'),
              ),
              TextButton.icon(
                onPressed: onSupport,
                icon: const Icon(Icons.support_agent_outlined, size: 19),
                label: const Text('Support & legal'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'One app for customers and the LeadTend team — what you see is '
          'decided by your role, enforced by the server.',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}
