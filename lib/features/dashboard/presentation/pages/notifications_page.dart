import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/core/design_system/design_system.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/dashboard/domain/entities/app_notification.dart';
import 'package:leadtend_app/features/dashboard/presentation/controllers/dashboard_controller.dart';
import 'package:leadtend_app/features/dashboard/presentation/controllers/notifications_controller.dart';
import 'package:material_ui/material_ui.dart';

/// Activity: the signed-in user's real notification inbox
/// (`/api/v1/notifications`, own rows only, per-user read state)
/// above the honest timeline derived from their own records
/// (orders, invoices, payments, bookings). Nothing here pretends
/// to be a delivered push notification.
///
/// Virtualized slivers: both lists grow unbounded, so only
/// visible rows build.
class NotificationsPage extends ConsumerWidget {
  const NotificationsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final inbox = ref.watch(notificationInboxProvider);
    final dashboard = ref.watch(customerDashboardProvider);
    final width = MediaQuery.sizeOf(context).width;
    final inset = width > 1220 ? (width - 1180) / 2 : 20.0;
    return LtRefresh(
      onRefresh: () async {
        ref.invalidate(customerDashboardProvider);
        await ref.read(notificationInboxProvider.notifier).refresh();
      },
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          const SliverToBoxAdapter(
            child: PageHeader(
              eyebrow: 'Customer home',
              title: 'Activity',
              subtitle: 'Your notifications, orders, invoices and bookings',
            ),
          ),
          SliverPadding(
            padding: EdgeInsets.fromLTRB(inset, 4, inset, 0),
            sliver: SliverToBoxAdapter(child: _InboxControls(inbox: inbox)),
          ),
          ...inbox.when(
            loading: () => [
              SliverPadding(
                padding: EdgeInsets.fromLTRB(inset, 4, inset, 28),
                sliver: const SliverToBoxAdapter(
                  child: SkeletonList(rows: 4, shrinkWrap: true),
                ),
              ),
            ],
            error: (error, _) => [
              SliverPadding(
                padding: EdgeInsets.fromLTRB(inset, 4, inset, 28),
                sliver: SliverToBoxAdapter(
                  child: ErrorState(
                    failure: error is Failure
                        ? error
                        : UnknownFailure(error.toString()),
                    onRetry: () =>
                        ref.read(notificationInboxProvider.notifier).refresh(),
                  ),
                ),
              ),
            ],
            data: (state) => [
              if (state.items.isEmpty)
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(inset, 4, inset, 28),
                  sliver: SliverToBoxAdapter(
                    child: EmptyState(
                      icon: Icons.notifications_outlined,
                      title: state.unreadOnly
                          ? 'No unread notifications'
                          : 'No notifications yet',
                      message: state.unreadOnly
                          ? 'You are all caught up.'
                          : 'Booking, order, payment and approval '
                                'updates will appear here.',
                    ),
                  ),
                )
              else
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(inset, 4, inset, 0),
                  sliver: SliverList.builder(
                    itemCount: state.items.length,
                    itemBuilder: (context, index) => Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _NotificationCard(
                        notification: state.items[index],
                      ),
                    ),
                  ),
                ),
              if (state.hasMore)
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(inset, 0, inset, 28),
                  sliver: SliverToBoxAdapter(
                    child: Center(
                      child: OutlinedButton(
                        onPressed: state.loadingMore
                            ? null
                            : () async {
                                final failure = await ref
                                    .read(notificationInboxProvider.notifier)
                                    .loadMore();
                                if (failure != null && context.mounted) {
                                  _showFailure(context, failure);
                                }
                              },
                        child: Text(
                          state.loadingMore ? 'Loading…' : 'Load more',
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          ...dashboard.when(
            loading: () => const <Widget>[],
            error: (error, _) => [
              SliverPadding(
                padding: EdgeInsets.fromLTRB(inset, 4, inset, 28),
                sliver: SliverToBoxAdapter(
                  child: ErrorState(
                    failure: error is Failure
                        ? error
                        : UnknownFailure(error.toString()),
                    onRetry: () => ref.invalidate(customerDashboardProvider),
                  ),
                ),
              ),
            ],
            data: (cached) {
              final data = cached.value;
              final outstanding = data.billing?.outstandingMinor ?? 0;
              final upcoming = data.upcoming;
              if (outstanding <= 0 &&
                  upcoming.isEmpty &&
                  data.timeline.isEmpty &&
                  !cached.isStale) {
                return const <Widget>[];
              }
              return [
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(inset, 8, inset, 12),
                  sliver: SliverToBoxAdapter(
                    child: Text(
                      'From your records',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                ),
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(inset, 0, inset, 0),
                  sliver: SliverToBoxAdapter(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (cached.isStale) ...[
                          StaleDataBanner(
                            fetchedAt: cached.fetchedAt,
                            onRetry: () =>
                                ref.invalidate(customerDashboardProvider),
                          ),
                          const SizedBox(height: 14),
                        ],
                        if (outstanding > 0)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: PremiumCard(
                              hero: true,
                              onTap: () => context.go('/billing'),
                              child: Row(
                                children: [
                                  const IconChip(
                                    icon: Icons.receipt_long_outlined,
                                    size: 46,
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Outstanding balance',
                                          style: Theme.of(context)
                                              .textTheme
                                              .labelMedium,
                                        ),
                                        PriceText(
                                          amount: Fmt.moneyMinor(outstanding),
                                          period:
                                              'Review your invoices in Billing',
                                          large: true,
                                        ),
                                      ],
                                    ),
                                  ),
                                  const Icon(Icons.chevron_right),
                                ],
                              ),
                            ),
                          ),
                        if (upcoming.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: LtListCard(
                              icon: Icons.event_outlined,
                              title:
                                  'Next meeting '
                                  '${Fmt.dateTime(upcoming.first.slotStart)}',
                              subtitle:
                                  upcoming.first.service ?? 'Consultation',
                              onTap: () => context.go('/bookings'),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                if (data.timeline.isNotEmpty)
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(inset, 0, inset, 28),
                    sliver: SliverList.builder(
                      itemCount: data.timeline.length,
                      itemBuilder: (context, index) {
                        final milestone = data.timeline[index];
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: LtListCard(
                            icon: switch (milestone.kind) {
                              'booking' => Icons.event_outlined,
                              'invoice' => Icons.receipt_long_outlined,
                              'payment' => Icons.payments_outlined,
                              'profile' => Icons.person_outline,
                              _ => Icons.shopping_bag_outlined,
                            },
                            title: milestone.title,
                            subtitle:
                                '${milestone.detail} · '
                                '${Fmt.dateTime(milestone.at)}',
                            showChevron: false,
                            trailing: milestone.status == null
                                ? null
                                : StatusChip(status: milestone.status),
                          ),
                        );
                      },
                    ),
                  ),
              ];
            },
          ),
        ],
      ),
    );
  }
}

void _showFailure(BuildContext context, Failure failure) {
  ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(failure.message)));
}

/// All/Unread filter + mark-all-read, driven by server totals.
class _InboxControls extends ConsumerWidget {
  const _InboxControls({required this.inbox});
  final AsyncValue<NotificationInboxState> inbox;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = inbox.value;
    final unreadOnly = state?.unreadOnly ?? false;
    final unreadTotal = state?.unreadTotal ?? 0;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Wrap(
        spacing: 12,
        runSpacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          SegmentedButton<bool>(
            segments: [
              const ButtonSegment(value: false, label: Text('All')),
              ButtonSegment(
                value: true,
                label: Text(
                  unreadTotal > 0 ? 'Unread ($unreadTotal)' : 'Unread',
                ),
              ),
            ],
            selected: {unreadOnly},
            onSelectionChanged: state == null
                ? null
                : (selection) => ref
                      .read(notificationInboxProvider.notifier)
                      .setUnreadOnly(selection.first),
          ),
          if (unreadTotal > 0)
            TextButton.icon(
              onPressed: () async {
                final failure = await ref
                    .read(notificationInboxProvider.notifier)
                    .markAllRead();
                if (failure != null && context.mounted) {
                  _showFailure(context, failure);
                }
              },
              icon: const Icon(Icons.done_all_outlined),
              label: const Text('Mark all read'),
            ),
        ],
      ),
    );
  }
}

class _NotificationCard extends ConsumerWidget {
  const _NotificationCard({required this.notification});
  final AppNotification notification;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final route = appRouteForLinkPath(notification.linkPath);
    final subtitle = [
      if (notification.body.isNotEmpty) notification.body,
      Fmt.dateTime(notification.createdAt),
    ].join(' · ');
    return LtListCard(
      icon: _iconForKind(notification.kind),
      title: notification.title.isEmpty
          ? _humanizeKind(notification.kind)
          : notification.title,
      subtitle: subtitle,
      showChevron: route != null,
      semanticLabel:
          '${notification.isUnread ? 'Unread. ' : ''}'
          '${notification.title}. $subtitle',
      trailing: notification.isUnread
          ? Semantics(
              label: 'Unread',
              child: Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary,
                  shape: BoxShape.circle,
                ),
              ),
            )
          : null,
      onTap: () async {
        final failure = await ref
            .read(notificationInboxProvider.notifier)
            .markRead(notification);
        if (!context.mounted) return;
        if (failure != null) {
          _showFailure(context, failure);
          return;
        }
        if (route != null) context.go(route);
      },
    );
  }
}

IconData _iconForKind(String kind) => switch (kind) {
  final k when k.startsWith('booking') => Icons.event_outlined,
  final k when k.startsWith('order') => Icons.shopping_bag_outlined,
  final k when k.startsWith('payment') || k.startsWith('invoice') =>
    Icons.payments_outlined,
  final k when k.startsWith('approval') => Icons.how_to_reg_outlined,
  _ => Icons.notifications_outlined,
};

String _humanizeKind(String kind) {
  if (kind.isEmpty) return 'Notification';
  final words = kind.replaceAll('_', ' ');
  return words[0].toUpperCase() + words.substring(1);
}

/// Backend `link_path` values are web paths (`/app/...`); only
/// known destinations map to app routes. Unknown paths stay
/// non-navigating instead of guessing a destination.
String? appRouteForLinkPath(String? linkPath) => switch (linkPath) {
  '/app/bookings' || '/bookings' => '/bookings',
  '/app/orders' || '/orders' => '/orders',
  '/app/invoices' || '/billing' => '/billing',
  '/app/profile' || '/profile' => '/profile',
  _ => null,
};
