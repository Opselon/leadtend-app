import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/crm_email_templates/domain/entities/email_template.dart';
import 'package:leadtend_app/features/crm_email_templates/domain/usecases/email_template_usecases.dart';
import 'package:leadtend_app/features/crm_email_templates/presentation/controllers/email_templates_controller.dart';
import 'package:leadtend_app/features/crm_email_templates/presentation/widgets/email_template_dialogs.dart';
import 'package:material_ui/material_ui.dart';

/// Staff email templates (wave 30): list, create, edit and
/// delete — all 4 backend email-template operations. Exact
/// rbac_guard keys: `templates.view` (list), `templates.manage`
/// (create/update/delete). A manage-without-view session reaches
/// this page (mirroring prospecting's save-only pattern) but
/// fetches nothing, because the list endpoint would answer 403;
/// it sees an honest notice instead. Variables shown are the
/// server-extracted list. Staff data is never cached offline.
class EmailTemplatesPage extends ConsumerStatefulWidget {
  const EmailTemplatesPage({super.key});

  @override
  ConsumerState<EmailTemplatesPage> createState() => _EmailTemplatesPageState();
}

enum _StatusFilter { all, active, inactive }

class _EmailTemplatesPageState extends ConsumerState<EmailTemplatesPage> {
  final _search = TextEditingController();
  _StatusFilter _filter = _StatusFilter.all;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final caps = ref.watch(capabilitiesProvider);
    if (!caps.hasEmailTemplatesAccess) {
      return const EmptyState(
        icon: Icons.lock_outline,
        title: 'No access',
        message:
            'Your role does not include email templates. Ask a '
            'workspace admin if you need access.',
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
                  title: 'Email templates',
                  subtitle:
                      'Reusable email content for this workspace. '
                      'Variables such as {{first_name}} are '
                      'extracted by the server when a template is '
                      'saved.',
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                  child: !canView
                      ? const NoticeBanner(
                          message:
                              'Your role can manage email templates '
                              'but cannot view them, so there is '
                              'nothing to browse here. Ask a '
                              'workspace admin for templates.view.',
                        )
                      : _TemplateList(
                          canManage: canManage,
                          search: _search,
                          filter: _filter,
                          onFilterChanged: (filter) =>
                              setState(() => _filter = filter),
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
    required this.filter,
    required this.onFilterChanged,
    required this.onSearchChanged,
  });
  final bool canManage;
  final TextEditingController search;
  final _StatusFilter filter;
  final ValueChanged<_StatusFilter> onFilterChanged;
  final VoidCallback onSearchChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(emailTemplatesProvider);
    if (state.loading && !state.loaded) {
      return const Padding(
        padding: EdgeInsets.all(32),
        child: LoadingState(label: 'Loading email templates…'),
      );
    }
    if (state.failure != null && !state.loaded) {
      return ErrorState(
        failure: state.failure!,
        onRetry: () => ref.read(emailTemplatesProvider.notifier).load(),
      );
    }
    final visible = filterEmailTemplates(
      state.templates,
      query: search.text,
      activeOnly: filter == _StatusFilter.active,
      inactiveOnly: filter == _StatusFilter.inactive,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!canManage) ...[
          const NoticeBanner(
            message:
                'You can view email templates but cannot create, '
                'edit or delete them. Ask a workspace admin for '
                'templates.manage if you need to change them.',
          ),
          const SizedBox(height: 16),
        ],
        if (state.failure != null) ...[
          NoticeBanner(message: state.failure!.message, isError: true),
          const SizedBox(height: 16),
        ],
        SectionCard(
          title: 'Templates (${state.templates.length})',
          subtitle:
              'Showing ${visible.length} of ${state.templates.length} '
              'templates loaded from this workspace. Search and '
              'status filters apply to the loaded list.',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Actions sit in their own row: as a SectionCard
              // trailing widget they squeeze the subtitle into a
              // narrow column on phones (golden defect hunt).
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (canManage)
                    FilledButton.icon(
                      onPressed: () => showEmailTemplateEditor(context),
                      icon: const Icon(Icons.add_outlined),
                      label: const Text('New template'),
                    ),
                  OutlinedButton.icon(
                    onPressed: state.loading
                        ? null
                        : () =>
                              ref.read(emailTemplatesProvider.notifier).load(),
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
                  hintText: 'Name, subject, body or variable',
                  prefixIcon: Icon(Icons.search_outlined),
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final (value, label) in const [
                    (_StatusFilter.all, 'All'),
                    (_StatusFilter.active, 'Active'),
                    (_StatusFilter.inactive, 'Inactive'),
                  ])
                    ChoiceChip(
                      label: Text(label),
                      selected: filter == value,
                      onSelected: (_) => onFilterChanged(value),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              if (state.templates.isEmpty)
                _EmptyTemplates(canManage: canManage)
              else if (visible.isEmpty)
                const Text(
                  'No templates match this search and status '
                  'filter. Clear the search or choose another '
                  'filter.',
                )
              else
                for (final template in visible)
                  _TemplateCard(template: template, canManage: canManage),
            ],
          ),
        ),
      ],
    );
  }
}

class _EmptyTemplates extends StatelessWidget {
  const _EmptyTemplates({required this.canManage});
  final bool canManage;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('No email templates yet', style: theme.textTheme.titleMedium),
        const SizedBox(height: 4),
        Text(
          canManage
              ? 'Create the first template for this workspace. '
                    'Its variables are extracted by the server '
                    'when you save it.'
              : 'This workspace has no email templates yet. A '
                    'user with templates.manage can create one.',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        if (canManage) ...[
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: () => showEmailTemplateEditor(context),
            icon: const Icon(Icons.add_outlined),
            label: const Text('Create template'),
          ),
        ],
      ],
    );
  }
}

class _TemplateCard extends StatelessWidget {
  const _TemplateCard({required this.template, required this.canManage});
  final EmailTemplate template;
  final bool canManage;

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
            TemplateVariableChips(variables: template.variables),
            const SizedBox(height: 8),
            Text(
              'Updated ${Fmt.dateTime(template.updatedAt)}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                OutlinedButton.icon(
                  onPressed: () => showEmailTemplateDetails(
                    context,
                    template,
                    canManage: canManage,
                  ),
                  icon: const Icon(Icons.visibility_outlined),
                  label: const Text('View'),
                ),
                if (canManage) ...[
                  OutlinedButton.icon(
                    onPressed: () =>
                        showEmailTemplateEditor(context, template: template),
                    icon: const Icon(Icons.edit_outlined),
                    label: const Text('Edit'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => showDeleteEmailTemplate(context, template),
                    icon: const Icon(Icons.delete_outline),
                    label: const Text('Delete'),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}
