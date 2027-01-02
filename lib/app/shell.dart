import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/core/design_system/motion.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:leadtend_app/features/dashboard/presentation/controllers/notifications_controller.dart';
import 'package:material_ui/material_ui.dart';

final class ShellDestination {
  const ShellDestination({
    required this.path,
    required this.label,
    required this.icon,
    required this.selectedIcon,
    this.section = 'Main',
  });
  final String path;
  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final String section;
}

/// Navigation is permission-driven: destinations render only when the
/// session holds the required permission. Customers never see CRM modules;
/// staff see exactly what their role allows. Signed-out visitors get the
/// public sections only (services, booking, support) — never account
/// destinations that would bounce them to sign-in.
List<ShellDestination> destinationsFor(
  Capabilities capabilities, {
  bool signedIn = true,
}) {
  if (!signedIn) {
    return const [
      ShellDestination(
        path: '/explore',
        label: 'Explore',
        icon: Icons.explore_outlined,
        selectedIcon: Icons.explore,
      ),
      ShellDestination(
        path: '/services',
        label: 'Services',
        icon: Icons.storefront_outlined,
        selectedIcon: Icons.storefront,
      ),
      ShellDestination(
        path: '/blog',
        label: 'Blog',
        icon: Icons.article_outlined,
        selectedIcon: Icons.article,
      ),
      ShellDestination(
        path: '/updates',
        label: 'Updates',
        icon: Icons.campaign_outlined,
        selectedIcon: Icons.campaign,
      ),
      ShellDestination(
        path: '/more',
        label: 'More',
        icon: Icons.grid_view_outlined,
        selectedIcon: Icons.grid_view,
      ),
    ];
  }
  return [
    const ShellDestination(
      path: '/home',
      label: 'Home',
      icon: Icons.home_outlined,
      selectedIcon: Icons.home,
    ),
    if (capabilities.has(Perm.ordersView))
      const ShellDestination(
        path: '/orders',
        label: 'Purchases',
        icon: Icons.shopping_bag_outlined,
        selectedIcon: Icons.shopping_bag,
      ),
    if (capabilities.has(Perm.ordersView))
      const ShellDestination(
        path: '/my-services',
        label: 'My Services',
        icon: Icons.workspace_premium_outlined,
        selectedIcon: Icons.workspace_premium,
      ),
    const ShellDestination(
      path: '/notifications',
      label: 'Activity',
      icon: Icons.notifications_outlined,
      selectedIcon: Icons.notifications,
    ),
    const ShellDestination(
      path: '/services',
      label: 'Services',
      icon: Icons.storefront_outlined,
      selectedIcon: Icons.storefront,
    ),
    if (capabilities.has(Perm.customerBookingsView) ||
        capabilities.has(Perm.bookingsView))
      const ShellDestination(
        path: '/bookings',
        label: 'Bookings',
        icon: Icons.event_outlined,
        selectedIcon: Icons.event,
      ),
    if (capabilities.has(Perm.customerBillingView))
      const ShellDestination(
        path: '/billing',
        label: 'Billing',
        icon: Icons.receipt_long_outlined,
        selectedIcon: Icons.receipt_long,
      ),
    if (capabilities.hasCustomerWorkspace)
      const ShellDestination(
        path: '/my-business',
        label: 'My Business',
        icon: Icons.business_center_outlined,
        selectedIcon: Icons.business_center,
        section: 'My business',
      ),
    if (capabilities.hasCustomerWorkspace)
      const ShellDestination(
        path: '/support/chat',
        label: 'Support chat',
        icon: Icons.forum_outlined,
        selectedIcon: Icons.forum,
        section: 'My business',
      ),
    if (capabilities.has(Perm.dashboardView))
      const ShellDestination(
        path: '/crm',
        label: 'CRM',
        icon: Icons.dashboard_outlined,
        selectedIcon: Icons.dashboard,
        section: 'CRM',
      ),
    if (capabilities.has(Perm.leadsView))
      const ShellDestination(
        path: '/crm/leads',
        label: 'Leads',
        icon: Icons.people_outline,
        selectedIcon: Icons.people,
        section: 'CRM',
      ),
    if (capabilities.has(Perm.negotiationView))
      const ShellDestination(
        path: '/crm/negotiation',
        label: 'Negotiation',
        icon: Icons.handshake_outlined,
        selectedIcon: Icons.handshake,
        section: 'CRM',
      ),
    if (capabilities.hasAny(const [Perm.contactsView, Perm.accountsView]))
      const ShellDestination(
        path: '/crm/directory',
        label: 'Directory',
        icon: Icons.contacts_outlined,
        selectedIcon: Icons.contacts,
        section: 'CRM',
      ),
    if (capabilities.hasAny(const [
      Perm.opportunitiesView,
      Perm.pipelineStagesView,
    ]))
      const ShellDestination(
        path: '/crm/pipeline',
        label: 'Pipeline',
        icon: Icons.handshake_outlined,
        selectedIcon: Icons.handshake,
        section: 'CRM',
      ),
    if (capabilities.hasGrowthAccess)
      const ShellDestination(
        path: '/crm/growth',
        label: 'Growth',
        icon: Icons.trending_up_outlined,
        selectedIcon: Icons.trending_up,
        section: 'CRM',
      ),
    if (capabilities.has(Perm.outreachView))
      const ShellDestination(
        path: '/crm/outreach',
        label: 'Outreach',
        icon: Icons.event_note_outlined,
        selectedIcon: Icons.event_note,
        section: 'CRM',
      ),
    if (capabilities.has(Perm.enrichmentView))
      const ShellDestination(
        path: '/crm/enrichment',
        label: 'Enrichment',
        icon: Icons.travel_explore_outlined,
        selectedIcon: Icons.travel_explore,
        section: 'CRM',
      ),
    if (capabilities.hasEnrichmentJobsAccess)
      const ShellDestination(
        path: '/crm/enrichment-jobs',
        label: 'Enrichment jobs',
        icon: Icons.queue_outlined,
        selectedIcon: Icons.queue,
        section: 'CRM',
      ),
    if (capabilities.hasAiAccess)
      const ShellDestination(
        path: '/crm/ai',
        label: 'AI',
        icon: Icons.auto_awesome_outlined,
        selectedIcon: Icons.auto_awesome,
        section: 'CRM',
      ),
    if (capabilities.hasProspectingAccess)
      const ShellDestination(
        path: '/crm/prospecting',
        label: 'Prospecting',
        icon: Icons.storefront_outlined,
        selectedIcon: Icons.storefront,
        section: 'CRM',
      ),
    if (capabilities.hasSenderProfilesAccess)
      const ShellDestination(
        path: '/crm/sender-profiles',
        label: 'Sender profiles',
        icon: Icons.badge_outlined,
        selectedIcon: Icons.badge,
        section: 'CRM',
      ),
    if (capabilities.has(Perm.analyticsView))
      const ShellDestination(
        path: '/crm/analytics',
        label: 'Analytics',
        icon: Icons.analytics_outlined,
        selectedIcon: Icons.analytics,
        section: 'CRM',
      ),
    if (capabilities.hasInsightsAccess)
      const ShellDestination(
        path: '/crm/insights',
        label: 'Insights',
        icon: Icons.insights_outlined,
        selectedIcon: Icons.insights,
        section: 'CRM',
      ),
    if (capabilities.hasLibraryAccess)
      const ShellDestination(
        path: '/crm/library',
        label: 'Tags & media',
        icon: Icons.label_outline,
        selectedIcon: Icons.label,
        section: 'CRM',
      ),
    if (capabilities.hasBiAccess)
      const ShellDestination(
        path: '/crm/bi',
        label: 'BI',
        icon: Icons.dashboard_customize_outlined,
        selectedIcon: Icons.dashboard_customize,
        section: 'CRM',
      ),
    if (capabilities.hasEmailTemplatesAccess)
      const ShellDestination(
        path: '/crm/email-templates',
        label: 'Email templates',
        icon: Icons.markunread_mailbox_outlined,
        selectedIcon: Icons.markunread_mailbox,
        section: 'CRM',
      ),
    if (capabilities.hasCommunicationTemplatesAccess)
      const ShellDestination(
        path: '/crm/communication-templates',
        label: 'Communication templates',
        icon: Icons.forum_outlined,
        selectedIcon: Icons.forum,
        section: 'CRM',
      ),
    if (capabilities.hasCrmCompletenessAccess)
      const ShellDestination(
        path: '/crm/records',
        label: 'CRM records',
        icon: Icons.view_list_outlined,
        selectedIcon: Icons.view_list,
        section: 'CRM',
      ),
    if (capabilities.hasEmailDomainChecksAccess)
      const ShellDestination(
        path: '/crm/email-domain-checks',
        label: 'Email domain checks',
        icon: Icons.mark_email_read_outlined,
        selectedIcon: Icons.mark_email_read,
        section: 'CRM',
      ),
    if (capabilities.has(Perm.analyticsView))
      const ShellDestination(
        path: '/crm/intelligence',
        label: 'BI & Market',
        icon: Icons.insights_outlined,
        selectedIcon: Icons.insights,
        section: 'CRM',
      ),
    if (capabilities.hasAny(const [
      Perm.approvalsView,
      Perm.tasksView,
      Perm.trashView,
      Perm.teamView,
      Perm.rolesView,
      Perm.pricingView,
      Perm.auditLogsView,
      Perm.aiEngineView,
      Perm.bookingsView,
      Perm.paymentsView,
      Perm.contractsView,
      Perm.conversationsView,
      Perm.meetingsView,
      Perm.proposalsView,
      Perm.mailView,
      Perm.mailManage,
      Perm.dataErasureAdmin,
      Perm.usageView,
      Perm.observabilityView,
    ]))
      const ShellDestination(
        path: '/crm/operations',
        label: 'Operations',
        icon: Icons.admin_panel_settings_outlined,
        selectedIcon: Icons.admin_panel_settings,
        section: 'CRM',
      ),
    if (capabilities.hasBusinesses)
      const ShellDestination(
        path: '/my-business/businesses',
        label: 'My businesses',
        icon: Icons.storefront_outlined,
        selectedIcon: Icons.storefront,
        section: 'My business',
      ),
    if (capabilities.hasB2b)
      const ShellDestination(
        path: '/my-business/b2b',
        label: 'B2B commerce',
        icon: Icons.handshake_outlined,
        selectedIcon: Icons.handshake,
        section: 'My business',
      ),
    if (capabilities.hasContentAdmin)
      const ShellDestination(
        path: '/content-admin',
        label: 'Content',
        icon: Icons.newspaper_outlined,
        selectedIcon: Icons.newspaper,
        section: 'CRM',
      ),
    if (capabilities.hasSupportInbox)
      const ShellDestination(
        path: '/support/inbox',
        label: 'Support inbox',
        icon: Icons.inbox_outlined,
        selectedIcon: Icons.inbox,
        section: 'CRM',
      ),
    const ShellDestination(
      path: '/explore',
      label: 'Explore',
      icon: Icons.explore_outlined,
      selectedIcon: Icons.explore,
      section: 'Discover',
    ),
    const ShellDestination(
      path: '/blog',
      label: 'Blog',
      icon: Icons.article_outlined,
      selectedIcon: Icons.article,
      section: 'Discover',
    ),
    const ShellDestination(
      path: '/updates',
      label: 'Updates',
      icon: Icons.campaign_outlined,
      selectedIcon: Icons.campaign,
      section: 'Discover',
    ),
    if (capabilities.has(Perm.customerProfileView))
      const ShellDestination(
        path: '/profile',
        label: 'Profile',
        icon: Icons.person_outline,
        selectedIcon: Icons.person,
        section: 'Account',
      ),
    const ShellDestination(
      path: '/support',
      label: 'Support',
      icon: Icons.support_agent_outlined,
      selectedIcon: Icons.support_agent,
      section: 'Account',
    ),
    const ShellDestination(
      path: '/settings',
      label: 'Settings',
      icon: Icons.settings_outlined,
      selectedIcon: Icons.settings,
      section: 'Account',
    ),
  ];
}

int _selectedIndex(List<ShellDestination> destinations, String location) {
  var best = 0;
  var bestLength = -1;
  for (var i = 0; i < destinations.length; i++) {
    final path = destinations[i].path;
    if ((location == path || location.startsWith('$path/')) &&
        path.length > bestLength) {
      best = i;
      bestLength = path.length;
    }
  }
  return best;
}

/// Adaptive shell: bottom navigation on phone, sidebar on tablet/Windows.
class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final capabilities = ref.watch(capabilitiesProvider);
    final session = ref.watch(sessionProvider);
    final destinations = destinationsFor(
      capabilities,
      signedIn: session != null,
    );
    // Own unread notification count (badge); signed-out and error
    // states simply show no badge.
    final unread = session == null
        ? null
        : ref.watch(unreadNotificationCountProvider).value;
    Widget badged(IconData icon, String path) {
      final widget = Icon(icon);
      if (path != '/notifications' || unread == null || unread <= 0) {
        return widget;
      }
      return Badge(label: Text(unread > 99 ? '99+' : '$unread'), child: widget);
    }

    final location = GoRouterState.of(context).matchedLocation;
    final selected = _selectedIndex(destinations, location);
    final width = MediaQuery.sizeOf(context).width;
    final wide = width >= LtBreakpoints.wide;
    final rail = width >= LtBreakpoints.rail && !wide;

    if (wide) {
      return _DestinationShortcuts(
        destinations: destinations,
        child: _DesktopShellFrame(
          content: child,
          builder: (content) => Scaffold(
            body: Row(
              children: [
                _Sidebar(
                  destinations: destinations,
                  selected: selected,
                  userName: session?.user.displayName ?? '',
                  roleName: session?.roleName ?? '',
                  onSelect: (i) => context.go(destinations[i].path),
                  onSignOut: () =>
                      ref.read(authControllerProvider.notifier).logout(),
                  signedIn: session != null,
                  unreadNotifications: unread ?? 0,
                ),
                const VerticalDivider(width: 1),
                Expanded(child: content),
              ],
            ),
          ),
        ),
      );
    }
    if (rail) {
      return _DestinationShortcuts(
        destinations: destinations,
        child: _DesktopShellFrame(
          content: child,
          builder: (content) => Scaffold(
            body: Row(
              children: [
                NavigationRail(
                  selectedIndex: selected,
                  onDestinationSelected: (i) =>
                      context.go(destinations[i].path),
                  labelType: NavigationRailLabelType.all,
                  leading: const Padding(
                    padding: EdgeInsets.symmetric(vertical: 16),
                    child: LtLogo(height: 30),
                  ),
                  trailing: session == null
                      ? Padding(
                          padding: const EdgeInsets.only(bottom: 16),
                          child: IconButton.filled(
                            tooltip: 'Sign in',
                            onPressed: () => context.go('/login'),
                            icon: const Icon(Icons.login_outlined),
                          ),
                        )
                      : null,
                  destinations: [
                    for (final destination in destinations)
                      NavigationRailDestination(
                        icon: badged(destination.icon, destination.path),
                        selectedIcon: badged(
                          destination.selectedIcon,
                          destination.path,
                        ),
                        label: Text(destination.label),
                      ),
                  ],
                ),
                const VerticalDivider(width: 1),
                Expanded(child: content),
              ],
            ),
          ),
        ),
      );
    }
    // Phone: primary destinations + More sheet for the rest. The public
    // shell has only 3 destinations, so no More sheet is needed there.
    if (destinations.length <= 4) {
      return Scaffold(
        body: child,
        bottomNavigationBar: _NavBarFrame(
          child: NavigationBar(
            selectedIndex: selected,
            onDestinationSelected: (index) =>
                context.go(destinations[index].path),
            destinations: [
              for (final destination in destinations)
                NavigationDestination(
                  icon: badged(destination.icon, destination.path),
                  selectedIcon: badged(
                    destination.selectedIcon,
                    destination.path,
                  ),
                  label: destination.label,
                ),
            ],
          ),
        ),
      );
    }
    // Staff live in CRM/Operations: when those destinations exist
    // they take the primary slots instead of customer sections, so
    // the hub is one tap away on Android, not buried in More.
    final byPath = {for (final d in destinations) d.path: d};
    final staffPrimary = [
      byPath['/home'],
      byPath['/crm'],
      byPath['/crm/operations'],
      byPath['/notifications'],
    ].whereType<ShellDestination>().toList();
    final primary = staffPrimary.length == 4
        ? staffPrimary
        : destinations.take(4).toList();
    final primaryIndexes = [for (final d in primary) destinations.indexOf(d)];
    final primarySelected = primaryIndexes.contains(selected)
        ? primaryIndexes.indexOf(selected)
        : 4;
    return Scaffold(
      body: child,
      bottomNavigationBar: _NavBarFrame(
        child: NavigationBar(
          selectedIndex: primarySelected,
          onDestinationSelected: (index) {
            if (index < primary.length) {
              context.go(primary[index].path);
            } else {
              _showMore(context, destinations, selected, unread);
            }
          },
          destinations: [
            for (final destination in primary)
              NavigationDestination(
                // Badged like every other branch: the unread count
                // must be visible on the phone bar, not only in
                // the sidebar/rail.
                icon: badged(destination.icon, destination.path),
                selectedIcon: badged(
                  destination.selectedIcon,
                  destination.path,
                ),
                label: destination.label,
              ),
            const NavigationDestination(
              icon: Icon(Icons.more_horiz_outlined),
              selectedIcon: Icon(Icons.more_horiz),
              label: 'More',
            ),
          ],
        ),
      ),
    );
  }

  void _showMore(
    BuildContext context,
    List<ShellDestination> destinations,
    int selected,
    int? unread,
  ) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) {
        final theme = Theme.of(sheetContext);
        return SafeArea(
          top: false,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(sheetContext).height * 0.82,
            ),
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.only(bottom: 12),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                  child: Text(
                    'All sections',
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                for (var i = 0; i < destinations.length; i++) ...[
                  if (i == 0 ||
                      destinations[i].section != destinations[i - 1].section)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 14, 20, 4),
                      child: Text(
                        destinations[i].section.toUpperCase(),
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                          letterSpacing: 1.2,
                        ),
                      ),
                    ),
                  ListTile(
                    minTileHeight: 56,
                    leading: Badge(
                      isLabelVisible:
                          destinations[i].path == '/notifications' &&
                          (unread ?? 0) > 0,
                      label: Text(
                        (unread ?? 0) > 99 ? '99+' : '${unread ?? 0}',
                      ),
                      child: Icon(
                        i == selected
                            ? destinations[i].selectedIcon
                            : destinations[i].icon,
                        color: i == selected
                            ? theme.colorScheme.primary
                            : theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    title: Text(destinations[i].label),
                    selected: i == selected,
                    trailing: i == selected
                        ? Icon(
                            Icons.check_circle,
                            color: theme.colorScheme.primary,
                          )
                        : null,
                    onTap: () {
                      Navigator.of(sheetContext).pop();
                      context.go(destinations[i].path);
                    },
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class _Sidebar extends StatelessWidget {
  const _Sidebar({
    required this.destinations,
    required this.selected,
    required this.userName,
    required this.roleName,
    required this.onSelect,
    required this.onSignOut,
    required this.signedIn,
    this.unreadNotifications = 0,
  });
  final List<ShellDestination> destinations;
  final int selected;
  final String userName;
  final String roleName;
  final ValueChanged<int> onSelect;
  final VoidCallback onSignOut;
  final bool signedIn;
  final int unreadNotifications;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // Precompute section headers: mutating state inside a Builder during
    // the build loop would repeat the header for every destination.
    final showHeader = <bool>[
      for (var i = 0; i < destinations.length; i++)
        i == 0 || destinations[i].section != destinations[i - 1].section,
    ];
    // Material (not a colored Container/ColoredBox) so the sidebar
    // ListTiles paint their selected color and ink splashes visibly.
    return Material(
      color: theme.colorScheme.surface,
      child: SizedBox(
        width: 264,
        child: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 20, 20, 12),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: LtLogo(height: 38),
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  children: [
                    for (var i = 0; i < destinations.length; i++) ...[
                      if (showHeader[i]) ...[
                        Padding(
                          padding: const EdgeInsets.fromLTRB(12, 16, 12, 6),
                          child: Text(
                            destinations[i].section.toUpperCase(),
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                              letterSpacing: 1.2,
                            ),
                          ),
                        ),
                      ],
                      ListTile(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(LtRadius.control),
                        ),
                        minTileHeight: LtTouch.minTarget,
                        hoverColor: theme.colorScheme.primary.withValues(
                          alpha: 0.06,
                        ),
                        focusColor: theme.colorScheme.primary.withValues(
                          alpha: 0.28,
                        ),
                        selected: i == selected,
                        selectedTileColor: theme.colorScheme.primary.withValues(
                          alpha: 0.14,
                        ),
                        leading: Badge(
                          isLabelVisible:
                              destinations[i].path == '/notifications' &&
                              unreadNotifications > 0,
                          label: Text(
                            unreadNotifications > 99
                                ? '99+'
                                : '$unreadNotifications',
                          ),
                          child: Icon(
                            i == selected
                                ? destinations[i].selectedIcon
                                : destinations[i].icon,
                            color: i == selected
                                ? theme.colorScheme.primary
                                : theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                        title: Text(destinations[i].label),
                        onTap: () => onSelect(i),
                      ),
                    ],
                  ],
                ),
              ),
              const Divider(height: 1),
              if (!signedIn)
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      FilledButton.icon(
                        onPressed: () => context.go('/login'),
                        icon: const Icon(Icons.login_outlined),
                        label: const Text('Sign in'),
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton(
                        onPressed: () => context.go('/register'),
                        child: const Text('Create account'),
                      ),
                    ],
                  ),
                )
              else
                ListTile(
                  leading: CircleAvatar(child: Text(Fmt.initials(userName))),
                  title: Text(userName, overflow: TextOverflow.ellipsis),
                  subtitle: Text(roleName, overflow: TextOverflow.ellipsis),
                  trailing: IconButton(
                    tooltip: 'Sign out',
                    icon: const Icon(Icons.logout_outlined),
                    onPressed: onSignOut,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Honest 403 screen for deep links without the required permission.
class ForbiddenPage extends StatelessWidget {
  const ForbiddenPage({super.key, required this.permission});
  final String permission;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: EmptyState(
        icon: Icons.lock_outline,
        title: 'No access to this section',
        message:
            'Your role does not include the "$permission" permission. '
            'Ask a workspace admin if you need access.',
        action: FilledButton.icon(
          onPressed: () => context.go('/home'),
          icon: const Icon(Icons.home_outlined),
          label: const Text('Go home'),
        ),
      ),
    );
  }
}

class SplashPage extends StatelessWidget {
  const SplashPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const LtLogo(height: 56),
            const SizedBox(height: 14),
            Text(
              'Business growth, tended.',
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 28),
            const SizedBox(
              width: 26,
              height: 26,
              child: CircularProgressIndicator(strokeWidth: 2.5),
            ),
          ],
        ),
      ),
    );
  }
}

/// Desktop keyboard shortcuts: Ctrl/Cmd+1..9 jump to a destination.
class _DestinationShortcuts extends StatelessWidget {
  const _DestinationShortcuts({
    required this.destinations,
    required this.child,
  });
  final List<ShellDestination> destinations;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    const keys = [
      LogicalKeyboardKey.digit1,
      LogicalKeyboardKey.digit2,
      LogicalKeyboardKey.digit3,
      LogicalKeyboardKey.digit4,
      LogicalKeyboardKey.digit5,
      LogicalKeyboardKey.digit6,
      LogicalKeyboardKey.digit7,
      LogicalKeyboardKey.digit8,
      LogicalKeyboardKey.digit9,
    ];
    return CallbackShortcuts(
      bindings: {
        for (var i = 0; i < destinations.length && i < keys.length; i++) ...{
          SingleActivator(keys[i], control: true): () =>
              context.go(destinations[i].path),
          SingleActivator(keys[i], meta: true): () =>
              context.go(destinations[i].path),
        },
      },
      // skipTraversal: this autofocus anchor only exists so the
      // shortcuts work before any click; it must not consume the
      // first Tab stop (that belongs to skip-to-content).
      child: Focus(autofocus: true, skipTraversal: true, child: child),
    );
  }
}

/// Desktop shell frame with a skip-to-content link: keyboard users
/// tabbing from the top would otherwise walk every sidebar/rail
/// destination (staff see many) before reaching the page on every
/// navigation. The link is the first Tab stop, visible only while
/// focused, and moves focus to the first focusable element of the
/// page content. Phone layout needs none: content precedes the
/// bottom bar in traversal order there.
class _DesktopShellFrame extends StatefulWidget {
  const _DesktopShellFrame({required this.content, required this.builder});
  final Widget content;
  final Widget Function(Widget content) builder;

  @override
  State<_DesktopShellFrame> createState() => _DesktopShellFrameState();
}

class _DesktopShellFrameState extends State<_DesktopShellFrame> {
  // Plain Focus node, not a FocusScope: a scope would trap Tab
  // traversal inside the page and keyboard users could never tab
  // back out to the sidebar.
  final _contentNode = FocusNode(debugLabel: 'shell page content');
  final _anchorNode = FocusNode(debugLabel: 'shell keyboard anchor');

  @override
  void initState() {
    super.initState();
    // The page route's own focus scope otherwise holds initial
    // focus, so the first Tab walks page content before the shell
    // (and the skip link) is ever reached. Anchor focus in the
    // shell on mount: first Tab then lands on skip-to-content, and
    // Ctrl/Cmd+1..9 shortcuts work before any click.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _anchorNode.requestFocus();
    });
  }

  @override
  void dispose() {
    _contentNode.dispose();
    _anchorNode.dispose();
    super.dispose();
  }

  void _skipToContent() {
    // Focus the first traversable descendant of the page content in
    // reading order (topmost, then leftmost).
    final candidates =
        _contentNode.descendants
            .where(
              (node) =>
                  node is! FocusScopeNode &&
                  node.canRequestFocus &&
                  !node.skipTraversal,
            )
            .toList()
          ..sort((a, b) {
            final byTop = a.rect.top.compareTo(b.rect.top);
            return byTop != 0 ? byTop : a.rect.left.compareTo(b.rect.left);
          });
    if (candidates.isNotEmpty) {
      candidates.first.requestFocus();
    } else {
      _contentNode.requestFocus();
    }
  }

  @override
  Widget build(BuildContext context) {
    // Ordered policy with the skip link at order 0 makes it the
    // first Tab stop; everything else keeps reading order.
    return Focus(
      focusNode: _anchorNode,
      skipTraversal: true,
      child: FocusTraversalGroup(
        policy: OrderedTraversalPolicy(),
        child: Stack(
          children: [
            widget.builder(
              Focus(
                focusNode: _contentNode,
                skipTraversal: true,
                child: widget.content,
              ),
            ),
            Positioned(
              top: 8,
              left: 8,
              child: FocusTraversalOrder(
                order: const NumericFocusOrder(0),
                child: _SkipToContentLink(onActivate: _skipToContent),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The skip link itself: invisible and pointer-transparent until it
/// receives keyboard focus, then a solid button at the top-left.
class _SkipToContentLink extends StatefulWidget {
  const _SkipToContentLink({required this.onActivate});
  final VoidCallback onActivate;

  @override
  State<_SkipToContentLink> createState() => _SkipToContentLinkState();
}

class _SkipToContentLinkState extends State<_SkipToContentLink> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      ignoring: !_focused,
      child: AnimatedOpacity(
        opacity: _focused ? 1 : 0,
        duration: const Duration(milliseconds: 120),
        // canRequestFocus false: this wrapper only observes focus
        // for visibility; the button inside is the one Tab stop.
        child: Focus(
          canRequestFocus: false,
          skipTraversal: true,
          onFocusChange: (focused) => setState(() => _focused = focused),
          child: FilledButton.icon(
            onPressed: widget.onActivate,
            icon: const Icon(Icons.skip_next_outlined, size: 18),
            label: const Text('Skip to content'),
          ),
        ),
      ),
    );
  }
}

/// Hairline above the phone navigation bar so it separates from
/// scrolling content in both themes. The bar itself still owns the
/// gesture-bar bottom inset (the app frame does not reserve it).
class _NavBarFrame extends StatelessWidget {
  const _NavBarFrame({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
        ),
      ),
      child: child,
    );
  }
}
