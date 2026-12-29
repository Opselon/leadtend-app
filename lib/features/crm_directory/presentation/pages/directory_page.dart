import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/errors/failure.dart';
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
    final width = MediaQuery.sizeOf(context).width;
    final inset = width > 1220 ? (width - 1180) / 2 : 0.0;
    // Virtualized slivers: contact/account tiles build lazily
    // (previously every tile was built up front in a Column).
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: EdgeInsets.symmetric(horizontal: inset),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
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
                      onSelectionChanged: (s) =>
                          setState(() => _segment = s.first),
                    ),
                  ),
              ],
            ),
          ),
        ),
        SliverPadding(
          padding: EdgeInsets.fromLTRB(inset, 0, inset, 32),
          sliver: segment == 0 && canContacts
              ? const _ContactsTab()
              : const _AccountsTab(),
        ),
      ],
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

class _ContactsTab extends ConsumerStatefulWidget {
  const _ContactsTab();

  @override
  ConsumerState<_ContactsTab> createState() => _ContactsTabState();
}

class _ContactsTabState extends ConsumerState<_ContactsTab> {
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  void _onSearch(String value) {
    // Debounced: typing must not fire a network request per keystroke.
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      if (mounted) {
        ref.read(contactSearchProvider.notifier).set(value);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(contactsProvider);
    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
            child: SearchField(hint: 'Search contacts…', onChanged: _onSearch),
          ),
        ),
        async.when(
          loading: () => const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.all(32),
              child: LoadingState(label: 'Loading contacts…'),
            ),
          ),
          error: (error, _) => SliverToBoxAdapter(
            child: ErrorState(
              failure: asFailure(error),
              onRetry: () => ref.invalidate(contactsProvider),
            ),
          ),
          data: (page) {
            if (page.items.isEmpty) {
              return const SliverToBoxAdapter(
                child: EmptyState(
                  icon: Icons.contacts_outlined,
                  title: 'No contacts',
                  message:
                      'No contacts match. Contacts you create or import '
                      'will appear here.',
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
                    final contact = page.items[index];
                    final subtitle = contactSubtitle(contact);
                    return ListTile(
                      leading: CircleAvatar(
                        child: Text(Fmt.initials(contact.fullName)),
                      ),
                      title: Text(contact.fullName),
                      subtitle: subtitle.isEmpty ? null : Text(subtitle),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () =>
                          context.go('/crm/directory/contacts/${contact.id}'),
                    );
                  },
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _AccountsTab extends ConsumerStatefulWidget {
  const _AccountsTab();

  @override
  ConsumerState<_AccountsTab> createState() => _AccountsTabState();
}

class _AccountsTabState extends ConsumerState<_AccountsTab> {
  Timer? _debounce;

  /// Null = all accounts (searchable list); otherwise the exact
  /// backend relationship_type filter (by-relationship endpoint,
  /// which has no search parameter — search is hidden then).
  String? _relationship;
  List<DirectoryAccount> _filtered = const [];
  int _filteredTotal = 0;
  bool _filteredLoading = false;
  bool _loadingMore = false;
  Failure? _filteredError;

  /// Stale-response guard: bumped on every filter change; a response
  /// captured under an older generation is dropped.
  int _generation = 0;

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  void _onSearch(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () {
      if (mounted) {
        ref.read(accountSearchProvider.notifier).set(value);
      }
    });
  }

  Future<void> _selectRelationship(String? type) async {
    final generation = ++_generation;
    setState(() {
      _relationship = type;
      _filtered = const [];
      _filteredTotal = 0;
      _filteredError = null;
      _filteredLoading = type != null;
      _loadingMore = false;
    });
    if (type == null) return;
    final result = await ref
        .read(directoryRepositoryProvider)
        .accountsByRelationship(relationshipType: type);
    if (!mounted || generation != _generation) return;
    setState(() {
      _filteredLoading = false;
      result.fold((page) {
        _filtered = page.items;
        _filteredTotal = page.total;
      }, (failure) => _filteredError = failure);
    });
  }

  Future<void> _loadMore() async {
    final type = _relationship;
    if (type == null || _loadingMore) return;
    final generation = _generation;
    setState(() => _loadingMore = true);
    final result = await ref
        .read(directoryRepositoryProvider)
        .accountsByRelationship(
          relationshipType: type,
          offset: _filtered.length,
        );
    if (!mounted || generation != _generation) return;
    setState(() {
      _loadingMore = false;
      result.fold((page) {
        _filtered = [..._filtered, ...page.items];
        _filteredTotal = page.total;
      }, (failure) => showSnack(context, failure.message));
    });
  }

  Widget _chips() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          ChoiceChip(
            label: const Text('All'),
            selected: _relationship == null,
            onSelected: (_) => _selectRelationship(null),
          ),
          for (final type in accountRelationshipTypes)
            ChoiceChip(
              label: Text(Fmt.humanize(type)),
              selected: _relationship == type,
              onSelected: (_) => _selectRelationship(type),
            ),
        ],
      ),
    );
  }

  Widget _accountTile(DirectoryAccount account) {
    final subtitle = accountSubtitle(account);
    return ListTile(
      leading: CircleAvatar(child: Text(Fmt.initials(account.name))),
      title: Text(account.name),
      subtitle: subtitle.isEmpty ? null : Text(subtitle),
      trailing: const Icon(Icons.chevron_right),
      onTap: () => context.go('/crm/directory/accounts/${account.id}'),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_relationship != null) return _filteredView();
    final async = ref.watch(accountsProvider);
    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
            child: SearchField(hint: 'Search accounts…', onChanged: _onSearch),
          ),
        ),
        SliverToBoxAdapter(child: _chips()),
        async.when(
          loading: () => const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.all(32),
              child: LoadingState(label: 'Loading accounts…'),
            ),
          ),
          error: (error, _) => SliverToBoxAdapter(
            child: ErrorState(
              failure: asFailure(error),
              onRetry: () => ref.invalidate(accountsProvider),
            ),
          ),
          data: (page) {
            if (page.items.isEmpty) {
              return const SliverToBoxAdapter(
                child: EmptyState(
                  icon: Icons.business_outlined,
                  title: 'No accounts',
                  message:
                      'No accounts match. Accounts you create will '
                      'appear here.',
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
                  itemBuilder: (context, index) =>
                      _accountTile(page.items[index]),
                ),
              ],
            );
          },
        ),
      ],
    );
  }

  Widget _filteredView() {
    final type = _relationship!;
    return SliverMainAxisGroup(
      slivers: [
        const SliverToBoxAdapter(child: SizedBox(height: 12)),
        SliverToBoxAdapter(child: _chips()),
        if (_filteredLoading)
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.all(32),
              child: LoadingState(label: 'Loading accounts…'),
            ),
          )
        else if (_filteredError != null)
          SliverToBoxAdapter(
            child: ErrorState(
              failure: _filteredError!,
              onRetry: () => _selectRelationship(type),
            ),
          )
        else if (_filtered.isEmpty)
          SliverToBoxAdapter(
            child: EmptyState(
              icon: Icons.business_outlined,
              title: 'No ${Fmt.humanize(type).toLowerCase()} accounts',
              message:
                  'No accounts have this relationship type yet. '
                  'Set it on an account to see it here.',
            ),
          )
        else ...[
          SliverToBoxAdapter(
            child: _CountLabel(total: _filteredTotal, shown: _filtered.length),
          ),
          SliverList.builder(
            itemCount: _filtered.length,
            itemBuilder: (context, index) => _accountTile(_filtered[index]),
          ),
          if (_filtered.length < _filteredTotal)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: OutlinedButton(
                  onPressed: _loadingMore ? null : _loadMore,
                  child: Text(_loadingMore ? 'Loading…' : 'Load more accounts'),
                ),
              ),
            ),
        ],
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
