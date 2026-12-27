import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/crm_directory/domain/entities/directory.dart';
import 'package:leadtend_app/features/crm_directory/domain/usecases/directory_usecases.dart';
import 'package:leadtend_app/features/crm_directory/presentation/controllers/directory_controller.dart';
import 'package:leadtend_app/features/crm_directory/presentation/widgets/directory_dialogs.dart';
import 'package:material_ui/material_ui.dart';

/// Staff directory: contacts + accounts from the real API. Segments
/// render (and fetch) only with their view permission; create actions
/// only with their create permission.
class DirectoryPage extends ConsumerStatefulWidget {
  const DirectoryPage({super.key});

  @override
  ConsumerState<DirectoryPage> createState() => _DirectoryPageState();
}

class _DirectoryPageState extends ConsumerState<DirectoryPage> {
  int? _segment;

  @override
  Widget build(BuildContext context) {
    final caps = ref.watch(capabilitiesProvider);
    final canContacts = caps.has(Perm.contactsView);
    final canAccounts = caps.has(Perm.accountsView);
    if (!canContacts && !canAccounts) {
      return const EmptyState(
        icon: Icons.lock_outline,
        title: 'No access',
        message:
            'Your role does not include contacts or accounts. '
            'Ask a workspace admin if you need directory access.',
      );
    }
    final segment = _segment ?? (canContacts ? 0 : 1);
    return PageBody(
      child: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          PageHeader(
            title: 'Directory',
            subtitle: 'Contacts and accounts in your workspace.',
            actions: [
              if (segment == 0 && caps.has(Perm.contactsCreate))
                FilledButton.icon(
                  onPressed: () => _createContact(caps),
                  icon: const Icon(Icons.person_add_outlined),
                  label: const Text('New contact'),
                ),
              if (segment == 1 && caps.has(Perm.accountsCreate))
                FilledButton.icon(
                  onPressed: _createAccount,
                  icon: const Icon(Icons.business_outlined),
                  label: const Text('New account'),
                ),
            ],
          ),
          if (canContacts && canAccounts)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
              child: SegmentedButton<int>(
                segments: const [
                  ButtonSegment(
                    value: 0,
                    icon: Icon(Icons.contacts_outlined),
                    label: Text('Contacts'),
                  ),
                  ButtonSegment(
                    value: 1,
                    icon: Icon(Icons.business_outlined),
                    label: Text('Accounts'),
                  ),
                ],
                selected: {segment},
                onSelectionChanged: (s) => setState(() => _segment = s.first),
              ),
            ),
          if (segment == 0 && canContacts) const _ContactsTab(),
          if (segment == 1 && canAccounts) const _AccountsTab(),
        ],
      ),
    );
  }

  Future<void> _createContact(Capabilities caps) async {
    // Account picker data is fetched only when the dialog opens and
    // only with accounts.view; failure leaves an honest no-picker form.
    var accounts = const <DirectoryAccount>[];
    if (caps.has(Perm.accountsView)) {
      try {
        accounts = (await ref.read(accountsProvider.future)).items;
      } catch (_) {
        accounts = const [];
      }
    }
    if (!mounted) return;
    final created = await showContactForm(
      context,
      accounts: accounts,
      onSubmit: (draft) async {
        final result = await ref
            .read(directoryRepositoryProvider)
            .createContact(draft);
        return result.failureOrNull;
      },
    );
    if (created && mounted) {
      ref.invalidate(contactsProvider);
      showSnack(context, 'Contact created.');
    }
  }

  Future<void> _createAccount() async {
    final created = await showAccountForm(
      context,
      onSubmit: (draft) async {
        final result = await ref
            .read(directoryRepositoryProvider)
            .createAccount(draft);
        return result.failureOrNull;
      },
    );
    if (created && mounted) {
      ref.invalidate(accountsProvider);
      showSnack(context, 'Account created.');
    }
  }
}

class _ContactsTab extends ConsumerWidget {
  const _ContactsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(contactsProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
          child: SearchField(
            hint: 'Search contacts…',
            onChanged: (value) =>
                ref.read(contactSearchProvider.notifier).set(value),
          ),
        ),
        async.when(
          loading: () => const Padding(
            padding: EdgeInsets.all(32),
            child: LoadingState(label: 'Loading contacts…'),
          ),
          error: (error, _) => ErrorState(
            failure: asFailure(error),
            onRetry: () => ref.invalidate(contactsProvider),
          ),
          data: (page) {
            if (page.items.isEmpty) {
              return const EmptyState(
                icon: Icons.contacts_outlined,
                title: 'No contacts',
                message:
                    'No contacts match. Contacts you create or import '
                    'will appear here.',
              );
            }
            return Column(
              children: [
                _CountLabel(total: page.total, shown: page.items.length),
                for (final contact in page.items)
                  ListTile(
                    leading: CircleAvatar(
                      child: Text(Fmt.initials(contact.fullName)),
                    ),
                    title: Text(contact.fullName),
                    subtitle: contactSubtitle(contact).isEmpty
                        ? null
                        : Text(contactSubtitle(contact)),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () =>
                        context.go('/crm/directory/contacts/${contact.id}'),
                  ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _AccountsTab extends ConsumerWidget {
  const _AccountsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(accountsProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
          child: SearchField(
            hint: 'Search accounts…',
            onChanged: (value) =>
                ref.read(accountSearchProvider.notifier).set(value),
          ),
        ),
        async.when(
          loading: () => const Padding(
            padding: EdgeInsets.all(32),
            child: LoadingState(label: 'Loading accounts…'),
          ),
          error: (error, _) => ErrorState(
            failure: asFailure(error),
            onRetry: () => ref.invalidate(accountsProvider),
          ),
          data: (page) {
            if (page.items.isEmpty) {
              return const EmptyState(
                icon: Icons.business_outlined,
                title: 'No accounts',
                message:
                    'No accounts match. Accounts you create will '
                    'appear here.',
              );
            }
            return Column(
              children: [
                _CountLabel(total: page.total, shown: page.items.length),
                for (final account in page.items)
                  ListTile(
                    leading: CircleAvatar(
                      child: Text(Fmt.initials(account.name)),
                    ),
                    title: Text(account.name),
                    subtitle: accountSubtitle(account).isEmpty
                        ? null
                        : Text(accountSubtitle(account)),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () =>
                        context.go('/crm/directory/accounts/${account.id}'),
                  ),
              ],
            );
          },
        ),
      ],
    );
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
