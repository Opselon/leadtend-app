import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/crm_communication_templates/domain/entities/communication_template.dart';
import 'package:leadtend_app/features/crm_communication_templates/domain/usecases/communication_template_usecases.dart';
import 'package:leadtend_app/features/crm_communication_templates/presentation/controllers/communication_templates_controller.dart';
import 'package:leadtend_app/features/crm_communication_templates/presentation/widgets/communication_template_dialogs.dart';
import 'package:material_ui/material_ui.dart';

/// Staff communication templates (wave 32): list and create —
/// both backend operations, record-only (nothing is sent here;
/// no update/delete endpoint exists). Exact rbac_guard keys:
/// `templates.view` (list), `templates.manage` (create). A
/// manage-without-view session reaches this page but fetches
/// nothing, because the list endpoint would answer 403; it
/// sees an honest notice and can still create a template.
/// Staff data is never cached offline.
class CommunicationTemplatesPage extends ConsumerStatefulWidget {
  const CommunicationTemplatesPage({super.key});

  @override
  ConsumerState<CommunicationTemplatesPage> createState() =>
      _CommunicationTemplatesPageState();
}

class _CommunicationTemplatesPageState
    extends ConsumerState<CommunicationTemplatesPage> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final caps = ref.watch(capabilitiesProvider);
    if (!caps.hasCommunicationTemplatesAccess) {
      return const EmptyState(
        icon: Icons.lock_outline,
        title: 'No access',
        message:
            'Your role does not include communication templates. '
            'Ask a workspace admin if you need access.',
      );
    }
    final canView = caps.has(Perm.templatesView);
    final canManage = caps.has(Perm.templatesManage);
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
                  title: 'Communication templates',
                  subtitle:
                      'Record-only message templates for this '
                      'workspace, by channel. Nothing is sent '
                      'from here, and templates cannot be edited '
                      'or deleted.',
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                  child: !canView
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const NoticeBanner(
                              message:
                                  'Your role can create '
                                  'communication templates but '
                                  'cannot view them, so there is '
                                  'nothing to browse here. Ask a '
                                  'workspace admin for '
                                  'templates.view.',
                            ),
                            const SizedBox(height: 16),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: FilledButton.icon(
                                onPressed: () =>
                                    showCreateCommunicationTemplate(
                                      context,
                                      canView: false,
                                    ),
                                icon: const Icon(Icons.add_outlined),
                                label: const Text('New template'),
                              ),
                            ),
                          ],
                        )
                      : _TemplateList(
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

class _TemplateList extends ConsumerWidget {
  const _TemplateList({
    required this.canManage,
    required this.search,
    required this.onSearchChanged,
  });
  final bool canManage;
  final TextEditingController search;
  final VoidCallback onSearchChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(communicationTemplatesProvider);
    if (state.loading && !state.loaded) {
      return const Padding(
        padding: EdgeInsets.all(32),
        child: LoadingState(label: 'Loading communication templates…'),
      );
    }
    if (state.failure != null && !state.loaded) {
      return ErrorState(
        failure: state.failure!,
        onRetry: () => ref.read(communicationTemplatesProvider.notifier).load(),
      );
    }
    final visible = filterCommunicationTemplates(
      state.templates,
      query: search.text,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!canManage) ...[
          const NoticeBanner(
            message:
                'You can view communication templates but cannot '
                'create them. Ask a workspace admin for '
                'templates.manage if you need to add one.',
          ),
          const SizedBox(height: 16),
        ],
        if (state.failure != null) ...[
          NoticeBanner(message: state.failure!.message, isError: true),
          const SizedBox(height: 16),
        ],
        SectionCard(
          title: 'Templates (${state.total})',
          subtitle:
              'Showing ${visible.length} of '
              '${state.templates.length} loaded templates '
              '(${state.total} in this workspace'
              '${state.channelFilter == null ? '' : ' for this channel'}). '
              'The channel filter applies on the server; search '
              'applies to the loaded templates.',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Actions in their own row so they never squeeze
              // the subtitle on phones (wave-30 golden lesson).
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (canManage)
                    FilledButton.icon(
                      onPressed: () => showCreateCommunicationTemplate(
                        context,
                        canView: true,
                      ),
                      icon: const Icon(Icons.add_outlined),
                      label: const Text('New template'),
                    ),
                  OutlinedButton.icon(
                    onPressed: state.loading
                        ? null
                        : () => ref
                              .read(communicationTemplatesProvider.notifier)
                              .load(),
                    icon: const Icon(Icons.refresh_outlined),
                    label: const Text('Refresh'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: search,
                onChanged: (_) => onSearchChanged(),
                textInputAction: TextInputAction.search,
                decoration: const InputDecoration(
                  labelText: 'Search templates',
                  hintText: 'Name, channel, subject or body',
                  prefixIcon: Icon(Icons.search_outlined),
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ChoiceChip(
                    label: const Text('All channels'),
                    selected: state.channelFilter == null,
                    onSelected: (_) => ref
                        .read(communicationTemplatesProvider.notifier)
                        .setChannelFilter(null),
                  ),
                  for (final channel in communicationTemplateChannels)
                    ChoiceChip(
                      label: Text(communicationChannelLabel(channel)),
                      selected: state.channelFilter == channel,
                      onSelected: (_) => ref
                          .read(communicationTemplatesProvider.notifier)
                          .setChannelFilter(channel),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              if (state.templates.isEmpty)
                _EmptyTemplates(
                  canManage: canManage,
                  channelFilter: state.channelFilter,
                )
              else if (visible.isEmpty)
                const Text(
                  'No loaded templates match this search. Clear '
                  'the search, choose another channel, or load '
                  'more templates.',
                )
              else
                for (final template in visible)
                  _TemplateCard(template: template),
              if (state.hasMore) ...[
                const SizedBox(height: 4),
                Align(
                  alignment: Alignment.centerLeft,
                  child: OutlinedButton.icon(
                    onPressed: state.loadingMore
                        ? null
                        : () => ref
                              .read(communicationTemplatesProvider.notifier)
                              .loadMore(),
                    icon: const Icon(Icons.expand_more_outlined),
                    label: Text(
                      state.loadingMore
                          ? 'Loading more…'
                          : 'Load more (${state.templates.length} '
                                'of ${state.total} loaded)',
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _EmptyTemplates extends StatelessWidget {
  const _EmptyTemplates({required this.canManage, required this.channelFilter});
  final bool canManage;
  final String? channelFilter;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final channel = channelFilter;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          channel == null
              ? 'No communication templates yet'
              : 'No ${communicationChannelLabel(channel)} templates',
          style: theme.textTheme.titleMedium,
        ),
        const SizedBox(height: 4),
        Text(
          canManage
              ? 'Create the first template for this workspace. '
                    'It is stored as a record only — nothing is '
                    'sent from here.'
              : 'This workspace has no templates here yet. A '
                    'user with templates.manage can create one.',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        if (canManage) ...[
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: () =>
                showCreateCommunicationTemplate(context, canView: true),
            icon: const Icon(Icons.add_outlined),
            label: const Text('Create template'),
          ),
        ],
      ],
    );
  }
}

class _TemplateCard extends StatelessWidget {
  const _TemplateCard({required this.template});
  final CommunicationTemplate template;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(template.name, style: theme.textTheme.titleMedium),
                      const SizedBox(height: 2),
                      Text(
                        template.subject ?? 'No subject',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                StatusChip(status: template.isActive ? 'active' : 'inactive'),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Chip(
                  visualDensity: VisualDensity.compact,
                  label: Text(communicationChannelLabel(template.channel)),
                ),
                Text(
                  'Updated ${Fmt.dateTime(template.updatedAt)}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: () =>
                  showCommunicationTemplateDetails(context, template),
              icon: const Icon(Icons.visibility_outlined),
              label: const Text('View'),
            ),
          ],
        ),
      ),
    );
  }
}
