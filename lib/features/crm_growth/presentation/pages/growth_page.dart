import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/crm_growth/domain/entities/growth.dart';
import 'package:leadtend_app/features/crm_growth/domain/usecases/growth_usecases.dart';
import 'package:leadtend_app/features/crm_growth/presentation/controllers/growth_controller.dart';
import 'package:leadtend_app/features/crm_growth/presentation/widgets/growth_dialogs.dart';
import 'package:material_ui/material_ui.dart';

/// Staff growth hub: contact-submission triage, saved segments and
/// sender profiles. Each tab renders (and fetches) only with its
/// view permission; write actions only with the manage/execute
/// permission. The backend independently enforces RBAC — triage
/// also requires the platform workspace, so a 403 there is shown
/// honestly instead of an empty list.
class GrowthPage extends ConsumerStatefulWidget {
  const GrowthPage({super.key});

  @override
  ConsumerState<GrowthPage> createState() => _GrowthPageState();
}

class _GrowthPageState extends ConsumerState<GrowthPage> {
  int? _tab;

  @override
  Widget build(BuildContext context) {
    final caps = ref.watch(capabilitiesProvider);
    final tabs = <(String, IconData)>[
      if (caps.has(Perm.contactSubmissionsView))
        ('Inbox', Icons.mark_email_unread_outlined),
      if (caps.has(Perm.segmentsView)) ('Segments', Icons.filter_alt_outlined),
      if (caps.has(Perm.senderProfilesView))
        ('Sender profiles', Icons.badge_outlined),
    ];
    if (tabs.isEmpty) {
      return const EmptyState(
        icon: Icons.lock_outline,
        title: 'No access',
        message:
            'Your role does not include contact triage, saved '
            'segments or sender profiles. Ask a workspace admin if '
            'you need access.',
      );
    }
    final tab = (_tab ?? 0).clamp(0, tabs.length - 1);
    final width = MediaQuery.sizeOf(context).width;
    final inset = width > 1220 ? (width - 1180) / 2 : 0.0;
    final label = tabs[tab].$1;
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: EdgeInsets.symmetric(horizontal: inset),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                PageHeader(
                  title: 'Growth',
                  subtitle:
                      'Contact triage, saved lead segments and sender '
                      'identities for your workspace.',
                  actions: [
                    if (label == 'Segments' && caps.has(Perm.segmentsManage))
                      FilledButton.icon(
                        onPressed: _createSegment,
                        icon: const Icon(Icons.add),
                        label: const Text('New segment'),
                      ),
                    if (label == 'Sender profiles' &&
                        caps.has(Perm.senderProfilesManage))
                      FilledButton.icon(
                        onPressed: _createSenderProfile,
                        icon: const Icon(Icons.add),
                        label: const Text('New profile'),
                      ),
                  ],
                ),
                if (tabs.length > 1)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
                    child: SegmentedButton<int>(
                      segments: [
                        for (var i = 0; i < tabs.length; i++)
                          ButtonSegment(
                            value: i,
                            icon: Icon(tabs[i].$2),
                            label: Text(tabs[i].$1),
                          ),
                      ],
                      selected: {tab},
                      onSelectionChanged: (s) => setState(() => _tab = s.first),
                    ),
                  ),
              ],
            ),
          ),
        ),
        SliverPadding(
          padding: EdgeInsets.fromLTRB(inset, 0, inset, 32),
          sliver: switch (label) {
            'Inbox' => const _InboxTab(),
            'Segments' => const _SegmentsTab(),
            _ => const _SenderProfilesTab(),
          },
        ),
      ],
    );
  }

  Future<void> _createSegment() async {
    final created = await showSegmentForm(
      context,
      onSubmit: (draft) async {
        final result = await ref
            .read(growthRepositoryProvider)
            .createSegment(draft);
        return result.failureOrNull;
      },
    );
    if (created && mounted) {
      ref.invalidate(segmentsProvider);
      showSnack(context, 'Segment created.');
    }
  }

  Future<void> _createSenderProfile() async {
    final created = await showSenderProfileForm(
      context,
      onSubmit: (draft) async {
        final result = await ref
            .read(growthRepositoryProvider)
            .createSenderProfile(draft);
        return result.failureOrNull;
      },
    );
    if (created && mounted) {
      ref.invalidate(senderProfilesProvider);
      showSnack(context, 'Sender profile created.');
    }
  }
}

class _CountLabel extends StatelessWidget {
  const _CountLabel({required this.total, required this.shown});
  final int total;
  final int shown;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
      child: Text(
        shown < total ? 'Showing $shown of $total' : '$total total',
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

Widget _loadingSliver(String label) => SliverToBoxAdapter(
  child: Padding(
    padding: const EdgeInsets.all(32),
    child: LoadingState(label: label),
  ),
);

class _InboxTab extends ConsumerStatefulWidget {
  const _InboxTab();

  @override
  ConsumerState<_InboxTab> createState() => _InboxTabState();
}

class _InboxTabState extends ConsumerState<_InboxTab> {
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  void _onSearch(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      if (mounted) {
        ref.read(submissionFilterProvider.notifier).setSearch(value);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final filter = ref.watch(submissionFilterProvider);
    final async = ref.watch(submissionsProvider);
    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SearchField(
                  hint: 'Search name, email or message…',
                  onChanged: _onSearch,
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ChoiceChip(
                      label: const Text('All'),
                      selected: filter.status == null,
                      onSelected: (_) => ref
                          .read(submissionFilterProvider.notifier)
                          .setStatus(null),
                    ),
                    for (final status in submissionStatuses)
                      ChoiceChip(
                        label: Text(Fmt.humanize(status)),
                        selected: filter.status == status,
                        onSelected: (_) => ref
                            .read(submissionFilterProvider.notifier)
                            .setStatus(status),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
        async.when(
          loading: () => _loadingSliver('Loading submissions…'),
          error: (error, _) => SliverToBoxAdapter(
            child: ErrorState(
              failure: growthFailure(error),
              onRetry: () => ref.invalidate(submissionsProvider),
            ),
          ),
          data: (page) {
            if (page.items.isEmpty) {
              return const SliverToBoxAdapter(
                child: EmptyState(
                  icon: Icons.inbox_outlined,
                  title: 'No submissions',
                  message:
                      'No contact-form submissions match. New '
                      'submissions from the public contact form '
                      'appear here, unread first.',
                ),
              );
            }
            return SliverMainAxisGroup(
              slivers: [
                SliverToBoxAdapter(
                  child: _CountLabel(
                    total: page.total,
                    shown: page.items.length,
                  ),
                ),
                SliverList.builder(
                  itemCount: page.items.length,
                  itemBuilder: (context, index) {
                    final item = page.items[index];
                    final subtitle = [
                      item.email,
                      if (item.company != null) item.company!,
                      if (item.serviceInterest != null)
                        Fmt.humanize(item.serviceInterest),
                    ].join(' · ');
                    // A plain row, not a ListTile: ListTile caps
                    // its trailing slot at the tile height, so the
                    // status chip + date column overflowed even at
                    // 1.3x text (8px; 32px at 2.0x). This row
                    // grows with its content, text never clamped.
                    return InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () =>
                          context.go('/crm/growth/submissions/${item.id}'),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 10,
                        ),
                        child: Row(
                          children: [
                            CircleAvatar(child: Text(Fmt.initials(item.name))),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    item.name,
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleMedium
                                        ?.copyWith(
                                          fontWeight: item.isNew
                                              ? FontWeight.w700
                                              : null,
                                        ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '$subtitle\n${item.message}',
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodyMedium
                                        ?.copyWith(
                                          color: Theme.of(context)
                                              .colorScheme
                                              .onSurfaceVariant,
                                        ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 16),
                            Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                StatusChip(status: item.status),
                                const SizedBox(height: 4),
                                Text(
                                  Fmt.date(item.createdAt),
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
                if (page.items.length < page.total)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: FilledButton.icon(
                        onPressed: () => ref
                            .read(submissionsLimitProvider.notifier)
                            .loadMore(),
                        icon: const Icon(Icons.expand_more),
                        label: const Text('Load more submissions'),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _SegmentsTab extends ConsumerWidget {
  const _SegmentsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final caps = ref.watch(capabilitiesProvider);
    final async = ref.watch(segmentsProvider);
    return async.when(
      loading: () => _loadingSliver('Loading segments…'),
      error: (error, _) => SliverToBoxAdapter(
        child: ErrorState(
          failure: growthFailure(error),
          onRetry: () => ref.invalidate(segmentsProvider),
        ),
      ),
      data: (page) {
        if (page.items.isEmpty) {
          return SliverToBoxAdapter(
            child: EmptyState(
              icon: Icons.filter_alt_outlined,
              title: 'No saved segments',
              message:
                  'Saved segments are reusable lead filters. '
                  'Create one to preview matching leads instantly.',
              action: caps.has(Perm.segmentsManage)
                  ? FilledButton.icon(
                      onPressed: () async {
                        final created = await showSegmentForm(
                          context,
                          onSubmit: (draft) async {
                            final result = await ref
                                .read(growthRepositoryProvider)
                                .createSegment(draft);
                            return result.failureOrNull;
                          },
                        );
                        if (created && context.mounted) {
                          ref.invalidate(segmentsProvider);
                          showSnack(context, 'Segment created.');
                        }
                      },
                      icon: const Icon(Icons.add),
                      label: const Text('New segment'),
                    )
                  : null,
            ),
          );
        }
        return SliverMainAxisGroup(
          slivers: [
            SliverToBoxAdapter(
              child: _CountLabel(total: page.total, shown: page.items.length),
            ),
            SliverList.builder(
              itemCount: page.items.length,
              itemBuilder: (context, index) {
                final segment = page.items[index];
                final labels = segmentFilterLabels(segment.definition);
                return ListTile(
                  minTileHeight: 56,
                  leading: const CircleAvatar(
                    child: Icon(Icons.filter_alt_outlined),
                  ),
                  title: Text(segment.name),
                  subtitle: Text(
                    labels.isEmpty
                        ? 'All leads (no filters set)'
                        : labels.join(' · '),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => context.go('/crm/growth/segments/${segment.id}'),
                );
              },
            ),
            if (page.items.length < page.total)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: FilledButton.icon(
                    onPressed: () =>
                        ref.read(segmentsLimitProvider.notifier).loadMore(),
                    icon: const Icon(Icons.expand_more),
                    label: const Text('Load more segments'),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class _SenderProfilesTab extends ConsumerWidget {
  const _SenderProfilesTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final caps = ref.watch(capabilitiesProvider);
    final channel = ref.watch(senderChannelProvider);
    final async = ref.watch(senderProfilesProvider);
    return SliverMainAxisGroup(
      slivers: [
        const SliverToBoxAdapter(
          child: Padding(
            padding: EdgeInsets.fromLTRB(20, 12, 20, 8),
            child: NoticeBanner(
              message:
                  'Sender profiles are display identities shown to '
                  'recipients. They do not connect a WhatsApp, '
                  'Instagram or email account — no platform login, '
                  'password or token is stored, and nothing is sent '
                  'from here.',
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ChoiceChip(
                  label: const Text('All channels'),
                  selected: channel == null,
                  onSelected: (_) =>
                      ref.read(senderChannelProvider.notifier).set(null),
                ),
                for (final option in senderChannels)
                  ChoiceChip(
                    label: Text(Fmt.humanize(option)),
                    selected: channel == option,
                    onSelected: (_) =>
                        ref.read(senderChannelProvider.notifier).set(option),
                  ),
              ],
            ),
          ),
        ),
        async.when(
          loading: () => _loadingSliver('Loading sender profiles…'),
          error: (error, _) => SliverToBoxAdapter(
            child: ErrorState(
              failure: growthFailure(error),
              onRetry: () => ref.invalidate(senderProfilesProvider),
            ),
          ),
          data: (items) {
            if (items.isEmpty) {
              return const SliverToBoxAdapter(
                child: EmptyState(
                  icon: Icons.badge_outlined,
                  title: 'No sender profiles',
                  message:
                      'No sender identities for this channel yet. '
                      'Create one to control the name and handle '
                      'recipients see.',
                ),
              );
            }
            return SliverList.builder(
              itemCount: items.length,
              itemBuilder: (context, index) {
                final profile = items[index];
                return ListTile(
                  minTileHeight: 56,
                  leading: CircleAvatar(
                    child: Icon(switch (profile.channel) {
                      'email' => Icons.mail_outline,
                      'instagram' => Icons.camera_alt_outlined,
                      _ => Icons.chat_outlined,
                    }),
                  ),
                  title: Text(profile.displayName),
                  subtitle: Text(
                    '${Fmt.humanize(profile.channel)} · '
                    '${profile.handleOrAddress}'
                    '${profile.isActive ? '' : ' · Inactive'}',
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (profile.isDefault)
                        const StatusChip(status: 'Default'),
                      if (caps.has(Perm.senderProfilesManage))
                        PopupMenuButton<String>(
                          tooltip: 'Profile actions',
                          onSelected: (action) =>
                              _onAction(context, ref, profile, action),
                          itemBuilder: (context) => const [
                            PopupMenuItem(value: 'edit', child: Text('Edit')),
                            PopupMenuItem(
                              value: 'delete',
                              child: Text('Delete'),
                            ),
                          ],
                        ),
                    ],
                  ),
                );
              },
            );
          },
        ),
      ],
    );
  }

  Future<void> _onAction(
    BuildContext context,
    WidgetRef ref,
    SenderProfile profile,
    String action,
  ) async {
    if (action == 'edit') {
      final saved = await showSenderProfileForm(
        context,
        existing: profile,
        onSubmit: (draft) async {
          final result = await ref
              .read(growthRepositoryProvider)
              .updateSenderProfile(profile.id, draft);
          return result.failureOrNull;
        },
      );
      if (saved && context.mounted) {
        ref.invalidate(senderProfilesProvider);
        showSnack(context, 'Sender profile saved.');
      }
      return;
    }
    final confirmed = await confirmDialog(
      context,
      title: 'Delete sender profile?',
      message:
          '“${profile.displayName}” (${profile.handleOrAddress}) '
          'will be removed. This cannot be undone.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!confirmed || !context.mounted) return;
    final result = await ref
        .read(growthRepositoryProvider)
        .deleteSenderProfile(profile.id);
    if (!context.mounted) return;
    result.fold((_) {
      ref.invalidate(senderProfilesProvider);
      showSnack(context, 'Sender profile deleted.');
    }, (failure) => showSnack(context, failure.message));
  }
}
