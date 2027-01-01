import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/crm_sender_profiles/domain/entities/sender_profile.dart';
import 'package:leadtend_app/features/crm_sender_profiles/domain/usecases/sender_profile_usecases.dart';
import 'package:leadtend_app/features/crm_sender_profiles/presentation/controllers/sender_profiles_controller.dart';
import 'package:leadtend_app/features/crm_sender_profiles/presentation/widgets/sender_profile_dialogs.dart';
import 'package:material_ui/material_ui.dart';

/// Staff sender profiles: display-identity profiles
/// per channel (WhatsApp, Instagram, email). Exact
/// rbac_guard keys: `sender_profiles.view` (list),
/// `sender_profiles.manage` (create/update/delete). A
/// manage-without-view session reaches this page but fetches
/// nothing, because the list endpoint would answer 403; it
/// sees an honest notice and can still create a profile.
/// Display identity only — never credentials — and nothing
/// here sends a message. Staff data is never cached offline.
class SenderProfilesPage extends ConsumerStatefulWidget {
  const SenderProfilesPage({super.key});

  @override
  ConsumerState<SenderProfilesPage> createState() => _SenderProfilesPageState();
}

class _SenderProfilesPageState extends ConsumerState<SenderProfilesPage> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final caps = ref.watch(capabilitiesProvider);
    if (!caps.hasSenderProfilesAccess) {
      return const EmptyState(
        icon: Icons.lock_outline,
        title: 'No access',
        message:
            'Your role does not include sender profiles. '
            'Ask a workspace admin if you need access.',
      );
    }
    final canView = caps.has(Perm.senderProfilesView);
    final canManage = caps.has(Perm.senderProfilesManage);
    final width = MediaQuery.sizeOf(context).width;
    final inset = width > 1220 ? (width - 1180) / 2 : 0.0;
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: EdgeInsets.fromLTRB(inset, 0, inset, 32),
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const PageHeader(
                  title: 'Sender profiles',
                  subtitle:
                      'Display identities shown to recipients '
                      'per channel: WhatsApp number, Instagram '
                      'handle or email address. Display '
                      'identity only — never credentials — and '
                      'nothing here sends a message.',
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                  child: !canView
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const NoticeBanner(
                              message:
                                  'Your role can create sender '
                                  'profiles but cannot view '
                                  'them, so there is nothing to '
                                  'browse here. Ask a workspace '
                                  'admin for '
                                  'sender_profiles.view.',
                            ),
                            const SizedBox(height: 16),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: FilledButton.icon(
                                onPressed: () => showSenderProfileEditor(
                                  context,
                                  canView: false,
                                ),
                                icon: const Icon(Icons.add_outlined),
                                label: const Text('New sender profile'),
                              ),
                            ),
                          ],
                        )
                      : _ProfileList(
                          canManage: canManage,
                          search: _search,
                          onSearchChanged: () => setState(() {}),
                        ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _ProfileList extends ConsumerWidget {
  const _ProfileList({
    required this.canManage,
    required this.search,
    required this.onSearchChanged,
  });
  final bool canManage;
  final TextEditingController search;
  final VoidCallback onSearchChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(senderProfilesProvider);
    if (state.loading && !state.loaded) {
      return const Padding(
        padding: EdgeInsets.all(32),
        child: LoadingState(label: 'Loading sender profiles…'),
      );
    }
    if (state.failure != null && !state.loaded) {
      return ErrorState(
        failure: state.failure!,
        onRetry: () => ref.read(senderProfilesProvider.notifier).load(),
      );
    }
    final visible = filterSenderProfiles(state.profiles, query: search.text);
    final filterLabel = state.channel == null
        ? 'all channels'
        : senderChannelLabel(state.channel!);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!canManage) ...[
          const NoticeBanner(
            message:
                'You can view sender profiles but cannot '
                'create, edit or delete them. Ask a workspace '
                'admin for sender_profiles.manage if you '
                'need to change a profile.',
          ),
          const SizedBox(height: 16),
        ],
        if (state.failure != null) ...[
          NoticeBanner(message: state.failure!.message, isError: true),
          const SizedBox(height: 16),
        ],
        SectionCard(
          title: 'Sender profiles (${state.profiles.length})',
          subtitle:
              'Showing ${visible.length} of '
              '${state.profiles.length} loaded profiles for '
              '$filterLabel. Search applies to the loaded '
              'profiles; the channel filter is applied by '
              'the server.',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Actions in their own row so they never squeeze
              // the subtitle on phones (golden lesson).
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (canManage)
                    FilledButton.icon(
                      onPressed: () =>
                          showSenderProfileEditor(context, canView: true),
                      icon: const Icon(Icons.add_outlined),
                      label: const Text('New sender profile'),
                    ),
                  OutlinedButton.icon(
                    onPressed: state.loading
                        ? null
                        : () =>
                              ref.read(senderProfilesProvider.notifier).load(),
                    icon: const Icon(Icons.refresh_outlined),
                    label: const Text('Refresh'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ChoiceChip(
                    label: const Text('All channels'),
                    selected: state.channel == null,
                    onSelected: state.loading
                        ? null
                        : (_) => ref
                              .read(senderProfilesProvider.notifier)
                              .setChannel(null),
                  ),
                  for (final channel in senderProfileChannels)
                    ChoiceChip(
                      label: Text(senderChannelLabel(channel)),
                      selected: state.channel == channel,
                      onSelected: state.loading
                          ? null
                          : (_) => ref
                                .read(senderProfilesProvider.notifier)
                                .setChannel(channel),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: search,
                onChanged: (_) => onSearchChanged(),
                textInputAction: TextInputAction.search,
                decoration: const InputDecoration(
                  labelText: 'Search sender profiles',
                  hintText: 'Name, handle, channel or signature',
                  prefixIcon: Icon(Icons.search_outlined),
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 16),
              if (state.profiles.isEmpty)
                _EmptyProfiles(canManage: canManage, channel: state.channel)
              else if (visible.isEmpty)
                const Text(
                  'No loaded sender profiles match this '
                  'search. Clear the search to see every '
                  'loaded profile.',
                )
              else
                for (final profile in visible)
                  _ProfileCard(profile: profile, canManage: canManage),
            ],
          ),
        ),
      ],
    );
  }
}

class _EmptyProfiles extends StatelessWidget {
  const _EmptyProfiles({required this.canManage, required this.channel});
  final bool canManage;
  final String? channel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scope = channel == null
        ? 'yet'
        : 'for ${senderChannelLabel(channel!)} yet';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('No sender profiles $scope', style: theme.textTheme.titleMedium),
        const SizedBox(height: 4),
        Text(
          canManage
              ? 'Create the display identity recipients '
                    'should see per channel. Display identity '
                    'only — never a credential — and creating '
                    'one sends no message.'
              : 'This workspace has no sender profiles '
                    '$scope. A user with '
                    'sender_profiles.manage can create one.',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        if (canManage) ...[
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: () => showSenderProfileEditor(context, canView: true),
            icon: const Icon(Icons.add_outlined),
            label: const Text('New sender profile'),
          ),
        ],
      ],
    );
  }
}

class _ProfileCard extends StatelessWidget {
  const _ProfileCard({required this.profile, required this.canManage});
  final SenderProfile profile;
  final bool canManage;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        // One SelectionArea: individual SelectableText fields are
        // tap targets below the 48dp guideline when the handle or
        // URL is short; plain text here stays copyable.
        child: SelectionArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Text(
                      profile.displayName,
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Chip(
                    visualDensity: VisualDensity.compact,
                    label: Text(senderChannelLabel(profile.channel)),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(profile.handleOrAddress),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (profile.isDefault)
                    const Chip(
                      visualDensity: VisualDensity.compact,
                      label: Text('Default'),
                    ),
                  Chip(
                    visualDensity: VisualDensity.compact,
                    label: Text(profile.isActive ? 'Active' : 'Inactive'),
                  ),
                ],
              ),
              if (profile.profileUrl != null) ...[
                const SizedBox(height: 12),
                Text(profile.profileUrl!),
              ],
              const SizedBox(height: 12),
              Text(profile.signature ?? 'No signature'),
              const SizedBox(height: 8),
              Wrap(
                spacing: 16,
                runSpacing: 4,
                children: [
                  Text(
                    'Created ${Fmt.dateTime(profile.createdAt)}',
                    style: muted,
                  ),
                  Text(
                    'Updated ${Fmt.dateTime(profile.updatedAt)}',
                    style: muted,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: () => showSenderProfileDetail(context, profile),
                    icon: const Icon(Icons.visibility_outlined),
                    label: const Text('Details'),
                  ),
                  if (canManage) ...[
                    OutlinedButton.icon(
                      onPressed: () => showSenderProfileEditor(
                        context,
                        canView: true,
                        existing: profile,
                      ),
                      icon: const Icon(Icons.edit_outlined),
                      label: const Text('Edit'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () =>
                          showDeleteSenderProfile(context, profile),
                      icon: const Icon(Icons.delete_outline),
                      label: const Text('Delete'),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
