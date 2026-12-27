import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/auth/presentation/controllers/auth_controller.dart';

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
/// staff see exactly what their role allows.
List<ShellDestination> destinationsFor(Capabilities capabilities) {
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
    if (capabilities.has(Perm.analyticsView))
      const ShellDestination(
        path: '/crm/analytics',
        label: 'Analytics',
        icon: Icons.analytics_outlined,
        selectedIcon: Icons.analytics,
        section: 'CRM',
      ),
    if (capabilities.hasAny(const [
      Perm.approvalsView,
      Perm.tasksView,
      Perm.teamView,
      Perm.auditLogsView,
      Perm.aiEngineView,
    ]))
      const ShellDestination(
        path: '/crm/operations',
        label: 'Operations',
        icon: Icons.admin_panel_settings_outlined,
        selectedIcon: Icons.admin_panel_settings,
        section: 'CRM',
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
    final destinations = destinationsFor(capabilities);
    final location = GoRouterState.of(context).matchedLocation;
    final selected = _selectedIndex(destinations, location);
    final width = MediaQuery.sizeOf(context).width;
    final wide = width >= 900;
    final rail = width >= 640 && !wide;

    if (wide) {
      return Scaffold(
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
            ),
            const VerticalDivider(width: 1),
            Expanded(child: child),
          ],
        ),
      );
    }
    if (rail) {
      return Scaffold(
        body: Row(
          children: [
            NavigationRail(
              selectedIndex: selected,
              onDestinationSelected: (i) => context.go(destinations[i].path),
              labelType: NavigationRailLabelType.all,
              leading: const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: LtLogo(height: 30),
              ),
              destinations: [
                for (final destination in destinations)
                  NavigationRailDestination(
                    icon: Icon(destination.icon),
                    selectedIcon: Icon(destination.selectedIcon),
                    label: Text(destination.label),
                  ),
              ],
            ),
            const VerticalDivider(width: 1),
            Expanded(child: child),
          ],
        ),
      );
    }
    // Phone: primary destinations + More sheet for the rest.
    final primary = destinations.take(4).toList();
    final primarySelected = selected < primary.length ? selected : 4;
    return Scaffold(
      body: child,
      bottomNavigationBar: NavigationBar(
        selectedIndex: primarySelected,
        onDestinationSelected: (index) {
          if (index < primary.length) {
            context.go(primary[index].path);
          } else {
            _showMore(context, destinations, selected);
          }
        },
        destinations: [
          for (final destination in primary)
            NavigationDestination(
              icon: Icon(destination.icon),
              selectedIcon: Icon(destination.selectedIcon),
              label: destination.label,
            ),
          const NavigationDestination(
            icon: Icon(Icons.more_horiz_outlined),
            selectedIcon: Icon(Icons.more_horiz),
            label: 'More',
          ),
        ],
      ),
    );
  }

  void _showMore(
    BuildContext context,
    List<ShellDestination> destinations,
    int selected,
  ) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            for (var i = 0; i < destinations.length; i++)
              ListTile(
                leading: Icon(
                  i == selected
                      ? destinations[i].selectedIcon
                      : destinations[i].icon,
                ),
                title: Text(destinations[i].label),
                selected: i == selected,
                onTap: () {
                  Navigator.of(sheetContext).pop();
                  context.go(destinations[i].path);
                },
              ),
          ],
        ),
      ),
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
  });
  final List<ShellDestination> destinations;
  final int selected;
  final String userName;
  final String roleName;
  final ValueChanged<int> onSelect;
  final VoidCallback onSignOut;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    String? lastSection;
    return Container(
      width: 264,
      color: theme.colorScheme.surface,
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
                    if (destinations[i].section != lastSection) ...[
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
                      Builder(
                        builder: (_) {
                          lastSection = destinations[i].section;
                          return const SizedBox.shrink();
                        },
                      ),
                    ],
                    ListTile(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      selected: i == selected,
                      selectedTileColor:
                          theme.colorScheme.primary.withValues(alpha: 0.14),
                      leading: Icon(
                        i == selected
                            ? destinations[i].selectedIcon
                            : destinations[i].icon,
                      ),
                      title: Text(destinations[i].label),
                      onTap: () => onSelect(i),
                    ),
                  ],
                ],
              ),
            ),
            const Divider(height: 1),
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
        message: 'Your role does not include the "$permission" permission. '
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
    return const Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            LtLogo(height: 56),
            SizedBox(height: 24),
            CircularProgressIndicator(),
          ],
        ),
      ),
    );
  }
}
