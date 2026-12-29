import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/crm_leads/domain/entities/lead_subresources.dart';
import 'package:leadtend_app/features/crm_leads/presentation/controllers/leads_controller.dart';
import 'package:leadtend_app/features/crm_leads/presentation/widgets/lead_subresource_actions.dart';
import 'package:material_ui/material_ui.dart';

/// Lead intelligence & sharing sections (wave 44): next best action,
/// context export, shareable analysis link, analysis coverage.
///
/// Each section is built — and its request fired — only when the
/// session holds the exact backend permission (`intelligence.view`,
/// `leads.share_analysis`, `ai.analysis.view` /
/// `analysis_coverage.manage`). Customers hold none and see nothing.
/// Creating a share link sends nothing to anyone; it only returns a
/// link staff may copy. The backend RBAC/RLS is the boundary.
class LeadIntelligenceSections extends StatelessWidget {
  const LeadIntelligenceSections({
    super.key,
    required this.leadId,
    required this.capabilities,
  });

  final String leadId;
  final Capabilities capabilities;

  @override
  Widget build(BuildContext context) {
    final sections = <Widget>[
      if (capabilities.has(Perm.intelligenceView))
        _NextBestActionSection(leadId),
      if (capabilities.has(Perm.intelligenceView))
        _ContextExportSection(leadId),
      if (capabilities.has(Perm.leadsShareAnalysis))
        _ShareableAnalysisSection(leadId),
      if (capabilities.hasAny(const [
        Perm.aiAnalysisView,
        Perm.analysisCoverageManage,
      ]))
        _AnalysisCoverageSection(leadId, capabilities),
    ];
    if (sections.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final section in sections) ...[
          const SizedBox(height: 16),
          section,
        ],
      ],
    );
  }
}

class _SectionShell<T> extends StatelessWidget {
  const _SectionShell({
    required this.title,
    this.subtitle,
    required this.value,
    required this.onRetry,
    required this.builder,
  });

  final String title;
  final String? subtitle;
  final AsyncValue<T> value;
  final VoidCallback onRetry;
  final Widget Function(T data) builder;

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      title: title,
      subtitle: subtitle,
      child: value.when(
        data: builder,
        loading: () => const Padding(
          padding: EdgeInsets.symmetric(vertical: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              LinearProgressIndicator(),
              SizedBox(height: 10),
              Text('Loading…'),
            ],
          ),
        ),
        error: (error, _) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            NoticeBanner(
              message: error is Failure
                  ? error.message
                  : 'Could not load this section.',
              isError: true,
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('Try again'),
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> _copy(BuildContext context, String text, String what) async {
  await Clipboard.setData(ClipboardData(text: text));
  if (!context.mounted) return;
  showSnack(context, '$what copied. Nothing was sent.');
}

class _NextBestActionSection extends ConsumerWidget {
  const _NextBestActionSection(this.leadId);
  final String leadId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return _SectionShell<NextBestAction>(
      title: 'Next best action',
      subtitle: 'Rule-based, computed by the server from real lead state',
      value: ref.watch(leadNextBestActionProvider(leadId)),
      onRetry: () => ref.invalidate(leadNextBestActionProvider(leadId)),
      builder: (action) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.bolt_outlined),
            title: Text(action.title ?? 'No action suggested'),
            subtitle: Text(
              [
                if (action.detail != null) action.detail!,
                if (action.priority != null)
                  'Priority ${Fmt.humanize(action.priority)}',
                if (action.dueAt != null) 'Due ${Fmt.dateTime(action.dueAt)}',
              ].join('\n'),
            ),
            trailing: StatusChip(status: action.stage),
          ),
          if (action.code != null)
            Text(
              'Code: ${action.code}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
        ],
      ),
    );
  }
}

/// Context export loads only on explicit tap (heavy payload) and is
/// shown/copied verbatim as the server returns it.
class _ContextExportSection extends ConsumerStatefulWidget {
  const _ContextExportSection(this.leadId);
  final String leadId;

  @override
  ConsumerState<_ContextExportSection> createState() =>
      _ContextExportSectionState();
}

class _ContextExportSectionState extends ConsumerState<_ContextExportSection> {
  LeadContextExport? _export;
  Failure? _failure;
  bool _loading = false;
  int _generation = 0;

  @override
  void didUpdateWidget(_ContextExportSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.leadId != widget.leadId) {
      _generation++;
      _export = null;
      _failure = null;
      _loading = false;
    }
  }

  Future<void> _load() async {
    final generation = ++_generation;
    setState(() {
      _loading = true;
      _failure = null;
    });
    final result = await ref
        .read(leadsRepositoryProvider)
        .contextExport(widget.leadId);
    // Stale-response guard: lead changed while loading.
    if (!mounted || generation != _generation) return;
    setState(() {
      _loading = false;
      _export = result.valueOrNull;
      _failure = result.failureOrNull;
    });
  }

  @override
  Widget build(BuildContext context) {
    final export = _export;
    return SectionCard(
      title: 'Context export',
      subtitle: 'Agent-ready JSON, exactly as the server returns it',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_failure != null) ...[
            NoticeBanner(message: _failure!.message, isError: true),
            const SizedBox(height: 10),
          ],
          if (export == null)
            OutlinedButton.icon(
              onPressed: _loading ? null : _load,
              icon: const Icon(Icons.download_outlined),
              label: Text(_loading ? 'Loading…' : 'Load context export'),
            )
          else ...[
            DetailRows(
              rows: [
                ('Export version', export.exportVersion),
                ('Exported', Fmt.dateTime(export.exportedAt)),
                ('Service slugs', '${export.serviceSlugs.length}'),
                (
                  'Drafts awaiting approval',
                  '${export.brief.awaitingApprovalDrafts}',
                ),
                ('Open tasks', '${export.brief.openTaskCount}'),
                ('Analysis points', '${export.brief.analysisPointCount}'),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                OutlinedButton.icon(
                  onPressed: () => _copy(
                    context,
                    const JsonEncoder.withIndent('  ').convert(export.fields),
                    'Context export JSON',
                  ),
                  icon: const Icon(Icons.copy_outlined),
                  label: const Text('Copy JSON'),
                ),
                OutlinedButton.icon(
                  onPressed: _loading ? null : _load,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Reload'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ExpansionTile(
              tilePadding: EdgeInsets.zero,
              title: const Text('View JSON'),
              children: [
                Container(
                  constraints: const BoxConstraints(maxHeight: 320),
                  width: double.infinity,
                  child: SingleChildScrollView(
                    child: SelectableText(
                      const JsonEncoder.withIndent('  ').convert(export.fields),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _ShareableAnalysisSection extends ConsumerStatefulWidget {
  const _ShareableAnalysisSection(this.leadId);
  final String leadId;

  @override
  ConsumerState<_ShareableAnalysisSection> createState() =>
      _ShareableAnalysisSectionState();
}

class _ShareableAnalysisSectionState
    extends ConsumerState<_ShareableAnalysisSection> {
  /// Link returned by create/rotate — the only response carrying
  /// `url_path`. Kept in memory only; never persisted.
  ShareableAnalysisLink? _created;
  int _generation = 0;

  @override
  void didUpdateWidget(_ShareableAnalysisSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.leadId != widget.leadId) {
      _generation++;
      _created = null;
    }
  }

  Future<void> _create({required bool rotate}) async {
    final days = await showDialog<int?>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: Text(rotate ? 'Rotate share link?' : 'Create share link?'),
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(24, 0, 24, 12),
            child: Text(
              'This only creates a link for you to copy. Nothing is '
              'sent or emailed to anyone. The full link is shown '
              'once, right after creation.',
            ),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.of(dialogContext).pop(-1),
            child: const Text('No expiry'),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.of(dialogContext).pop(30),
            child: const Text('Expires in 30 days'),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.of(dialogContext).pop(90),
            child: const Text('Expires in 90 days'),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancel'),
          ),
        ],
      ),
    );
    if (days == null || !mounted) return;
    final generation = _generation;
    final result = await ref
        .read(leadsRepositoryProvider)
        .createShareableAnalysis(
          widget.leadId,
          expiresInDays: days < 0 ? null : days,
        );
    if (!mounted || generation != _generation) return;
    final failure = result.failureOrNull;
    if (failure != null) {
      showSnack(context, failure.message);
      return;
    }
    setState(() => _created = result.valueOrNull);
    ref.invalidate(leadShareableAnalysisProvider(widget.leadId));
    showSnack(context, 'Share link created. Nothing was sent.');
  }

  Future<void> _regenerate() async {
    final confirmed = await confirmLeadAction(
      context,
      title: 'Regenerate report?',
      body:
          'A new report version is generated behind the same link. '
          'Nothing is sent to anyone.',
      confirmLabel: 'Regenerate',
    );
    if (confirmed == null || !mounted) return;
    final generation = _generation;
    final result = await ref
        .read(leadsRepositoryProvider)
        .regenerateShareableAnalysis(widget.leadId);
    if (!mounted || generation != _generation) return;
    final failure = result.failureOrNull;
    if (failure != null) {
      showSnack(context, failure.message);
      return;
    }
    ref.invalidate(leadShareableAnalysisProvider(widget.leadId));
    showSnack(context, 'Report regenerated behind the same link.');
  }

  Future<void> _revoke() async {
    final confirmed = await confirmLeadAction(
      context,
      title: 'Revoke share link?',
      body:
          'The public link stops working immediately. This cannot '
          'be undone; you can create a new link afterwards.',
      confirmLabel: 'Revoke',
      destructive: true,
    );
    if (confirmed == null || !mounted) return;
    final generation = _generation;
    final result = await ref
        .read(leadsRepositoryProvider)
        .revokeShareableAnalysis(widget.leadId);
    if (!mounted || generation != _generation) return;
    final failure = result.failureOrNull;
    if (failure != null) {
      showSnack(context, failure.message);
      return;
    }
    setState(() => _created = null);
    ref.invalidate(leadShareableAnalysisProvider(widget.leadId));
    showSnack(context, 'Share link revoked.');
  }

  @override
  Widget build(BuildContext context) {
    return _SectionShell<ShareableAnalysisLink?>(
      title: 'Shareable analysis',
      subtitle: 'A public report link you copy and share yourself',
      value: ref.watch(leadShareableAnalysisProvider(widget.leadId)),
      onRetry: () =>
          ref.invalidate(leadShareableAnalysisProvider(widget.leadId)),
      builder: (link) {
        final urlPath = _created?.urlPath;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (link == null)
              const Text('No share link has been generated for this lead yet.')
            else
              DetailRows(
                rows: [
                  ('Status', Fmt.humanize(link.status)),
                  ('Report version', '${link.version ?? '—'}'),
                  (
                    'AI narrative',
                    link.generating
                        ? 'Generating (report already shareable)'
                        : Fmt.humanize(link.aiStatus),
                  ),
                  ('Views', '${link.viewCount ?? 0}'),
                  ('Generated', Fmt.dateTime(link.generatedAt)),
                  (
                    'Expires',
                    link.expiresAt == null
                        ? null
                        : Fmt.dateTime(link.expiresAt),
                  ),
                  (
                    'Last viewed',
                    link.lastViewedAt == null
                        ? null
                        : Fmt.dateTime(link.lastViewedAt),
                  ),
                ],
              ),
            if (urlPath != null) ...[
              const SizedBox(height: 12),
              SelectableText(
                urlPath,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 4),
              Text(
                'Copy this now — for security the full link is only '
                'shown at creation.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ] else if (link != null && link.isActive) ...[
              const SizedBox(height: 8),
              Text(
                'The full link is only shown when it is created. '
                'Rotate the link to get a new one you can copy.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
            const SizedBox(height: 12),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                if (urlPath != null)
                  FilledButton.icon(
                    onPressed: () => _copy(context, urlPath, 'Share link'),
                    icon: const Icon(Icons.copy_outlined),
                    label: const Text('Copy link'),
                  ),
                OutlinedButton.icon(
                  onPressed: () => _create(rotate: link?.isActive ?? false),
                  icon: const Icon(Icons.link_outlined),
                  label: Text(
                    link == null
                        ? 'Create share link'
                        : link.isActive
                        ? 'Rotate link'
                        : 'Create new link',
                  ),
                ),
                if (link != null && link.isActive) ...[
                  OutlinedButton.icon(
                    onPressed: _regenerate,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Regenerate report'),
                  ),
                  OutlinedButton.icon(
                    onPressed: _revoke,
                    icon: const Icon(Icons.block_outlined),
                    label: const Text('Revoke link'),
                  ),
                ],
              ],
            ),
          ],
        );
      },
    );
  }
}

class _AnalysisCoverageSection extends ConsumerStatefulWidget {
  const _AnalysisCoverageSection(this.leadId, this.capabilities);
  final String leadId;
  final Capabilities capabilities;

  @override
  ConsumerState<_AnalysisCoverageSection> createState() =>
      _AnalysisCoverageSectionState();
}

class _AnalysisCoverageSectionState
    extends ConsumerState<_AnalysisCoverageSection> {
  int _generation = 0;

  @override
  void didUpdateWidget(_AnalysisCoverageSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.leadId != widget.leadId) _generation++;
  }

  Future<void> _requeue() async {
    final confirmed = await confirmLeadAction(
      context,
      title: 'Requeue analysis?',
      body:
          'This lead jumps the analysis queue with a fresh attempt '
          'budget. The analysis itself runs on the server.',
      confirmLabel: 'Requeue',
    );
    if (confirmed == null || !mounted) return;
    final generation = _generation;
    final result = await ref
        .read(leadsRepositoryProvider)
        .requeueAnalysisCoverage(widget.leadId);
    if (!mounted || generation != _generation) return;
    final failure = result.failureOrNull;
    if (failure != null) {
      showSnack(context, failure.message);
      return;
    }
    if (widget.capabilities.has(Perm.aiAnalysisView)) {
      ref.invalidate(leadAnalysisCoverageProvider(widget.leadId));
    }
    showSnack(context, 'Analysis requeued.');
  }

  @override
  Widget build(BuildContext context) {
    final canView = widget.capabilities.has(Perm.aiAnalysisView);
    final canManage = widget.capabilities.has(Perm.analysisCoverageManage);
    final requeueButton = canManage
        ? OutlinedButton.icon(
            onPressed: _requeue,
            icon: const Icon(Icons.replay_outlined),
            label: const Text('Requeue analysis'),
          )
        : null;
    if (!canView) {
      // Manage-without-view: fetch nothing, honest notice, still able
      // to requeue (the server enforces analysis_coverage.manage).
      return SectionCard(
        title: 'Analysis coverage',
        subtitle: 'Per-lead AI analysis state',
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'You can requeue this lead\'s analysis, but your '
              'session cannot view its coverage state.',
            ),
            if (requeueButton != null) ...[
              const SizedBox(height: 12),
              requeueButton,
            ],
          ],
        ),
      );
    }
    return _SectionShell<LeadAnalysisCoverage?>(
      title: 'Analysis coverage',
      subtitle: 'Per-lead AI analysis state',
      value: ref.watch(leadAnalysisCoverageProvider(widget.leadId)),
      onRetry: () =>
          ref.invalidate(leadAnalysisCoverageProvider(widget.leadId)),
      builder: (coverage) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (coverage == null)
            const Text(
              'Not enqueued yet. The server sweep enqueues missing '
              'leads within a minute.',
            )
          else
            DetailRows(
              rows: [
                ('Status', Fmt.humanize(coverage.status)),
                (
                  'Attempts',
                  '${coverage.attempts ?? 0} of ${coverage.maxAttempts ?? '—'}',
                ),
                ('AI status', Fmt.humanize(coverage.aiStatus)),
                ('Model', coverage.aiModel),
                ('Analysis version', coverage.analysisVersion),
                ('Report stored', coverage.hasReport ? 'Yes' : 'No'),
                (
                  'Sections',
                  coverage.sectionsTotal == null
                      ? null
                      : '${coverage.sectionsOk ?? 0} of '
                            '${coverage.sectionsTotal} complete',
                ),
                ('Last error', coverage.lastError),
                (
                  'Next retry',
                  coverage.nextRetryAt == null
                      ? null
                      : Fmt.dateTime(coverage.nextRetryAt),
                ),
                (
                  'Completed',
                  coverage.completedAt == null
                      ? null
                      : Fmt.dateTime(coverage.completedAt),
                ),
                ('Updated', Fmt.dateTime(coverage.updatedAt)),
              ],
            ),
          if (requeueButton != null) ...[
            const SizedBox(height: 12),
            requeueButton,
          ],
        ],
      ),
    );
  }
}
