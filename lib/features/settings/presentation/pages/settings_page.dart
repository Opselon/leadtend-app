import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/config/app_config.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/settings/domain/entities/app_settings.dart';
import 'package:leadtend_app/features/settings/presentation/controllers/settings_controller.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

final _sessionsProvider = FutureProvider.autoDispose<List<UserSessionInfo>>((
  ref,
) async {
  final result = await ref.watch(authRepositoryProvider).sessions();
  final sessions = result.valueOrNull;
  if (sessions == null) throw result.failureOrNull!;
  return sessions;
});

final _workspacesProvider = FutureProvider.autoDispose<List<Workspace>>((
  ref,
) async {
  final result = await ref.watch(authRepositoryProvider).workspaces();
  final workspaces = result.valueOrNull;
  if (workspaces == null) throw result.failureOrNull!;
  return workspaces;
});

class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsControllerProvider);
    final session = ref.watch(sessionProvider);
    return ListView(
      padding: const EdgeInsets.only(bottom: 28),
      children: [
        const PageHeader(
          eyebrow: 'Account',
          title: 'Settings',
          subtitle: 'Appearance, security and about',
        ),
        PageBody(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (session != null) ...[
                  SectionCard(
                    title: session.user.displayName,
                    subtitle: session.user.email,
                    trailing: StatusChip(status: session.roleName),
                    child: DetailRows(
                      rows: [
                        ('Workspace', session.workspace.name),
                        ('Role', session.roleName),
                        (
                          'Permissions',
                          '${session.capabilities.permissions.length} granted',
                        ),
                        (
                          'Email verified',
                          session.user.emailVerified ? 'Yes' : 'No',
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  _WorkspaceSwitcher(
                    current: session.workspace,
                    canCreate: session.capabilities.has(Perm.workspaceCreate),
                  ),
                  const SizedBox(height: 16),
                ],
                SectionCard(
                  title: 'Appearance',
                  icon: Icons.palette_outlined,
                  child: SegmentedButton<AppThemeMode>(
                    segments: const [
                      ButtonSegment(
                        value: AppThemeMode.dark,
                        icon: Icon(Icons.dark_mode_outlined),
                        label: Text('Dark'),
                      ),
                      ButtonSegment(
                        value: AppThemeMode.light,
                        icon: Icon(Icons.light_mode_outlined),
                        label: Text('Light'),
                      ),
                      ButtonSegment(
                        value: AppThemeMode.system,
                        icon: Icon(Icons.brightness_auto_outlined),
                        label: Text('System'),
                      ),
                    ],
                    selected: {settings.themeMode},
                    onSelectionChanged: (selection) => ref
                        .read(settingsControllerProvider.notifier)
                        .setThemeMode(selection.first),
                  ),
                ),
                const SizedBox(height: 16),
                SectionCard(
                  title: 'Security',
                  icon: Icons.shield_outlined,
                  child: Column(
                    children: [
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Biometric app lock'),
                        subtitle: const Text(
                          'Require fingerprint, face or device PIN when '
                          'the app resumes.',
                        ),
                        value: settings.biometricLockEnabled,
                        onChanged: (enabled) =>
                            _setBiometric(context, ref, enabled),
                      ),
                      const Divider(),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const IconChip(
                          icon: Icons.password_outlined,
                          size: 38,
                        ),
                        title: const Text('Change password'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => _changePassword(context, ref),
                      ),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const IconChip(
                          icon: Icons.devices_outlined,
                          size: 38,
                        ),
                        title: const Text('Active sessions'),
                        subtitle: const Text(
                          'Review and revoke signed-in sessions',
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => _showSessions(context, ref),
                      ),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const IconChip(
                          icon: Icons.logout_outlined,
                          size: 38,
                        ),
                        title: const Text('Sign out everywhere'),
                        subtitle: const Text(
                          'Revoke every session on all devices',
                        ),
                        onTap: () async {
                          final confirmed = await confirmDialog(
                            context,
                            title: 'Sign out everywhere?',
                            message: 'Every LeadTend session will be revoked.',
                            confirmLabel: 'Sign out everywhere',
                            destructive: true,
                          );
                          if (!confirmed || !context.mounted) return;
                          await ref.read(authRepositoryProvider).logoutAll();
                          ref
                              .read(authControllerProvider.notifier)
                              .signedOutLocally();
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                SectionCard(
                  title: 'Accessibility',
                  icon: Icons.accessibility_new_outlined,
                  subtitle: 'Text size applies across the whole app',
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: SegmentedButton<double>(
                      segments: const [
                        ButtonSegment(value: 0.9, label: Text('Small')),
                        ButtonSegment(value: 1.0, label: Text('Default')),
                        ButtonSegment(value: 1.15, label: Text('Large')),
                        ButtonSegment(value: 1.3, label: Text('XL')),
                      ],
                      selected: {settings.textScale},
                      onSelectionChanged: (selection) => ref
                          .read(settingsControllerProvider.notifier)
                          .setTextScale(selection.first),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                SectionCard(
                  title: 'Notifications',
                  icon: Icons.notifications_outlined,
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const IconChip(
                      icon: Icons.notifications_outlined,
                      size: 38,
                    ),
                    title: const Text('Activity updates'),
                    subtitle: const Text(
                      'Order, invoice and booking updates appear in '
                      'Activity after sign-in. Push notifications are '
                      'not enabled yet — we will ask before turning '
                      'them on.',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => context.go('/updates'),
                  ),
                ),
                const SizedBox(height: 16),
                SectionCard(
                  title: 'About LeadTend',
                  icon: Icons.info_outline,
                  child: Column(
                    children: [
                      const Align(
                        alignment: Alignment.centerLeft,
                        child: LtLogo(height: 38),
                      ),
                      const SizedBox(height: 12),
                      const DetailRows(
                        rows: [
                          ('Version', AppConfig.appVersion),
                          ('API', AppConfig.apiBaseUrl),
                          ('License', 'Apache-2.0 (open source)'),
                        ],
                      ),
                      const SizedBox(height: 8),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const IconChip(
                          icon: Icons.waving_hand_outlined,
                          size: 38,
                        ),
                        title: const Text('Welcome tour'),
                        subtitle: const Text(
                          'See the first-run introduction again',
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => context.push('/welcome'),
                      ),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const IconChip(
                          icon: Icons.code_outlined,
                          size: 38,
                        ),
                        title: const Text('Source code on GitHub'),
                        subtitle: const Text(AppConfig.repositoryUrl),
                        trailing: const Icon(Icons.open_in_new),
                        onTap: () => launchUrl(
                          Uri.parse(AppConfig.repositoryUrl),
                          mode: LaunchMode.externalApplication,
                        ),
                      ),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const IconChip(
                          icon: Icons.language_outlined,
                          size: 38,
                        ),
                        title: const Text('LeadTend website'),
                        subtitle: const Text(AppConfig.websiteUrl),
                        trailing: const Icon(Icons.open_in_new),
                        onTap: () => launchUrl(
                          Uri.parse(AppConfig.websiteUrl),
                          mode: LaunchMode.externalApplication,
                        ),
                      ),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const IconChip(
                          icon: Icons.description_outlined,
                          size: 38,
                        ),
                        title: const Text('Open-source licenses'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => showLicensePage(
                          context: context,
                          applicationName: AppConfig.appName,
                          applicationVersion: AppConfig.appVersion,
                        ),
                      ),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const IconChip(
                          icon: Icons.support_agent_outlined,
                          size: 38,
                        ),
                        title: const Text('Support & legal'),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => context.go('/support'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: () async {
                    final confirmed = await confirmDialog(
                      context,
                      title: 'Sign out?',
                      message: 'You can sign in again at any time.',
                      confirmLabel: 'Sign out',
                    );
                    if (!confirmed) return;
                    await ref.read(authControllerProvider.notifier).logout();
                  },
                  icon: const Icon(Icons.logout_outlined),
                  label: const Text('Sign out'),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _setBiometric(
    BuildContext context,
    WidgetRef ref,
    bool enabled,
  ) async {
    if (enabled) {
      final gate = ref.read(biometricGateProvider);
      final supported = await gate.isSupported();
      if (!supported) {
        if (context.mounted) {
          showSnack(
            context,
            'Biometric or device PIN lock is not available on this device.',
          );
        }
        return;
      }
      final ok = await gate.authenticate(
        'Confirm to enable biometric app lock',
      );
      if (!ok) return;
    }
    await ref
        .read(settingsControllerProvider.notifier)
        .setBiometricLock(enabled);
  }

  Future<void> _changePassword(BuildContext context, WidgetRef ref) async {
    final current = TextEditingController();
    final next = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Change password'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: current,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'Current password',
                hintText: 'Leave empty for Google-only accounts',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: next,
              obscureText: true,
              autofillHints: const [AutofillHints.newPassword],
              decoration: const InputDecoration(
                labelText: 'New password (at least 8 characters)',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          const SizedBox(width: 12),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Update'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) {
      current.dispose();
      next.dispose();
      return;
    }
    final result = await ref
        .read(authRepositoryProvider)
        .changePassword(currentPassword: current.text, newPassword: next.text);
    current.dispose();
    next.dispose();
    if (!context.mounted) return;
    result.fold(
      (_) =>
          showSnack(context, 'Password updated. Other sessions were revoked.'),
      (failure) => showSnack(context, failure.message),
    );
  }

  Future<void> _showSessions(BuildContext context, WidgetRef ref) async {
    await showDialog<void>(
      context: context,
      builder: (context) => Consumer(
        builder: (context, ref, _) {
          final sessions = ref.watch(_sessionsProvider);
          return AlertDialog(
            title: const Text('Active sessions'),
            content: SizedBox(
              width: 560,
              child: sessions.when(
                data: (items) => items.isEmpty
                    ? const Text('No active sessions.')
                    : SingleChildScrollView(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (final item in items)
                              ListTile(
                                leading: Icon(
                                  item.current
                                      ? Icons.smartphone_outlined
                                      : Icons.devices_outlined,
                                ),
                                title: Text(
                                  item.current
                                      ? 'This device'
                                      : item.workspaceName,
                                ),
                                subtitle: Text(
                                  'Started ${Fmt.dateTime(item.createdAt)} · '
                                  'Expires ${Fmt.dateTime(item.expiresAt)}'
                                  '${item.userAgent == null ? '' : '\n${item.userAgent}'}',
                                ),
                                trailing: item.current
                                    ? const StatusChip(status: 'Current')
                                    : IconButton(
                                        tooltip: 'Revoke session',
                                        icon: const Icon(Icons.delete_outline),
                                        onPressed: () async {
                                          await ref
                                              .read(authRepositoryProvider)
                                              .revokeSession(item.id);
                                          ref.invalidate(_sessionsProvider);
                                        },
                                      ),
                              ),
                          ],
                        ),
                      ),
                loading: () => const LoadingState(),
                error: (error, _) => ErrorState(
                  failure: error is Failure
                      ? error
                      : UnknownFailure(error.toString()),
                  onRetry: () => ref.invalidate(_sessionsProvider),
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Close'),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _WorkspaceSwitcher extends ConsumerWidget {
  const _WorkspaceSwitcher({required this.current, required this.canCreate});
  final Workspace current;

  /// Exact backend key `workspace.create` (wave 71). Customers are
  /// denied it server-side and never see the create control; with a
  /// single workspace they see no section at all, as before.
  final bool canCreate;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final workspaces = ref.watch(_workspacesProvider);
    return workspaces.when(
      data: (items) {
        if (items.length <= 1 && !canCreate) {
          return const SizedBox.shrink();
        }
        final currentListed = items.any((w) => w.id == current.id);
        return SectionCard(
          title: 'Workspace',
          subtitle: canCreate
              ? 'Switch the active workspace or create a new one'
              : 'Switch the active workspace',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (items.length > 1)
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  initialValue: currentListed ? current.id : null,
                  decoration: const InputDecoration(
                    labelText: 'Active workspace',
                  ),
                  items: [
                    for (final workspace in items)
                      DropdownMenuItem(
                        value: workspace.id,
                        child: Text(workspace.name),
                      ),
                  ],
                  onChanged: (id) async {
                    if (id == null || id == current.id) return;
                    final failure = await ref
                        .read(authControllerProvider.notifier)
                        .switchWorkspace(id);
                    if (!context.mounted) return;
                    if (failure != null) showSnack(context, failure.message);
                  },
                )
              else if (items.length == 1)
                DetailRows(
                  rows: [
                    ('Active workspace', items.single.name),
                    ('Slug', items.single.slug),
                  ],
                )
              else
                const Text('No workspaces were returned for this account.'),
              if (canCreate) ...[
                const SizedBox(height: 12),
                Align(
                  alignment: Alignment.centerLeft,
                  child: OutlinedButton.icon(
                    onPressed: () => _create(context, ref),
                    icon: const Icon(Icons.add_business_outlined),
                    label: const Text('Create workspace'),
                  ),
                ),
              ],
            ],
          ),
        );
      },
      loading: () => canCreate
          ? const SectionCard(
              title: 'Workspace',
              child: LoadingState(label: 'Loading workspaces…'),
            )
          : const SizedBox.shrink(),
      error: (error, _) => canCreate
          ? SectionCard(
              title: 'Workspace',
              child: ErrorState(
                failure: error is Failure
                    ? error
                    : UnknownFailure(error.toString()),
                onRetry: () => ref.invalidate(_workspacesProvider),
              ),
            )
          : const SizedBox.shrink(),
    );
  }

  Future<void> _create(BuildContext context, WidgetRef ref) async {
    final created = await showDialog<Workspace>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const _CreateWorkspaceDialog(),
    );
    if (created == null || !context.mounted) return;
    // Refresh only after the server confirmed creation.
    ref.invalidate(_workspacesProvider);
    final switchNow = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Workspace created'),
        content: Text(
          'You are the owner of "${created.name}" (${created.slug}). '
          'Switch to it now, or stay in "${current.name}" and switch '
          'later from this list.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Stay'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Switch now'),
          ),
        ],
      ),
    );
    if (switchNow != true || !context.mounted) return;
    final failure = await ref
        .read(authControllerProvider.notifier)
        .switchWorkspace(created.id);
    if (!context.mounted) return;
    showSnack(context, failure?.message ?? 'Switched to "${created.name}"');
  }
}

/// Create-workspace form (POST /api/v1/workspaces). Name is
/// required (1–120 characters server-side); slug is optional and
/// derived from the name by the server when blank. Server refusals
/// (for example a taken slug, 409) show verbatim and the dialog
/// stays open so the slug can be fixed.
class _CreateWorkspaceDialog extends ConsumerStatefulWidget {
  const _CreateWorkspaceDialog();

  @override
  ConsumerState<_CreateWorkspaceDialog> createState() =>
      _CreateWorkspaceDialogState();
}

class _CreateWorkspaceDialogState
    extends ConsumerState<_CreateWorkspaceDialog> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _slug = TextEditingController();
  bool _busy = false;
  String? _error;

  static final _slugPattern = RegExp(r'^[a-z0-9][a-z0-9-]{0,62}[a-z0-9]$');

  @override
  void dispose() {
    _name.dispose();
    _slug.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || !(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final slug = _slug.text.trim();
    final result = await ref
        .read(authControllerProvider.notifier)
        .createWorkspace(
          name: _name.text.trim(),
          slug: slug.isEmpty ? null : slug,
        );
    if (!mounted) return;
    result.fold(
      (workspace) => Navigator.of(context).pop(workspace),
      (failure) => setState(() {
        _busy = false;
        _error = failure.message;
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // barrierDismissible:false only blocks outside taps; system
    // Back must not pop the dialog while the POST is pending, or
    // a successful creation would be discarded by the caller
    // (no list refresh, no switch prompt). Codex P2, wave 71.
    return PopScope(
      canPop: !_busy,
      child: AlertDialog(
        title: const Text('Create workspace'),
        content: SizedBox(
          width: 420,
          child: Form(
            key: _formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'You become the owner of the new workspace. It starts '
                    'empty; your current workspace is unchanged.',
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _name,
                    autofocus: true,
                    enabled: !_busy,
                    maxLength: 120,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: 'Workspace name',
                      hintText: 'Acme Dental',
                    ),
                    validator: (value) {
                      final name = value?.trim() ?? '';
                      if (name.isEmpty) return 'Enter a workspace name';
                      if (name.length > 120) {
                        return 'Name must be 1-120 characters';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _slug,
                    enabled: !_busy,
                    autocorrect: false,
                    enableSuggestions: false,
                    textInputAction: TextInputAction.done,
                    onFieldSubmitted: (_) => _submit(),
                    decoration: const InputDecoration(
                      labelText: 'Slug (optional)',
                      hintText: 'acme-dental',
                      helperText:
                          'Leave blank to derive it from the name. '
                          '2-64 lowercase letters, digits and dashes.',
                      helperMaxLines: 2,
                    ),
                    validator: (value) {
                      final slug = value?.trim() ?? '';
                      if (slug.isEmpty) return null;
                      if (!_slugPattern.hasMatch(slug)) {
                        return 'Slug must be 2-64 characters of lowercase '
                            'letters, digits and dashes';
                      }
                      return null;
                    },
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      _error!,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.error,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: _busy ? null : () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: _busy ? null : _submit,
            child: _busy
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Create workspace'),
          ),
        ],
      ),
    );
  }
}
