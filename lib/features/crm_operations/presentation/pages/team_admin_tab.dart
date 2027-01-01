import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/crm_operations/domain/entities/operations.dart';
import 'package:leadtend_app/features/crm_operations/presentation/controllers/operations_controller.dart';
import 'package:leadtend_app/features/crm_operations/presentation/widgets/admin_form_dialog.dart';
import 'package:leadtend_app/features/crm_operations/presentation/widgets/role_editor_dialog.dart';
import 'package:leadtend_app/features/crm_operations/presentation/widgets/step_up_retry.dart';
import 'package:leadtend_app/features/crm_operations/presentation/widgets/team_member_add_dialog.dart';
import 'package:material_ui/material_ui.dart';

/// Team, invitations and roles administration (issue #12).
///
/// Sections render — and fetch — only with their exact backend
/// permission: members `team.view`, invitations `team.manage`,
/// roles `roles.view`; writes `team.manage` / `roles.manage`.
/// Read-only staff see no actions; customers never reach this tab.
class TeamAdminTab extends ConsumerWidget {
  const TeamAdminTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final capabilities = ref.watch(capabilitiesProvider);
    return RefreshIndicator(
      onRefresh: () async {
        if (capabilities.has(Perm.teamView)) ref.invalidate(teamProvider);
        if (capabilities.has(Perm.teamManage)) {
          ref.invalidate(invitationsProvider);
        }
        if (capabilities.has(Perm.rolesView)) ref.invalidate(rolesProvider);
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
        children: [
          PageBody(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (capabilities.has(Perm.teamView)) ...[
                  const _MembersSection(),
                  const SizedBox(height: 16),
                ],
                if (!capabilities.has(Perm.teamView) &&
                    capabilities.has(Perm.teamManage)) ...[
                  const _ManageActionsSection(),
                  const SizedBox(height: 16),
                ],
                if (capabilities.has(Perm.teamManage)) ...[
                  const _InvitationsSection(),
                  const SizedBox(height: 16),
                ],
                if (capabilities.has(Perm.rolesView)) const _RolesSection(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Add/invite actions for `team.manage` holders who lack
/// `team.view`: the members list (and its buttons) is not
/// rendered for them, but POST /team and invitations need only
/// `team.manage`, so the actions stay reachable here. Nothing
/// is fetched by this section.
class _ManageActionsSection extends ConsumerWidget {
  const _ManageActionsSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return SectionCard(
      title: 'Team management',
      subtitle: 'Add a member directly or send an invitation',
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          OutlinedButton.icon(
            key: const Key('team-add-member'),
            onPressed: () => _addTeamMemberAction(context, ref),
            icon: const Icon(Icons.person_add_alt_outlined),
            label: const Text('Add member'),
          ),
          FilledButton.icon(
            onPressed: () => _inviteTeamMemberAction(context, ref),
            icon: const Icon(Icons.person_add_outlined),
            label: const Text('Invite'),
          ),
        ],
      ),
    );
  }
}

Future<void> _addTeamMemberAction(BuildContext context, WidgetRef ref) async {
  final saved = await showTeamMemberAddDialog(context, ref);
  if (!saved || !context.mounted) return;
  ref.invalidate(teamProvider);
  showSnack(context, 'Team member added.');
}

Future<void> _inviteTeamMemberAction(
  BuildContext context,
  WidgetRef ref,
) async {
  final canPickRole = ref.read(capabilitiesProvider).has(Perm.rolesView);
  List<WorkspaceRole> roles = const [];
  if (canPickRole) {
    final result = await ref.read(operationsRepositoryProvider).roles();
    if (!context.mounted) return;
    final failure = result.failureOrNull;
    if (failure != null) {
      showSnack(context, failure.message);
      return;
    }
    roles = result.valueOrNull ?? const [];
  }
  if (!context.mounted) return;
  final email = TextEditingController();
  String? roleId;
  TeamInvitation? created;
  final saved = await showAdminFormDialog(
    context,
    title: 'Invite team member',
    submitLabel: 'Send invitation',
    onDispose: email.dispose,
    builder: () => StatefulBuilder(
      builder: (context, setDialogState) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: email,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            decoration: const InputDecoration(labelText: 'Email'),
          ),
          const SizedBox(height: 12),
          if (canPickRole)
            DropdownButtonFormField<String>(
              isExpanded: true,
              initialValue: roleId,
              decoration: const InputDecoration(labelText: 'Role'),
              items: [
                for (final role in roles)
                  DropdownMenuItem(
                    value: role.id,
                    child: Text(role.displayName),
                  ),
              ],
              onChanged: (value) => setDialogState(() => roleId = value),
            )
          else
            const Text(
              'The server assigns its default role for this invitation.',
            ),
          const SizedBox(height: 8),
          const Text(
            'The invitation link is emailed by the server; it is never '
            'shown in the app.',
          ),
        ],
      ),
    ),
    onSubmit: () async {
      if (!email.text.contains('@')) {
        return const ValidationFailure('Enter a valid email address.');
      }
      final result = await runWithStepUpRetry(
        context,
        ref,
        reason: 'Inviting a team member',
        action: () => ref
            .read(operationsRepositoryProvider)
            .invite(email: email.text, roleId: roleId),
      );
      created = result.valueOrNull;
      return result.failureOrNull;
    },
  );
  if (!saved || !context.mounted) return;
  ref.invalidate(invitationsProvider);
  final delivery = created?.emailDelivery;
  showSnack(context, switch (delivery) {
    'sent' => 'Invitation created and emailed.',
    'not_configured' =>
      'Invitation created, but email is not configured on the server.',
    'failed' => 'Invitation created, but the email failed to send.',
    _ => 'Invitation created.',
  });
}

class _MembersSection extends ConsumerWidget {
  const _MembersSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final capabilities = ref.watch(capabilitiesProvider);
    final canManage = capabilities.has(Perm.teamManage);
    // Legal evidence: the guard key is legal.consent.view, but
    // customers hold it own-scope only and the handler additionally
    // requires platform admin. Offer it only with workspace-wide
    // ('all') scope; the server still decides and its refusal is
    // shown verbatim. Nothing is fetched until the action is tapped.
    final canEvidence = capabilities.scopeOf(Perm.legalConsentView) == 'all';
    final team = ref.watch(teamProvider);
    return SectionCard(
      title: 'Team members',
      subtitle: canManage
          ? 'Invite people and assign workspace roles'
          : 'Workspace members and their roles (read-only)',
      trailing: canManage
          ? Wrap(
              spacing: 8,
              children: [
                OutlinedButton.icon(
                  key: const Key('team-add-member'),
                  onPressed: () => _addTeamMemberAction(context, ref),
                  icon: const Icon(Icons.person_add_alt_outlined),
                  label: const Text('Add member'),
                ),
                FilledButton.icon(
                  onPressed: () => _inviteTeamMemberAction(context, ref),
                  icon: const Icon(Icons.person_add_outlined),
                  label: const Text('Invite'),
                ),
              ],
            )
          : null,
      child: team.when(
        data: (records) {
          final members = records
              .map((r) => TeamMember(JsonRecord(r.fields)))
              .toList(growable: false);
          if (members.isEmpty) {
            return const EmptyState(
              icon: Icons.group_outlined,
              title: 'No team members',
              message: 'Workspace members will appear here.',
            );
          }
          return Column(
            children: [
              for (final member in members)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: CircleAvatar(
                    child: Text(Fmt.initials(member.displayName)),
                  ),
                  title: Text(member.displayName),
                  subtitle: Text(member.email ?? ''),
                  // Bounded so a long role name wraps inside its
                  // chip at large text instead of overflowing
                  // the row on a narrow phone.
                  trailing: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 180),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: StatusChip(
                            status: member.roleName ?? member.roleKey,
                          ),
                        ),
                        if (canManage || canEvidence)
                          PopupMenuButton<String>(
                            tooltip: 'Member actions',
                            onSelected: (action) {
                              if (action == 'role') {
                                _changeRole(context, ref, member);
                              } else if (action == 'remove') {
                                _remove(context, ref, member);
                              } else if (action == 'evidence') {
                                _evidence(context, ref, member);
                              }
                            },
                            itemBuilder: (context) => [
                              if (canManage && capabilities.has(Perm.rolesView))
                                const PopupMenuItem(
                                  value: 'role',
                                  child: Text('Change role'),
                                ),
                              if (canEvidence)
                                const PopupMenuItem(
                                  value: 'evidence',
                                  child: Text('Legal evidence'),
                                ),
                              if (canManage)
                                const PopupMenuItem(
                                  value: 'remove',
                                  child: Text('Remove from workspace'),
                                ),
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
            ],
          );
        },
        loading: () => const SkeletonList(shrinkWrap: true, rows: 3),
        error: (error, _) => ErrorState(
          failure: error is Failure ? error : UnknownFailure(error.toString()),
          onRetry: () => ref.invalidate(teamProvider),
        ),
      ),
    );
  }

  /// Fetches and shows one member's legal acceptance evidence.
  /// Platform-admin only server-side and every read is audited;
  /// the dialog says so before the fetch, and a server refusal is
  /// shown verbatim.
  Future<void> _evidence(
    BuildContext context,
    WidgetRef ref,
    TeamMember member,
  ) async {
    final confirmed = await confirmDialog(
      context,
      title: 'View legal evidence?',
      message:
          'This loads ${member.displayName}\'s legal acceptances, '
          'account events and marketing-consent events. Access is '
          'restricted to platform administrators and this read is '
          'recorded in the audit log.',
      confirmLabel: 'View evidence',
    );
    if (!confirmed || !context.mounted) return;
    final result = await ref
        .read(operationsRepositoryProvider)
        .userEvidence(member.userId);
    if (!context.mounted) return;
    final failure = result.failureOrNull;
    if (failure != null) {
      showSnack(context, failure.message);
      return;
    }
    final evidence = result.valueOrNull!;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Legal evidence · ${member.displayName}'),
        content: SizedBox(
          width: 560,
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _EvidenceGroup(
                  title: 'Legal acceptances',
                  rows: evidence.acceptances,
                  titleOf: (r) =>
                      '${r.fields.str('document_key') ?? 'Document'} '
                      'v${r.fields.str('document_version') ?? '?'}',
                  subtitleOf: (r) => [
                    if (r.fields.str('source') != null)
                      'Source ${r.fields.str('source')}',
                    if (r.fields.str('ip_address') != null)
                      'IP ${r.fields.str('ip_address')}',
                    Fmt.dateTime(r.fields.date('accepted_at')),
                  ].join(' · '),
                ),
                _EvidenceGroup(
                  title: 'Account events',
                  rows: evidence.events,
                  titleOf: (r) =>
                      Fmt.humanize(r.fields.str('event_type') ?? 'Event'),
                  subtitleOf: (r) => [
                    if (r.fields.str('source') != null)
                      'Source ${r.fields.str('source')}',
                    if (r.fields.str('ip_address') != null)
                      'IP ${r.fields.str('ip_address')}',
                    Fmt.dateTime(r.fields.date('created_at')),
                  ].join(' · '),
                ),
                _EvidenceGroup(
                  title: 'Marketing consent events',
                  rows: evidence.marketingEvents,
                  titleOf: (r) =>
                      Fmt.humanize(r.fields.str('action') ?? 'Action'),
                  subtitleOf: (r) => [
                    if (r.fields.str('source') != null)
                      'Source ${r.fields.str('source')}',
                    if (r.fields.str('ip_address') != null)
                      'IP ${r.fields.str('ip_address')}',
                    Fmt.dateTime(r.fields.date('created_at')),
                  ].join(' · '),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Future<void> _changeRole(
    BuildContext context,
    WidgetRef ref,
    TeamMember member,
  ) async {
    final result = await ref.read(operationsRepositoryProvider).roles();
    if (!context.mounted) return;
    final failure = result.failureOrNull;
    if (failure != null) {
      showSnack(context, failure.message);
      return;
    }
    final roles = result.valueOrNull ?? const <WorkspaceRole>[];
    String? roleId = member.roleId;
    final saved = await showAdminFormDialog(
      context,
      title: 'Change role',
      submitLabel: 'Change role',
      builder: () => StatefulBuilder(
        builder: (context, setDialogState) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '${member.displayName} currently holds '
              '${member.roleName ?? member.roleKey ?? 'no role'}. '
              'Changing the role takes effect immediately and is '
              'recorded in the audit log.',
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              isExpanded: true,
              initialValue: roles.any((r) => r.id == roleId) ? roleId : null,
              decoration: const InputDecoration(labelText: 'New role'),
              items: [
                for (final role in roles)
                  DropdownMenuItem(
                    value: role.id,
                    child: Text(role.displayName),
                  ),
              ],
              onChanged: (value) => setDialogState(() => roleId = value),
            ),
          ],
        ),
      ),
      onSubmit: () async {
        if (roleId == null) {
          return const ValidationFailure('Choose a role.');
        }
        if (roleId == member.roleId) {
          return const ValidationFailure('That is already their role.');
        }
        final result = await runWithStepUpRetry(
          context,
          ref,
          reason: 'Changing a member role',
          action: () => ref
              .read(operationsRepositoryProvider)
              .changeMemberRole(member.userId, roleId: roleId!),
        );
        return result.failureOrNull;
      },
    );
    if (!saved || !context.mounted) return;
    ref.invalidate(teamProvider);
    ref.invalidate(rolesProvider);
    showSnack(context, 'Role updated.');
  }

  Future<void> _remove(
    BuildContext context,
    WidgetRef ref,
    TeamMember member,
  ) async {
    final confirmed = await confirmDialog(
      context,
      title: 'Remove team member?',
      message:
          '${member.displayName} (${member.email ?? ''}) will lose '
          'access to this workspace immediately. The server refuses '
          'removing the last owner. This is recorded in the audit log.',
      confirmLabel: 'Remove',
      destructive: true,
    );
    if (!confirmed || !context.mounted) return;
    final result = await runWithStepUpRetry(
      context,
      ref,
      reason: 'Removing a team member',
      action: () =>
          ref.read(operationsRepositoryProvider).removeMember(member.userId),
    );
    if (!context.mounted) return;
    result.fold((_) {
      ref.invalidate(teamProvider);
      ref.invalidate(rolesProvider);
      showSnack(context, 'Member removed.');
    }, (failure) => showSnack(context, failure.message));
  }
}

class _InvitationsSection extends ConsumerWidget {
  const _InvitationsSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final invitations = ref.watch(invitationsProvider);
    return SectionCard(
      title: 'Invitations',
      subtitle: 'Pending and past workspace invitations',
      child: invitations.when(
        data: (items) {
          if (items.isEmpty) {
            return const EmptyState(
              icon: Icons.mail_outline,
              title: 'No invitations',
              message: 'Invitations you send will appear here.',
            );
          }
          return Column(
            children: [
              for (final invitation in items)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.mail_outline),
                  title: Text(invitation.email),
                  subtitle: Text(
                    '${invitation.roleName ?? invitation.roleKey ?? ''}'
                    '${invitation.expiresAt == null ? '' : ' · expires ${Fmt.date(invitation.expiresAt)}'}',
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      StatusChip(status: invitation.status),
                      if (invitation.isPending)
                        IconButton(
                          tooltip: 'Revoke invitation',
                          icon: const Icon(Icons.cancel_outlined),
                          onPressed: () => _revoke(context, ref, invitation),
                        ),
                    ],
                  ),
                ),
            ],
          );
        },
        loading: () => const SkeletonList(shrinkWrap: true, rows: 2),
        error: (error, _) => ErrorState(
          failure: error is Failure ? error : UnknownFailure(error.toString()),
          onRetry: () => ref.invalidate(invitationsProvider),
        ),
      ),
    );
  }

  Future<void> _revoke(
    BuildContext context,
    WidgetRef ref,
    TeamInvitation invitation,
  ) async {
    final confirmed = await confirmDialog(
      context,
      title: 'Revoke invitation?',
      message:
          'The invitation for ${invitation.email} will stop working '
          'immediately.',
      confirmLabel: 'Revoke',
      destructive: true,
    );
    if (!confirmed || !context.mounted) return;
    final result = await runWithStepUpRetry(
      context,
      ref,
      reason: 'Revoking an invitation',
      action: () => ref
          .read(operationsRepositoryProvider)
          .revokeInvitation(invitation.id),
    );
    if (!context.mounted) return;
    result.fold((_) {
      ref.invalidate(invitationsProvider);
      showSnack(context, 'Invitation revoked.');
    }, (failure) => showSnack(context, failure.message));
  }
}

class _RolesSection extends ConsumerWidget {
  const _RolesSection();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final capabilities = ref.watch(capabilitiesProvider);
    final canManage = capabilities.has(Perm.rolesManage);
    final roles = ref.watch(rolesProvider);
    return SectionCard(
      title: 'Roles',
      subtitle: canManage
          ? 'System roles are fixed; custom roles are yours to edit'
          : 'Workspace roles and their permissions (read-only)',
      trailing: canManage
          ? FilledButton.icon(
              onPressed: () async {
                final saved = await showRoleEditorDialog(context, ref);
                if (saved && context.mounted) {
                  ref.invalidate(rolesProvider);
                  showSnack(context, 'Role created.');
                }
              },
              icon: const Icon(Icons.add),
              label: const Text('New role'),
            )
          : null,
      child: roles.when(
        data: (items) {
          if (items.isEmpty) {
            return const EmptyState(
              icon: Icons.admin_panel_settings_outlined,
              title: 'No roles',
              message: 'Workspace roles will appear here.',
            );
          }
          return Column(
            children: [
              for (final role in items)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    role.isSystem ? Icons.lock_outline : Icons.badge_outlined,
                  ),
                  title: Text(role.displayName),
                  subtitle: Text(
                    '${role.roleKey} · ${role.memberCount} '
                    '${role.memberCount == 1 ? 'member' : 'members'} · '
                    '${role.permissions.length} permissions'
                    '${role.description == null ? '' : '\n${role.description}'}',
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      StatusChip(status: role.isSystem ? 'system' : 'custom'),
                      if (canManage && !role.isSystem)
                        PopupMenuButton<String>(
                          tooltip: 'Role actions',
                          onSelected: (action) {
                            if (action == 'edit') {
                              _edit(context, ref, role);
                            } else if (action == 'delete') {
                              _delete(context, ref, role);
                            }
                          },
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
                ),
            ],
          );
        },
        loading: () => const SkeletonList(shrinkWrap: true, rows: 3),
        error: (error, _) => ErrorState(
          failure: error is Failure ? error : UnknownFailure(error.toString()),
          onRetry: () => ref.invalidate(rolesProvider),
        ),
      ),
    );
  }

  Future<void> _edit(
    BuildContext context,
    WidgetRef ref,
    WorkspaceRole role,
  ) async {
    final saved = await showRoleEditorDialog(context, ref, existing: role);
    if (!saved || !context.mounted) return;
    ref.invalidate(rolesProvider);
    showSnack(context, 'Role updated.');
  }

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    WorkspaceRole role,
  ) async {
    final confirmed = await confirmDialog(
      context,
      title: 'Delete role?',
      message:
          'Custom role "${role.displayName}" will be deleted. '
          '${role.memberCount} '
          '${role.memberCount == 1 ? 'member holds' : 'members hold'} '
          'it today; the server decides whether deletion is allowed.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!confirmed || !context.mounted) return;
    final result = await runWithStepUpRetry(
      context,
      ref,
      reason: 'Deleting a role',
      action: () => ref.read(operationsRepositoryProvider).deleteRole(role.id),
    );
    if (!context.mounted) return;
    result.fold((_) {
      ref.invalidate(rolesProvider);
      showSnack(context, 'Role deleted.');
    }, (failure) => showSnack(context, failure.message));
  }
}

/// One verbatim evidence group with an honest empty state.
class _EvidenceGroup extends StatelessWidget {
  const _EvidenceGroup({
    required this.title,
    required this.rows,
    required this.titleOf,
    required this.subtitleOf,
  });
  final String title;
  final List<JsonRecord> rows;
  final String Function(JsonRecord) titleOf;
  final String Function(JsonRecord) subtitleOf;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '$title (${rows.length})',
            style: Theme.of(context).textTheme.titleSmall,
          ),
          const SizedBox(height: 4),
          if (rows.isEmpty)
            const Text('None recorded.')
          else
            for (final row in rows)
              ListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: Text(titleOf(row)),
                subtitle: Text(subtitleOf(row)),
              ),
        ],
      ),
    );
  }
}
