import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/crm_completeness/crm_completeness.dart';
import 'package:leadtend_app/features/crm_directory/domain/entities/directory.dart';
import 'package:leadtend_app/features/crm_directory/presentation/controllers/directory_controller.dart';
import 'package:leadtend_app/features/crm_directory/presentation/widgets/contact_points_section.dart';
import 'package:leadtend_app/features/crm_directory/presentation/widgets/directory_dialogs.dart';
import 'package:material_ui/material_ui.dart';

class ContactDetailPage extends ConsumerWidget {
  const ContactDetailPage({super.key, required this.contactId});
  final String contactId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final caps = ref.watch(capabilitiesProvider);
    final async = ref.watch(contactDetailProvider(contactId));
    return PageBody(
      child: async.when(
        loading: () => const LoadingState(label: 'Loading contact…'),
        error: (error, _) => ErrorState(
          failure: asFailure(error),
          onRetry: () => ref.invalidate(contactDetailProvider(contactId)),
        ),
        data: (contact) => ListView(
          padding: const EdgeInsets.only(bottom: 32),
          children: [
            PageHeader(
              title: contact.fullName,
              subtitle: contact.jobTitle,
              actions: [
                IconButton(
                  tooltip: 'Back to directory',
                  icon: const Icon(Icons.arrow_back),
                  onPressed: () => context.go('/crm/directory'),
                ),
                if (caps.has(Perm.contactsUpdate))
                  IconButton(
                    tooltip: 'Edit contact',
                    icon: const Icon(Icons.edit_outlined),
                    onPressed: () => _edit(context, ref, caps, contact),
                  ),
                if (caps.has(Perm.contactsDelete))
                  IconButton(
                    tooltip: 'Delete contact',
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => _delete(context, ref, contact),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SectionCard(
                    title: 'Details',
                    child: DetailRows(
                      rows: [
                        ('Account', contact.accountName),
                        ('Job title', contact.jobTitle),
                        ('Notes', contact.notes),
                        ('Created', Fmt.date(contact.createdAt)),
                        ('Updated', Fmt.date(contact.updatedAt)),
                      ],
                    ),
                  ),
                  if (caps.has(Perm.contactsUpdate)) ...[
                    const SizedBox(height: 16),
                    _DecisionMakerSection(contact: contact),
                  ],
                  const SizedBox(height: 16),
                  ContactPointsSection(
                    target: DirectoryTarget.contact,
                    ownerId: contact.id,
                  ),
                  CustomFieldValuesSection(
                    entityType: 'contact',
                    entityId: contact.id,
                  ),
                  CrmTimelineSection(
                    entityType: 'contact',
                    entityId: contact.id,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _edit(
    BuildContext context,
    WidgetRef ref,
    Capabilities caps,
    DirectoryContact contact,
  ) async {
    var accounts = const <DirectoryAccount>[];
    if (caps.has(Perm.accountsView)) {
      try {
        accounts = (await ref.read(accountsProvider.future)).items;
      } catch (_) {
        accounts = const [];
      }
    }
    if (!context.mounted) return;
    final saved = await showContactForm(
      context,
      existing: contact,
      accounts: accounts,
      onSubmit: (draft) async {
        final result = await ref
            .read(directoryRepositoryProvider)
            .updateContact(contact.id, draft);
        return result.failureOrNull;
      },
    );
    if (saved) {
      ref.invalidate(contactDetailProvider(contact.id));
      ref.invalidate(contactsProvider);
    }
  }

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    DirectoryContact contact,
  ) async {
    final confirmed = await confirmDialog(
      context,
      title: 'Delete contact?',
      message: '${contact.fullName} will be removed from the directory.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!confirmed || !context.mounted) return;
    final result = await ref
        .read(directoryRepositoryProvider)
        .deleteContact(contact.id);
    if (!context.mounted) return;
    result.fold((_) {
      ref.invalidate(contactsProvider);
      context.go('/crm/directory');
    }, (failure) => showSnack(context, failure.message));
  }
}

class AccountDetailPage extends ConsumerWidget {
  const AccountDetailPage({super.key, required this.accountId});
  final String accountId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final caps = ref.watch(capabilitiesProvider);
    final async = ref.watch(accountDetailProvider(accountId));
    return PageBody(
      child: async.when(
        loading: () => const LoadingState(label: 'Loading account…'),
        error: (error, _) => ErrorState(
          failure: asFailure(error),
          onRetry: () => ref.invalidate(accountDetailProvider(accountId)),
        ),
        data: (account) => ListView(
          padding: const EdgeInsets.only(bottom: 32),
          children: [
            PageHeader(
              title: account.name,
              subtitle: account.industry,
              actions: [
                IconButton(
                  tooltip: 'Back to directory',
                  icon: const Icon(Icons.arrow_back),
                  onPressed: () => context.go('/crm/directory'),
                ),
                if (caps.has(Perm.accountsUpdate))
                  IconButton(
                    tooltip: 'Edit account',
                    icon: const Icon(Icons.edit_outlined),
                    onPressed: () => _edit(context, ref, account),
                  ),
                if (caps.has(Perm.accountsDelete))
                  IconButton(
                    tooltip: 'Delete account',
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => _delete(context, ref, account),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SectionCard(
                    title: 'Details',
                    child: DetailRows(
                      rows: [
                        ('Domain', account.domain),
                        ('Industry', account.industry),
                        ('City', account.city),
                        ('Country', account.countryCode),
                        ('Contacts', account.contactCount?.toString()),
                        ('Opportunities', account.opportunityCount?.toString()),
                        ('Notes', account.notes),
                        ('Created', Fmt.date(account.createdAt)),
                        ('Updated', Fmt.date(account.updatedAt)),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  _RelationshipSection(account: account),
                  const SizedBox(height: 16),
                  ContactPointsSection(
                    target: DirectoryTarget.account,
                    ownerId: account.id,
                  ),
                  if (caps.has(Perm.contactsView)) ...[
                    const SizedBox(height: 16),
                    _AccountContacts(accountId: account.id),
                  ],
                  CustomFieldValuesSection(
                    entityType: 'account',
                    entityId: account.id,
                  ),
                  CrmTimelineSection(
                    entityType: 'account',
                    entityId: account.id,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _edit(
    BuildContext context,
    WidgetRef ref,
    DirectoryAccount account,
  ) async {
    final saved = await showAccountForm(
      context,
      existing: account,
      onSubmit: (draft) async {
        final result = await ref
            .read(directoryRepositoryProvider)
            .updateAccount(account.id, draft);
        return result.failureOrNull;
      },
    );
    if (saved) {
      ref.invalidate(accountDetailProvider(account.id));
      ref.invalidate(accountsProvider);
    }
  }

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    DirectoryAccount account,
  ) async {
    final confirmed = await confirmDialog(
      context,
      title: 'Delete account?',
      message: '${account.name} will be removed from the directory.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!confirmed || !context.mounted) return;
    final result = await ref
        .read(directoryRepositoryProvider)
        .deleteAccount(account.id);
    if (!context.mounted) return;
    result.fold((_) {
      ref.invalidate(accountsProvider);
      context.go('/crm/directory');
    }, (failure) => showSnack(context, failure.message));
  }
}

class _AccountContacts extends ConsumerWidget {
  const _AccountContacts({required this.accountId});
  final String accountId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(accountContactsProvider(accountId));
    return SectionCard(
      title: 'Contacts',
      child: async.when(
        loading: () => const LoadingState(label: 'Loading contacts…'),
        error: (error, _) => ErrorState(
          failure: asFailure(error),
          onRetry: () => ref.invalidate(accountContactsProvider(accountId)),
        ),
        data: (page) {
          if (page.items.isEmpty) {
            return const Text('No contacts linked to this account yet.');
          }
          return Column(
            children: [
              for (final contact in page.items)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: CircleAvatar(
                    child: Text(Fmt.initials(contact.fullName)),
                  ),
                  title: Text(contact.fullName),
                  subtitle: contact.jobTitle == null
                      ? null
                      : Text(contact.jobTitle!),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () =>
                      context.go('/crm/directory/contacts/${contact.id}'),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// Relationship type of one account. The plain account DTO does not
/// carry relationship_type, so the current value is shown only when
/// the server reported it (by-relationship list / PATCH response);
/// otherwise the section says so instead of guessing a default.
/// Editing needs accounts.update, exactly as the server requires.
class _RelationshipSection extends ConsumerStatefulWidget {
  const _RelationshipSection({required this.account});
  final DirectoryAccount account;

  @override
  ConsumerState<_RelationshipSection> createState() =>
      _RelationshipSectionState();
}

class _RelationshipSectionState extends ConsumerState<_RelationshipSection> {
  String? _reported;
  bool _saving = false;

  @override
  Widget build(BuildContext context) {
    final caps = ref.watch(capabilitiesProvider);
    final current = _reported ?? widget.account.relationshipType;
    return SectionCard(
      title: 'Relationship',
      subtitle: 'How this account relates to your workspace',
      trailing: caps.has(Perm.accountsUpdate)
          ? TextButton.icon(
              onPressed: _saving ? null : () => _edit(current),
              icon: const Icon(Icons.edit_outlined),
              label: const Text('Change'),
            )
          : null,
      child: Text(
        current == null
            ? 'Not reported by the server for this account yet.'
            : Fmt.humanize(current),
      ),
    );
  }

  Future<void> _edit(String? current) async {
    var selected = accountRelationshipTypes.contains(current) ? current : null;
    final chosen = await showDialog<String>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Relationship type'),
          content: RadioGroup<String>(
            groupValue: selected ?? '',
            onChanged: (value) => setDialogState(() => selected = value),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final type in accountRelationshipTypes)
                  RadioListTile<String>(
                    value: type,
                    title: Text(Fmt.humanize(type)),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: selected == null
                  ? null
                  : () => Navigator.of(dialogContext).pop(selected),
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    if (chosen == null || !mounted) return;
    setState(() => _saving = true);
    final result = await ref
        .read(directoryRepositoryProvider)
        .setAccountRelationship(widget.account.id, chosen);
    if (!mounted) return;
    setState(() => _saving = false);
    result.fold((updated) {
      setState(() => _reported = updated.relationshipType ?? chosen);
      ref.invalidate(accountsProvider);
      showSnack(
        context,
        'Relationship set to ${Fmt.humanize(chosen).toLowerCase()}.',
      );
    }, (failure) => showSnack(context, failure.message));
  }
}

/// Decision-maker flag/role of one contact (contacts.update).
/// The plain contact response does not carry these fields, so the
/// current value is shown only when the server reported it (the
/// PATCH response returns the full row); otherwise the section
/// says so instead of guessing. Saving writes both fields: a
/// blank role clears the stored role server-side.
class _DecisionMakerSection extends ConsumerStatefulWidget {
  const _DecisionMakerSection({required this.contact});
  final DirectoryContact contact;

  @override
  ConsumerState<_DecisionMakerSection> createState() =>
      _DecisionMakerSectionState();
}

class _DecisionMakerSectionState extends ConsumerState<_DecisionMakerSection> {
  bool? _reportedFlag;
  String? _reportedRole;
  bool _saving = false;

  @override
  void didUpdateWidget(_DecisionMakerSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.contact.id != widget.contact.id) {
      _reportedFlag = null;
      _reportedRole = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final flag = _reportedFlag ?? widget.contact.isDecisionMaker;
    final role = _reportedRole ?? widget.contact.decisionRole;
    return SectionCard(
      title: 'Decision maker',
      subtitle: 'Whether this contact decides on purchases',
      trailing: TextButton.icon(
        key: const Key('decision-maker-edit'),
        onPressed: _saving ? null : () => _edit(flag, role),
        icon: const Icon(Icons.edit_outlined),
        label: const Text('Change'),
      ),
      child: Text(
        flag == null
            ? 'Not reported by the server for this contact yet. '
                  'Set it here and the saved value will be shown '
                  'exactly as the server reports it.'
            : flag
            ? 'Decision maker${role == null || role.isEmpty ? '' : ' · $role'}'
            : 'Not a decision maker',
      ),
    );
  }

  Future<void> _edit(bool? flag, String? role) async {
    var isDecisionMaker = flag ?? false;
    final roleController = TextEditingController(text: role ?? '');
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Decision maker'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SwitchListTile(
                key: const Key('decision-maker-switch'),
                contentPadding: EdgeInsets.zero,
                title: const Text('Is a decision maker'),
                value: isDecisionMaker,
                onChanged: (value) =>
                    setDialogState(() => isDecisionMaker = value),
              ),
              TextField(
                key: const Key('decision-role-field'),
                controller: roleController,
                enabled: isDecisionMaker,
                decoration: const InputDecoration(
                  labelText: 'Decision role (optional)',
                  helperText: 'Blank clears the stored role.',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              key: const Key('decision-maker-save'),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _saving = true);
    final result = await ref
        .read(directoryRepositoryProvider)
        .setContactDecisionMaker(
          widget.contact.id,
          isDecisionMaker: isDecisionMaker,
          decisionRole: isDecisionMaker ? roleController.text : null,
        );
    if (!mounted) return;
    setState(() => _saving = false);
    result.fold((updated) {
      setState(() {
        _reportedFlag = updated.isDecisionMaker;
        _reportedRole = updated.decisionRole;
      });
      showSnack(context, 'Decision-maker status saved.');
    }, (failure) => showSnack(context, failure.message));
  }
}
