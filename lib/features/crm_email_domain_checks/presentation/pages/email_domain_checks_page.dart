import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/crm_email_domain_checks/domain/entities/email_domain_check.dart';
import 'package:leadtend_app/features/crm_email_domain_checks/domain/usecases/email_domain_check_usecases.dart';
import 'package:leadtend_app/features/crm_email_domain_checks/presentation/controllers/email_domain_checks_controller.dart';
import 'package:leadtend_app/features/crm_email_domain_checks/presentation/widgets/email_domain_check_dialogs.dart';
import 'package:material_ui/material_ui.dart';

/// Staff email domain checks (wave 33): operator-recorded
/// SPF/DKIM/DMARC status per sending domain, with the server
/// checklist shown verbatim. Exact rbac_guard keys:
/// `email_domain_checks.view` (list),
/// `email_domain_checks.manage` (record/delete). A
/// manage-without-view session reaches this page but fetches
/// nothing, because the list endpoint would answer 403; it
/// sees an honest notice and can still record a check.
/// Statuses are recorded, not live-verified: this page
/// changes no DNS and sends no mail. Staff data is never
/// cached offline.
class EmailDomainChecksPage extends ConsumerStatefulWidget {
  const EmailDomainChecksPage({super.key});

  @override
  ConsumerState<EmailDomainChecksPage> createState() =>
      _EmailDomainChecksPageState();
}

class _EmailDomainChecksPageState extends ConsumerState<EmailDomainChecksPage> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final caps = ref.watch(capabilitiesProvider);
    if (!caps.hasEmailDomainChecksAccess) {
      return const EmptyState(
        icon: Icons.lock_outline,
        title: 'No access',
        message:
            'Your role does not include email domain checks. '
            'Ask a workspace admin if you need access.',
      );
    }
    final canView = caps.has(Perm.emailDomainChecksView);
    final canManage = caps.has(Perm.emailDomainChecksManage);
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
                  title: 'Email domain checks',
                  subtitle:
                      'Operator-recorded SPF, DKIM and DMARC '
                      'status for this workspace\'s sending '
                      'domains. Statuses are recorded, not '
                      'live-verified: nothing here changes DNS '
                      'or sends mail.',
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
                  child: !canView
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const NoticeBanner(
                              message:
                                  'Your role can record email '
                                  'domain checks but cannot view '
                                  'them, so there is nothing to '
                                  'browse here. Ask a workspace '
                                  'admin for '
                                  'email_domain_checks.view.',
                            ),
                            const SizedBox(height: 16),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: FilledButton.icon(
                                onPressed: () => showRecordEmailDomainCheck(
                                  context,
                                  canView: false,
                                ),
                                icon: const Icon(Icons.add_outlined),
                                label: const Text('Record domain check'),
                              ),
                            ),
                          ],
                        )
                      : _CheckList(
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

class _CheckList extends ConsumerWidget {
  const _CheckList({
    required this.canManage,
    required this.search,
    required this.onSearchChanged,
  });
  final bool canManage;
  final TextEditingController search;
  final VoidCallback onSearchChanged;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(emailDomainChecksProvider);
    if (state.loading && !state.loaded) {
      return const Padding(
        padding: EdgeInsets.all(32),
        child: LoadingState(label: 'Loading email domain checks…'),
      );
    }
    if (state.failure != null && !state.loaded) {
      return ErrorState(
        failure: state.failure!,
        onRetry: () => ref.read(emailDomainChecksProvider.notifier).load(),
      );
    }
    final visible = filterEmailDomainChecks(state.checks, query: search.text);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!canManage) ...[
          const NoticeBanner(
            message:
                'You can view email domain checks but cannot '
                'record or delete them. Ask a workspace admin '
                'for email_domain_checks.manage if you need '
                'to change a record.',
          ),
          const SizedBox(height: 16),
        ],
        if (state.failure != null) ...[
          NoticeBanner(message: state.failure!.message, isError: true),
          const SizedBox(height: 16),
        ],
        SectionCard(
          title: 'Domain checks (${state.checks.length})',
          subtitle:
              'Showing ${visible.length} of '
              '${state.checks.length} recorded checks. Search '
              'applies to the loaded checks.',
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
                      onPressed: () =>
                          showRecordEmailDomainCheck(context, canView: true),
                      icon: const Icon(Icons.add_outlined),
                      label: const Text('Record domain check'),
                    ),
                  OutlinedButton.icon(
                    onPressed: state.loading
                        ? null
                        : () => ref
                              .read(emailDomainChecksProvider.notifier)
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
                  labelText: 'Search domain checks',
                  hintText: 'Domain, status or notes',
                  prefixIcon: Icon(Icons.search_outlined),
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 16),
              if (state.checks.isEmpty)
                _EmptyChecks(canManage: canManage)
              else if (visible.isEmpty)
                const Text(
                  'No loaded domain checks match this search. '
                  'Clear the search to see every recorded '
                  'check.',
                )
              else
                for (final check in visible)
                  _CheckCard(check: check, canManage: canManage),
            ],
          ),
        ),
        if (state.checklist.isNotEmpty) ...[
          const SizedBox(height: 16),
          SectionCard(
            title: 'Checklist',
            subtitle:
                'Provided by the server. Recording a status '
                'does not change DNS or send mail.',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final item in state.checklist)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.check_circle_outline, size: 20),
                        const SizedBox(width: 10),
                        Expanded(child: Text(item)),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _EmptyChecks extends StatelessWidget {
  const _EmptyChecks({required this.canManage});
  final bool canManage;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('No email domain checks yet', style: theme.textTheme.titleMedium),
        const SizedBox(height: 4),
        Text(
          canManage
              ? 'Record the SPF, DKIM and DMARC status an '
                    'operator has confirmed for a sending '
                    'domain. The record is not a live '
                    'verification and changes no DNS.'
              : 'This workspace has no recorded domain checks '
                    'yet. A user with '
                    'email_domain_checks.manage can record one.',
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        if (canManage) ...[
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: () => showRecordEmailDomainCheck(context, canView: true),
            icon: const Icon(Icons.add_outlined),
            label: const Text('Record domain check'),
          ),
        ],
      ],
    );
  }
}

class _CheckCard extends StatelessWidget {
  const _CheckCard({required this.check, required this.canManage});
  final EmailDomainCheck check;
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
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(check.domain, style: theme.textTheme.titleMedium),
                ),
                const SizedBox(width: 12),
                Chip(
                  visualDensity: VisualDensity.compact,
                  label: Text('${check.configuredCount}/3 configured'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _ProtocolChip(protocol: 'SPF', status: check.spfStatus),
                _ProtocolChip(protocol: 'DKIM', status: check.dkimStatus),
                _ProtocolChip(protocol: 'DMARC', status: check.dmarcStatus),
              ],
            ),
            const SizedBox(height: 12),
            Text(check.notes ?? 'No notes'),
            const SizedBox(height: 8),
            Wrap(
              spacing: 16,
              runSpacing: 4,
              children: [
                Text(
                  check.checkedAt == null
                      ? 'Not checked yet'
                      : 'Checked ${Fmt.dateTime(check.checkedAt)}',
                  style: muted,
                ),
                Text('Updated ${Fmt.dateTime(check.updatedAt)}', style: muted),
              ],
            ),
            if (canManage) ...[
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: () => showRecordEmailDomainCheck(
                      context,
                      canView: true,
                      existing: check,
                    ),
                    icon: const Icon(Icons.edit_outlined),
                    label: const Text('Edit'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => showDeleteEmailDomainCheck(context, check),
                    icon: const Icon(Icons.delete_outline),
                    label: const Text('Delete'),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ProtocolChip extends StatelessWidget {
  const _ProtocolChip({required this.protocol, required this.status});
  final String protocol;
  final String status;

  @override
  Widget build(BuildContext context) {
    return Chip(
      visualDensity: VisualDensity.compact,
      label: Text('$protocol: ${emailDomainCheckStatusLabel(status)}'),
    );
  }
}
