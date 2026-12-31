import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/crm_leads/domain/entities/lead_subresources.dart';
import 'package:leadtend_app/features/crm_leads/domain/usecases/leads_usecases.dart';
import 'package:leadtend_app/features/crm_leads/presentation/controllers/leads_controller.dart';
import 'package:leadtend_app/features/crm_leads/presentation/widgets/lead_completion_actions.dart';
import 'package:leadtend_app/features/crm_leads/presentation/widgets/lead_detail_depth.dart';
import 'package:leadtend_app/features/crm_leads/presentation/widgets/lead_negotiation_depth.dart';
import 'package:leadtend_app/features/crm_leads/presentation/widgets/lead_subresource_actions.dart';
import 'package:material_ui/material_ui.dart';

/// Permission-gated lead subresource sections (reads + safe writes) for the lead detail
/// page. A section is built (and its provider watched, so its request
/// fired) only when the session holds the exact backend permission for
/// that endpoint. Customers hold none of these and see nothing here;
/// the backend RBAC/RLS remains the security boundary.
class LeadSubresourceSections extends StatelessWidget {
  const LeadSubresourceSections({
    super.key,
    required this.leadId,
    required this.capabilities,
  });

  final String leadId;
  final Capabilities capabilities;

  @override
  Widget build(BuildContext context) {
    final sections = <Widget>[
      if (capabilities.has(Perm.intelligenceView)) _BriefSection(leadId),
      if (capabilities.has(Perm.intelligenceView))
        _IntelligenceSection(leadId, capabilities),
      if (capabilities.has(Perm.negotiationView))
        _NegotiationSection(leadId, capabilities),
      if (capabilities.has(Perm.aiDraftsView))
        _DraftsSection(leadId, capabilities),
      if (capabilities.has(Perm.proposalsView))
        _ProposalsSection(leadId, capabilities),
      if (capabilities.has(Perm.serviceMatchesView))
        _ServiceMatchesSection(leadId),
      if (capabilities.has(Perm.leadAiFieldsView))
        _AnalysisPointsSection(leadId, capabilities),
      if (capabilities.has(Perm.aiAnalysisView))
        _AnalysisJobsSection(leadId, capabilities),
      if (capabilities.has(Perm.competitorsView))
        _CompetitorsSection(leadId, capabilities),
      if (capabilities.has(Perm.tagsView)) _TagsSection(leadId, capabilities),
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

/// Shared async shell: honest loading / error-with-retry / data.
class _AsyncSection<T> extends ConsumerWidget {
  const _AsyncSection({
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
  Widget build(BuildContext context, WidgetRef ref) {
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

class _EmptyLine extends StatelessWidget {
  const _EmptyLine(this.message);
  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          Icons.info_outline,
          size: 18,
          color: theme.colorScheme.onSurfaceVariant,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            message,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }
}

class _ChipWrap extends StatelessWidget {
  const _ChipWrap(this.values);
  final List<String> values;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 12,
      runSpacing: 12,
      children: [for (final value in values) Chip(label: Text(value))],
    );
  }
}

class _LabelledList extends StatelessWidget {
  const _LabelledList(this.label, this.values);
  final String label;
  final List<String> values;

  @override
  Widget build(BuildContext context) {
    if (values.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: theme.textTheme.labelLarge),
          const SizedBox(height: 6),
          _ChipWrap(values),
        ],
      ),
    );
  }
}

class _BriefSection extends ConsumerWidget {
  const _BriefSection(this.leadId);
  final String leadId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return _AsyncSection<LeadBrief>(
      title: 'Brief & next best action',
      subtitle: 'Aggregated by the server from real lead state',
      value: ref.watch(leadBriefProvider(leadId)),
      onRetry: () => ref.invalidate(leadBriefProvider(leadId)),
      builder: (brief) {
        final action = brief.nextBestAction;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (action.title != null)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.bolt_outlined),
                title: Text(action.title!),
                subtitle: Text(
                  [
                    if (action.detail != null) action.detail!,
                    if (action.priority != null)
                      'Priority ${Fmt.humanize(action.priority)}',
                    if (action.dueAt != null)
                      'Due ${Fmt.dateTime(action.dueAt)}',
                  ].join('\n'),
                ),
                trailing: StatusChip(status: action.stage),
              ),
            DetailRows(
              rows: [
                ('Drafts awaiting approval', '${brief.awaitingApprovalDrafts}'),
                ('Open tasks', '${brief.openTaskCount}'),
                ('Analysis points', '${brief.analysisPointCount}'),
                ('Competitors linked', '${brief.competitorCount}'),
                ('Recent activities', '${brief.recentActivityCount}'),
                (
                  'Latest analysis',
                  brief.latestAnalysisStatus == null
                      ? null
                      : Fmt.humanize(brief.latestAnalysisStatus),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}

class _IntelligenceSection extends ConsumerWidget {
  const _IntelligenceSection(this.leadId, this.capabilities);
  final String leadId;
  final Capabilities capabilities;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return _AsyncSection<LeadIntelligence?>(
      title: 'Intelligence profile',
      value: ref.watch(leadIntelligenceProvider(leadId)),
      onRetry: () => ref.invalidate(leadIntelligenceProvider(leadId)),
      builder: (intel) {
        final canEdit = capabilities.has(Perm.intelligenceUpdate);
        if (intel == null || intel.isEmpty) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _EmptyLine('No intelligence profile for this lead yet.'),
              if (canEdit) ...[
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  key: const Key('intelligence-create-button'),
                  onPressed: () => _editIntelligence(context, ref, intel),
                  icon: const Icon(Icons.add),
                  label: const Text('Create profile'),
                ),
              ],
            ],
          );
        }
        final revenue =
            intel.revenueMinUsd == null && intel.revenueMaxUsd == null
            ? null
            : '${Fmt.moneyUsd(intel.revenueMinUsd)} – '
                  '${Fmt.moneyUsd(intel.revenueMaxUsd)}'
                  '${intel.revenueBasis == null ? '' : ' (${intel.revenueBasis})'}';
        final team = intel.teamSizeMin == null && intel.teamSizeMax == null
            ? null
            : '${intel.teamSizeMin ?? '—'}–${intel.teamSizeMax ?? '—'}'
                  '${intel.teamSizeBasis == null ? '' : ' (${intel.teamSizeBasis})'}';
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (intel.summary != null) ...[
              SelectableText(intel.summary!),
              const SizedBox(height: 12),
            ],
            _LabelledList('Needs', intel.needs),
            _LabelledList('Pain points', intel.painPoints),
            _LabelledList('Recommended services', intel.recommendedServices),
            _LabelledList('Skills', intel.skills),
            _LabelledList('Capabilities', intel.capabilities),
            DetailRows(
              rows: [
                (
                  'Overall confidence',
                  intel.overallConfidence == null
                      ? null
                      : '${intel.overallConfidence}%',
                ),
                ('Revenue potential', revenue),
                ('Team size', team),
                ('Region', intel.region),
                ('Timezone', intel.timezone),
                ('Location notes', intel.locationNotes),
                ('Talk track', intel.talkTrack),
                ('Objection handling', intel.objectionHandling),
                ('Evidence citations', '${intel.evidenceCount}'),
                ('Source', Fmt.humanize(intel.source)),
                ('Updated', Fmt.dateTime(intel.updatedAt)),
              ],
            ),
            if (canEdit) ...[
              const SizedBox(height: 10),
              OutlinedButton.icon(
                key: const Key('intelligence-edit-button'),
                onPressed: () => _editIntelligence(context, ref, intel),
                icon: const Icon(Icons.edit_outlined),
                label: const Text('Edit profile'),
              ),
            ],
          ],
        );
      },
    );
  }

  /// Full-profile upsert (`intelligence.update`): the
  /// dialog echoes the current server profile so unedited
  /// fields survive the PUT.
  Future<void> _editIntelligence(
    BuildContext context,
    WidgetRef ref,
    LeadIntelligence? current,
  ) async {
    final body = await showIntelligenceEditDialog(context, current: current);
    if (body == null || !context.mounted) return;
    final result = await ref
        .read(leadsRepositoryProvider)
        .upsertIntelligence(leadId, body);
    if (!context.mounted) return;
    result.fold((_) {
      showSnack(context, 'Intelligence profile saved.');
      ref.invalidate(leadIntelligenceProvider(leadId));
    }, (failure) => showSnack(context, failure.message));
  }
}

class _NegotiationSection extends ConsumerWidget {
  const _NegotiationSection(this.leadId, this.capabilities);
  final String leadId;
  final Capabilities capabilities;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(leadNegotiationProvider(leadId));
    final history = ref.watch(leadNegotiationHistoryProvider(leadId));
    final events = ref.watch(leadNegotiationEventsProvider(leadId));
    return _AsyncSection<NegotiationState?>(
      title: 'Negotiation',
      value: state,
      onRetry: () {
        ref.invalidate(leadNegotiationProvider(leadId));
        ref.invalidate(leadNegotiationHistoryProvider(leadId));
        ref.invalidate(leadNegotiationEventsProvider(leadId));
      },
      builder: (negotiation) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (negotiation == null)
              const _EmptyLine('Negotiation has not started for this lead.')
            else ...[
              Wrap(
                spacing: 12,
                runSpacing: 12,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  StatusChip(status: negotiation.stage),
                  Text('Since ${Fmt.dateTime(negotiation.stageChangedAt)}'),
                ],
              ),
              const SizedBox(height: 8),
              DetailRows(
                rows: [
                  ('Next action', negotiation.nextAction),
                  (
                    'Next action due',
                    negotiation.nextActionDueAt == null
                        ? null
                        : Fmt.dateTime(negotiation.nextActionDueAt),
                  ),
                  ('Notes', negotiation.notes),
                ],
              ),
            ],
            const SizedBox(height: 12),
            EditNegotiationButton(
              leadId: leadId,
              current: negotiation,
              capabilities: capabilities,
            ),
            const SizedBox(height: 12),
            Text(
              'Stage history',
              style: Theme.of(context).textTheme.labelLarge,
            ),
            const SizedBox(height: 6),
            history.when(
              data: (items) => items.isEmpty
                  ? const _EmptyLine('No stage changes recorded.')
                  : Column(
                      children: [
                        for (final entry in items)
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            dense: true,
                            leading: const Icon(Icons.swap_horiz_outlined),
                            title: Text(
                              '${Fmt.humanize(entry.fromStage)} → '
                              '${Fmt.humanize(entry.toStage)}',
                            ),
                            subtitle: Text(
                              [
                                Fmt.dateTime(entry.createdAt),
                                if (entry.reason != null) entry.reason!,
                              ].join(' · '),
                            ),
                          ),
                      ],
                    ),
              loading: () => const LinearProgressIndicator(),
              error: (error, _) => _EmptyLine(
                error is Failure
                    ? error.message
                    : 'Could not load stage history.',
              ),
            ),
            const SizedBox(height: 12),
            Text('Events', style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 6),
            events.when(
              data: (items) => items.isEmpty
                  ? const _EmptyLine('No negotiation events recorded.')
                  : Column(
                      children: [
                        for (final event in items)
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            dense: true,
                            leading: const Icon(Icons.forum_outlined),
                            title: SelectableText(event.body),
                            subtitle: Text(
                              '${Fmt.humanize(event.kind)} · '
                              '${Fmt.humanize(event.actorType)} · '
                              '${Fmt.dateTime(event.createdAt)}',
                            ),
                          ),
                      ],
                    ),
              loading: () => const LinearProgressIndicator(),
              error: (error, _) => _EmptyLine(
                error is Failure
                    ? error.message
                    : 'Could not load negotiation events.',
              ),
            ),
            NegotiationDepth(leadId: leadId, capabilities: capabilities),
          ],
        );
      },
    );
  }
}

class _DraftsSection extends ConsumerWidget {
  const _DraftsSection(this.leadId, this.capabilities);
  final String leadId;
  final Capabilities capabilities;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return _AsyncSection<List<MessageDraft>>(
      title: 'Message drafts',
      subtitle: 'Approval never sends — sending is a separate action',
      value: ref.watch(leadDraftsProvider(leadId)),
      onRetry: () => ref.invalidate(leadDraftsProvider(leadId)),
      builder: (drafts) {
        if (drafts.isEmpty) {
          return const _EmptyLine('No message drafts for this lead yet.');
        }
        final awaiting = awaitingApprovalCount(drafts);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (awaiting > 0) ...[
              NoticeBanner(
                message:
                    '$awaiting of ${drafts.length} draft(s) '
                    'awaiting approval.',
              ),
              const SizedBox(height: 10),
            ],
            for (final draft in drafts)
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                leading: const Icon(Icons.drafts_outlined),
                title: Text(
                  draft.subject ?? '${Fmt.humanize(draft.channel)} draft',
                ),
                subtitle: Text(
                  '${Fmt.humanize(draft.channel)} · '
                  '${Fmt.dateTime(draft.createdAt)} · '
                  '${Fmt.humanize(draft.generationSource)}',
                ),
                trailing: StatusChip(status: draft.status),
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: SelectableText(draft.body),
                  ),
                  const SizedBox(height: 10),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: DraftActions(
                      leadId: leadId,
                      draft: draft,
                      capabilities: capabilities,
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
              ),
          ],
        );
      },
    );
  }
}

class _ProposalsSection extends ConsumerWidget {
  const _ProposalsSection(this.leadId, this.capabilities);
  final String leadId;
  final Capabilities capabilities;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return _AsyncSection<List<ProposalDraft>>(
      title: 'Proposals',
      value: ref.watch(leadProposalsProvider(leadId)),
      onRetry: () => ref.invalidate(leadProposalsProvider(leadId)),
      builder: (proposals) {
        if (proposals.isEmpty) {
          return const _EmptyLine('No proposal drafts for this lead yet.');
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final proposal in proposals)
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                leading: const Icon(Icons.description_outlined),
                title: Text(proposal.title ?? 'Untitled proposal'),
                subtitle: Text(
                  'Version ${proposal.version ?? '—'} · '
                  '${Fmt.dateTime(proposal.createdAt)}',
                ),
                trailing: StatusChip(status: proposal.status),
                children: [
                  if (proposal.executiveSummary != null) ...[
                    Align(
                      alignment: Alignment.centerLeft,
                      child: SelectableText(proposal.executiveSummary!),
                    ),
                    const SizedBox(height: 10),
                  ],
                  _LabelledList('Observed needs', proposal.observedNeeds),
                  for (final line in proposal.services)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      leading: const Icon(Icons.miscellaneous_services),
                      title: Text(line.title ?? line.slug ?? 'Service'),
                      subtitle: Text(
                        [
                          if (line.pricingText != null) line.pricingText!,
                          if (line.rationale != null) line.rationale!,
                          if (line.matchScore != null)
                            'Match ${line.matchScore}%',
                        ].join('\n'),
                      ),
                    ),
                  _LabelledList('Approach', proposal.approach),
                  _LabelledList('Next steps', proposal.nextSteps),
                  _LabelledList('Unknowns', proposal.unknowns),
                  DetailRows(
                    rows: [
                      ('Pricing note', proposal.pricingNote),
                      ('Evidence citations', '${proposal.evidenceCount}'),
                      ('Review note', proposal.reviewNote),
                      (
                        'Reviewed',
                        proposal.reviewedAt == null
                            ? null
                            : Fmt.dateTime(proposal.reviewedAt),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        OutlinedButton.icon(
                          onPressed: proposal.id.isEmpty
                              ? null
                              : () =>
                                    _showProposalDetail(context, ref, proposal),
                          icon: const Icon(Icons.refresh_outlined),
                          label: const Text('Refresh draft'),
                        ),
                        OutlinedButton.icon(
                          onPressed: proposal.id.isEmpty
                              ? null
                              : () => _showPrint(context, ref, proposal),
                          icon: const Icon(Icons.print_outlined),
                          label: const Text('Printable version'),
                        ),
                        ProposalActions(
                          leadId: leadId,
                          proposal: proposal,
                          capabilities: capabilities,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
              ),
          ],
        );
      },
    );
  }
}

class _ServiceMatchesSection extends ConsumerWidget {
  const _ServiceMatchesSection(this.leadId);
  final String leadId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return _AsyncSection<ServiceMatches>(
      title: 'Service matches',
      subtitle: 'Deterministic scoring — every point carries a reason',
      value: ref.watch(leadServiceMatchesProvider(leadId)),
      onRetry: () => ref.invalidate(leadServiceMatchesProvider(leadId)),
      builder: (result) {
        if (result.matches.isEmpty) {
          return const _EmptyLine('No service matches computed yet.');
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final match in result.matches)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(
                  match.initialOffer
                      ? Icons.star_outlined
                      : Icons.extension_outlined,
                ),
                title: Text(Fmt.humanize(match.serviceCode)),
                subtitle: Text(match.reasons.join('\n')),
                trailing: match.score == null
                    ? null
                    : StatusChip(status: '${match.score}'),
              ),
            if (result.basis != null) ...[
              const SizedBox(height: 8),
              _EmptyLine(result.basis!),
            ],
          ],
        );
      },
    );
  }
}

class _AnalysisPointsSection extends ConsumerWidget {
  const _AnalysisPointsSection(this.leadId, this.capabilities);
  final String leadId;
  final Capabilities capabilities;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return _AsyncSection<List<AnalysisPoint>>(
      title: 'Analysis',
      value: ref.watch(leadAnalysisPointsProvider(leadId)),
      onRetry: () => ref.invalidate(leadAnalysisPointsProvider(leadId)),
      builder: (points) {
        final canAdd = capabilities.has(Perm.leadAiFieldsUpdate);
        if (points.isEmpty) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _EmptyLine('No analysis points for this lead yet.'),
              if (canAdd) ...[
                const SizedBox(height: 10),
                _addPointButton(context, ref),
              ],
            ],
          );
        }
        final grouped = groupAnalysisPoints(points);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final entry in grouped.entries) ...[
              Text(
                Fmt.humanize(entry.key),
                style: Theme.of(context).textTheme.labelLarge,
              ),
              const SizedBox(height: 6),
              for (final point in entry.value)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  dense: true,
                  leading: const Icon(Icons.psychology_outlined),
                  title: SelectableText(point.text),
                  subtitle: Text(
                    [
                      if (point.confidence != null)
                        'Confidence ${point.confidence}%',
                      if (point.evidence != null) point.evidence!,
                      if (point.source != null) Fmt.humanize(point.source),
                    ].join(' · '),
                  ),
                  // Delete (fields.lead.ai.update):
                  // confirm first; server refusal verbatim.
                  trailing:
                      capabilities.has(Perm.leadAiFieldsUpdate) &&
                          point.id.isNotEmpty
                      ? IconButton(
                          tooltip: 'Delete analysis point',
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () async {
                            final confirmed = await confirmDialog(
                              context,
                              title: 'Delete this analysis point?',
                              message:
                                  'The point is removed from this '
                                  'lead. This cannot be undone.',
                              confirmLabel: 'Delete',
                              destructive: true,
                            );
                            if (!confirmed || !context.mounted) return;
                            final result = await ref
                                .read(leadsRepositoryProvider)
                                .deleteAnalysisPoint(leadId, point.id);
                            if (!context.mounted) return;
                            result.fold((_) {
                              showSnack(context, 'Analysis point deleted.');
                              ref.invalidate(
                                leadAnalysisPointsProvider(leadId),
                              );
                            }, (f) => showSnack(context, f.message));
                          },
                        )
                      : null,
                ),
              const SizedBox(height: 8),
            ],
            if (canAdd) _addPointButton(context, ref),
          ],
        );
      },
    );
  }

  Widget _addPointButton(BuildContext context, WidgetRef ref) =>
      OutlinedButton.icon(
        key: const Key('analysis-point-add-button'),
        onPressed: () async {
          final draft = await showAddAnalysisPointDialog(context);
          if (draft == null || !context.mounted) return;
          final result = await ref
              .read(leadsRepositoryProvider)
              .createAnalysisPoint(
                leadId,
                kind: draft.kind,
                text: draft.text,
                evidence: draft.evidence,
                confidence: draft.confidence,
              );
          if (!context.mounted) return;
          result.fold((_) {
            showSnack(context, 'Analysis point added.');
            ref.invalidate(leadAnalysisPointsProvider(leadId));
          }, (failure) => showSnack(context, failure.message));
        },
        icon: const Icon(Icons.add),
        label: const Text('Add analysis point'),
      );
}

class _AnalysisJobsSection extends ConsumerWidget {
  const _AnalysisJobsSection(this.leadId, this.capabilities);
  final String leadId;
  final Capabilities capabilities;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return _AsyncSection<List<AnalysisJob>>(
      title: 'Analysis jobs',
      value: ref.watch(leadAnalysisJobsProvider(leadId)),
      onRetry: () => ref.invalidate(leadAnalysisJobsProvider(leadId)),
      builder: (jobs) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (jobs.isEmpty)
              const _EmptyLine('No analysis jobs have run for this lead.'),
            for (final job in jobs)
              ListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                leading: Icon(
                  job.isRunning
                      ? Icons.hourglass_top_outlined
                      : Icons.task_alt_outlined,
                ),
                title: Text(Fmt.humanize(job.status)),
                subtitle: Text(
                  [
                    Fmt.dateTime(job.createdAt),
                    if (job.attempts != null)
                      'Attempt ${job.attempts}/${job.maxAttempts ?? '—'}',
                    if (job.model != null) job.model!,
                    if (job.lastError != null) job.lastError!,
                  ].join(' · '),
                ),
                trailing: StatusChip(status: job.status),
                // Job detail: fetched only on tap; this
                // section already requires ai.analysis.view.
                onTap: job.id.isEmpty
                    ? null
                    : () => showAnalysisJobDetail(
                        context,
                        ref.read(leadsRepositoryProvider),
                        job.id,
                      ),
              ),
            const SizedBox(height: 10),
            RunAnalysisButton(
              leadId: leadId,
              hasJobs: jobs.isNotEmpty,
              hasRunningJob: jobs.any((job) => job.isRunning),
              capabilities: capabilities,
            ),
          ],
        );
      },
    );
  }
}

class _CompetitorsSection extends ConsumerWidget {
  const _CompetitorsSection(this.leadId, this.capabilities);
  final String leadId;
  final Capabilities capabilities;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return _AsyncSection<List<CompetitorLink>>(
      title: 'Competitors & similar businesses',
      value: ref.watch(leadCompetitorsProvider(leadId)),
      onRetry: () => ref.invalidate(leadCompetitorsProvider(leadId)),
      builder: (links) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (links.isEmpty)
              const _EmptyLine(
                'No competitor or similar-business links recorded.',
              ),
            for (final link in links)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.storefront_outlined),
                title: Text(link.otherBusinessName),
                subtitle: Text(
                  [
                    Fmt.humanize(link.relation),
                    if (link.otherCategory != null) link.otherCategory!,
                    if (link.otherCity != null) link.otherCity!,
                    if (link.confidence != null)
                      'Confidence ${link.confidence}%',
                    if (link.evidenceNote != null &&
                        link.evidenceNote!.isNotEmpty)
                      link.evidenceNote!,
                  ].join(' · '),
                ),
                trailing: capabilities.has(Perm.competitorsManage)
                    ? IconButton(
                        tooltip: 'Unlink ${link.otherBusinessName}',
                        icon: const Icon(Icons.link_off_outlined),
                        onPressed: () => unlinkCompetitor(
                          context,
                          ref,
                          leadId: leadId,
                          link: link,
                        ),
                      )
                    : null,
              ),
            const SizedBox(height: 10),
            LinkCompetitorButton(leadId: leadId, capabilities: capabilities),
          ],
        );
      },
    );
  }
}

class _TagsSection extends ConsumerWidget {
  const _TagsSection(this.leadId, this.capabilities);
  final String leadId;
  final Capabilities capabilities;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return _AsyncSection<List<LeadTag>>(
      title: 'Tags',
      value: ref.watch(leadTagsProvider(leadId)),
      onRetry: () => ref.invalidate(leadTagsProvider(leadId)),
      builder: (tags) {
        final canAssign = capabilities.has(Perm.tagsAssign);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (tags.isEmpty)
              const _EmptyLine('No tags assigned to this lead.')
            else
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  for (final tag in tags)
                    Chip(
                      label: Text(
                        tag.leadCount == null
                            ? tag.name
                            : '${tag.name} (${tag.leadCount})',
                      ),
                      onDeleted: canAssign
                          ? () => removeLeadTag(
                              context,
                              ref,
                              leadId: leadId,
                              tag: tag,
                            )
                          : null,
                    ),
                ],
              ),
            const SizedBox(height: 10),
            AssignTagButton(
              leadId: leadId,
              assigned: tags,
              capabilities: capabilities,
            ),
          ],
        );
      },
    );
  }
}

/// Fresh single-draft fetch (`GET /proposal-drafts/{id}`,
/// proposals.view — this section already requires that key, so
/// without it nothing here renders or fetches). The dialog
/// shows the server record, never just the list row; a
/// refusal (including a scope 404) shows verbatim. Approval
/// semantics are untouched — nothing is sent.
Future<void> _showProposalDetail(
  BuildContext context,
  WidgetRef ref,
  ProposalDraft proposal,
) async {
  final result = await ref
      .read(leadsRepositoryProvider)
      .proposalDraft(proposal.id);
  if (!context.mounted) return;
  final fresh = result.valueOrNull;
  if (fresh == null) {
    showSnack(context, result.failureOrNull!.message);
    return;
  }
  String? joined(List<String> values) =>
      values.isEmpty ? null : values.join('\n• ');
  final rows = <(String, String?)>[
    ('Status', fresh.status),
    ('Version', fresh.version?.toString()),
    ('Executive summary', fresh.executiveSummary),
    ('Observed needs', joined(fresh.observedNeeds)),
    (
      'Services',
      fresh.services.isEmpty
          ? null
          : fresh.services
                .map(
                  (line) => [
                    line.title ?? line.slug ?? 'Service',
                    if (line.pricingText != null) line.pricingText!,
                    if (line.rationale != null) line.rationale!,
                    if (line.evidence != null) 'Evidence: ${line.evidence}',
                    if (line.matchScore != null) 'Match ${line.matchScore}%',
                    if (line.approvedMinUsd != null ||
                        line.approvedMaxUsd != null)
                      'Approved range: ${line.approvedMinUsd ?? '—'}'
                          '–${line.approvedMaxUsd ?? '—'} USD',
                  ].join(' · '),
                )
                .join('\n• '),
    ),
    ('Approach', joined(fresh.approach)),
    ('Next steps', joined(fresh.nextSteps)),
    ('Unknowns', joined(fresh.unknowns)),
    (
      'Evidence citations',
      fresh.evidenceCitations.isEmpty
          ? null
          : fresh.evidenceCitations
                .map(
                  (citation) =>
                      citation.str('label') ??
                      citation.str('source') ??
                      citation.str('text') ??
                      citation.toString(),
                )
                .join('\n• '),
    ),
    ('Pricing note', fresh.pricingNote),
    ('Generation source', fresh.generationSource),
    ('Model', fresh.model),
    ('Prompt version', fresh.promptVersion),
    ('Based on', fresh.basedOn),
    ('Review note', fresh.reviewNote),
    ('Reviewed by', fresh.reviewedBy),
    (
      'Reviewed',
      fresh.reviewedAt == null ? null : Fmt.dateTime(fresh.reviewedAt),
    ),
    ('Created', Fmt.dateTime(fresh.createdAt)),
    ('Updated', fresh.updatedAt == null ? null : Fmt.dateTime(fresh.updatedAt)),
    ('Draft ID', fresh.id.isEmpty ? null : fresh.id),
    ('Lead ID', fresh.leadId),
  ];
  await showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(fresh.title ?? 'Proposal draft'),
      content: SizedBox(
        width: 640,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final (label, value) in rows)
                if (value != null && value.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: SelectableText('$label: $value'),
                  ),
            ],
          ),
        ),
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
      ],
    ),
  );
}

/// Printable proposal (`GET /proposal-drafts/{id}/print`,
/// proposals.view — this section already requires that key).
/// Fetched only on tap; the HTML is shown as readable text with
/// the verbatim source copyable. Nothing is sent anywhere.
Future<void> _showPrint(
  BuildContext context,
  WidgetRef ref,
  ProposalDraft proposal,
) async {
  final result = await ref
      .read(leadsRepositoryProvider)
      .printProposal(proposal.id);
  if (!context.mounted) return;
  final html = result.valueOrNull;
  if (html == null) {
    showSnack(context, result.failureOrNull!.message);
    return;
  }
  await showDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Printable proposal'),
      content: SizedBox(
        width: 640,
        child: SingleChildScrollView(
          child: SelectableText(htmlToPlainText(html)),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: html));
            if (context.mounted) {
              showSnack(context, 'Printable HTML copied.');
            }
          },
          child: const Text('Copy HTML'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Close'),
        ),
      ],
    ),
  );
}

/// Minimal, honest HTML-to-text for the print rendering: block
/// tags become line breaks, other tags drop, the common entities
/// decode. The verbatim HTML stays available via Copy HTML.
String htmlToPlainText(String html) {
  var text = html
      .replaceAll(RegExp(r'<(script|style)[^>]*>.*?</\1>', dotAll: true), '')
      .replaceAll(RegExp(r'<br\s*/?>'), '\n')
      .replaceAll(RegExp(r'</(p|div|li|h[1-6]|tr|section)>'), '\n')
      .replaceAll(RegExp(r'<li[^>]*>'), '• ')
      .replaceAll(RegExp(r'<[^>]+>'), '');
  const entities = {
    '&amp;': '&',
    '&lt;': '<',
    '&gt;': '>',
    '&quot;': '"',
    '&#39;': "'",
    '&nbsp;': ' ',
  };
  entities.forEach((entity, value) => text = text.replaceAll(entity, value));
  return text
      .split('\n')
      .map((line) => line.trim())
      .where((line) => line.isNotEmpty)
      .join('\n');
}
