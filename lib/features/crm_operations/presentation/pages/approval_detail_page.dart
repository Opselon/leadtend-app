import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/crm_operations/domain/entities/operations.dart';
import 'package:leadtend_app/features/crm_operations/presentation/controllers/operations_controller.dart';
import 'package:leadtend_app/features/crm_operations/presentation/widgets/approval_widgets.dart';
import 'package:material_ui/material_ui.dart';

/// Item detail for one approval draft: full content, lead context,
/// append-only decision history, and approve/reject/edit behind
/// `approvals.decide`. Approval never sends anything.
class ApprovalDetailPage extends ConsumerWidget {
  const ApprovalDetailPage({super.key, required this.kind, required this.id});
  final String kind;
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final capabilities = ref.watch(capabilitiesProvider);
    if (!capabilities.has(Perm.approvalsView)) {
      return const EmptyState(
        icon: Icons.lock_outline,
        title: 'No access',
        message:
            'Viewing approval items requires the approvals.view '
            'permission.',
      );
    }
    final itemRef = ApprovalRef(kind, id);
    final review = ref.watch(approvalReviewProvider(itemRef));
    final canDecide = capabilities.has(Perm.approvalsDecide);

    return review.when(
      data: (data) => _DetailBody(
        review: data,
        canDecide: canDecide,
        canViewLead: capabilities.has(Perm.leadsView),
      ),
      loading: () => const SkeletonList(),
      error: (error, _) => ErrorState(
        failure: error is Failure ? error : UnknownFailure(error.toString()),
        onRetry: () {
          ref.invalidate(approvalReviewProvider(itemRef));
          ref.invalidate(approvalHistoryProvider(itemRef));
        },
      ),
    );
  }
}

class _DetailBody extends ConsumerWidget {
  const _DetailBody({
    required this.review,
    required this.canDecide,
    required this.canViewLead,
  });
  final ApprovalReview review;
  final bool canDecide;
  final bool canViewLead;

  bool get _actionable => canDecide && review.isDecidable;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final content = _ContentCard(review: review);
    final actions = _ActionsCard(
      review: review,
      canDecide: canDecide,
      onDecide: (approve) => _decide(context, ref, approve),
      onEdit: () => _edit(context, ref),
    );
    final contextCard = _ContextCard(review: review, canViewLead: canViewLead);
    final historyCard = _HistoryCard(itemRef: review.ref);

    final body = LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= 1100) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 3,
                child: Column(
                  children: [content, const SizedBox(height: 14), actions],
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                flex: 2,
                child: Column(
                  children: [
                    contextCard,
                    const SizedBox(height: 14),
                    historyCard,
                  ],
                ),
              ),
            ],
          );
        }
        return Column(
          children: [
            contextCard,
            const SizedBox(height: 14),
            content,
            const SizedBox(height: 14),
            actions,
            const SizedBox(height: 14),
            historyCard,
          ],
        );
      },
    );

    // Single-key shortcuts (A approve / R reject / E edit) must
    // never fire while the user is typing: if focus is inside a
    // text field, the keystroke belongs to the field. Dialogs are
    // separate routes and already unreachable from here; this guard
    // keeps any future inline field on this page safe too.
    bool typingInField() {
      var typing = false;
      FocusManager.instance.primaryFocus?.context?.visitAncestorElements((
        element,
      ) {
        if (element.widget is EditableText) {
          typing = true;
          return false;
        }
        return true;
      });
      return typing;
    }

    return CallbackShortcuts(
      bindings: {
        if (_actionable) ...{
          const SingleActivator(LogicalKeyboardKey.keyA): () {
            if (!typingInField()) _decide(context, ref, true);
          },
          const SingleActivator(LogicalKeyboardKey.keyR): () {
            if (!typingInField()) _decide(context, ref, false);
          },
          const SingleActivator(LogicalKeyboardKey.keyE): () {
            if (!typingInField()) _edit(context, ref);
          },
        },
      },
      child: Focus(
        autofocus: true,
        child: RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(approvalReviewProvider(review.ref));
            ref.invalidate(approvalHistoryProvider(review.ref));
          },
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
            children: [
              PageBody(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (context.canPop())
                          IconButton(
                            tooltip: 'Back to approval queue',
                            icon: const Icon(Icons.arrow_back),
                            onPressed: () => context.pop(),
                          ),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                review.businessName,
                                style: theme.textTheme.headlineSmall,
                              ),
                              if (review.title != null)
                                Text(
                                  review.title!,
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Refresh',
                          icon: const Icon(Icons.refresh),
                          onPressed: () {
                            ref.invalidate(approvalReviewProvider(review.ref));
                            ref.invalidate(approvalHistoryProvider(review.ref));
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        StatusChip(status: review.kind),
                        StatusChip(status: review.status),
                        WaitingChip(createdAt: review.createdAt),
                        if (review.version != null)
                          StatusChip(status: 'v${review.version}'),
                        if (review.channel != null)
                          StatusChip(status: review.channel),
                        if (review.origin != null)
                          StatusChip(status: review.origin),
                      ],
                    ),
                    if (_actionable) ...[
                      const SizedBox(height: 8),
                      Text(
                        'Keyboard: A approve · R reject · E edit',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                    const SizedBox(height: 16),
                    body,
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _decide(
    BuildContext context,
    WidgetRef ref,
    bool approve,
  ) async {
    final note = await showApprovalDecisionDialog(
      context,
      approve: approve,
      subject: 'draft for ${review.businessName}',
    );
    if (note == null || !context.mounted) return;
    final repository = ref.read(operationsRepositoryProvider);
    final result = approve
        ? await repository.approve(review.kind, review.id, note: note)
        : await repository.reject(review.kind, review.id, note: note);
    if (!context.mounted) return;
    result.fold((_) {
      showSnack(
        context,
        approve ? 'Approved. Nothing was sent.' : 'Rejected. Nothing was sent.',
      );
      ref.invalidate(approvalReviewProvider(review.ref));
      ref.invalidate(approvalHistoryProvider(review.ref));
      unawaited(ref.read(approvalQueueProvider.notifier).refresh());
      ref.invalidate(approvalAgingProvider);
    }, (failure) => showSnack(context, failure.message));
  }

  Future<void> _edit(BuildContext context, WidgetRef ref) async {
    final repository = ref.read(operationsRepositoryProvider);
    if (review.isProposal) {
      final result = await showDialog<ProposalEditResult>(
        context: context,
        builder: (context) => _EditProposalDialog(
          review: review,
          onSave: ({required title, required content, required pricingNote}) =>
              repository.editProposalDraft(
                review.id,
                title: title,
                content: content,
                pricingNote: pricingNote,
              ),
        ),
      );
      if (result == null || !context.mounted) return;
      unawaited(ref.read(approvalQueueProvider.notifier).refresh());
      if (result.id.isNotEmpty && result.id != review.id) {
        showSnack(
          context,
          'Saved as proposal version ${result.version ?? ''} awaiting '
          'approval. Nothing was sent.',
        );
        context.pushReplacement(
          '/crm/operations/approvals/${ApprovalKind.proposalDraft}/${result.id}',
        );
      } else {
        showSnack(
          context,
          'Proposal updated and awaiting approval. Nothing was sent.',
        );
        ref.invalidate(approvalReviewProvider(review.ref));
        ref.invalidate(approvalHistoryProvider(review.ref));
      }
      return;
    }

    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => _EditMessageDialog(
        review: review,
        onSave: ({required body, subject}) => repository.editMessageDraft(
          review.id,
          body: body,
          subject: subject,
        ),
      ),
    );
    if (saved != true || !context.mounted) return;
    showSnack(
      context,
      'Draft updated and awaiting approval. Nothing was sent.',
    );
    ref.invalidate(approvalReviewProvider(review.ref));
    ref.invalidate(approvalHistoryProvider(review.ref));
    unawaited(ref.read(approvalQueueProvider.notifier).refresh());
  }
}

class _ContextCard extends StatelessWidget {
  const _ContextCard({required this.review, required this.canViewLead});
  final ApprovalReview review;
  final bool canViewLead;

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      title: 'Lead context',
      subtitle: 'Fields returned by the approval-center API',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DetailRows(
            rows: [
              ('Business', review.businessName),
              ('Kind', approvalKindLabel(review.kind)),
              ('Status', Fmt.humanize(review.status)),
              ('Channel', Fmt.humanize(review.channel)),
              ('Origin', Fmt.humanize(review.origin)),
              ('Generated by', Fmt.humanize(review.generationSource)),
              ('Version', review.version == null ? null : 'v${review.version}'),
              ('Created', Fmt.dateTime(review.createdAt)),
              ('Updated', Fmt.dateTime(review.updatedAt)),
              ('Pricing note', review.pricingNote),
              ('Lead ID', review.leadId),
            ],
          ),
          if (canViewLead && review.leadId != null) ...[
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: () => context.push('/crm/leads/${review.leadId}'),
              icon: const Icon(Icons.person_outline),
              label: const Text('View lead'),
            ),
          ],
        ],
      ),
    );
  }
}

class _ContentCard extends StatelessWidget {
  const _ContentCard({required this.review});
  final ApprovalReview review;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SectionCard(
      title: review.isProposal ? 'Proposal draft' : 'Message draft',
      subtitle:
          'Full draft content. Edits are guardrail-checked '
          'server-side; pricing violations are rejected with an error.',
      child: review.isProposal
          ? _ProposalContentView(review: review)
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (review.title != null) ...[
                  Text('Subject', style: theme.textTheme.titleSmall),
                  const SizedBox(height: 4),
                  SelectableText(review.title!),
                  const SizedBox(height: 14),
                ],
                Text('Body', style: theme.textTheme.titleSmall),
                const SizedBox(height: 4),
                if (review.body.isEmpty)
                  const Text('The API returned an empty draft body.')
                else
                  SelectableText(review.body),
              ],
            ),
    );
  }
}

class _ProposalContentView extends StatelessWidget {
  const _ProposalContentView({required this.review});
  final ApprovalReview review;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final content = review.content;
    if (content.isEmpty && review.body.isEmpty) {
      return const Text('The API returned no proposal content.');
    }
    Widget section(String title, List<String> lines) {
      if (lines.isEmpty) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: theme.textTheme.titleSmall),
            const SizedBox(height: 4),
            for (final line in lines)
              Padding(
                padding: const EdgeInsets.only(bottom: 3),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('•  '),
                    Expanded(child: SelectableText(line)),
                  ],
                ),
              ),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (content.executiveSummary != null) ...[
          Text('Executive summary', style: theme.textTheme.titleSmall),
          const SizedBox(height: 4),
          SelectableText(content.executiveSummary!),
          const SizedBox(height: 14),
        ] else if (review.body.isNotEmpty) ...[
          SelectableText(review.body),
          const SizedBox(height: 14),
        ],
        section('Observed needs', content.observedNeeds),
        if (content.services.isNotEmpty) ...[
          Text('Services', style: theme.textTheme.titleSmall),
          const SizedBox(height: 6),
          for (final service in content.services)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    service.str('title') ?? service.str('slug') ?? 'Service',
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (service.str('pricing_text') != null)
                    Text(service.str('pricing_text')!),
                  if (service.integer('approved_min_usd') != null ||
                      service.integer('approved_max_usd') != null)
                    Text(
                      'Approved range: '
                      '${Fmt.moneyUsd(service.integer('approved_min_usd'))}'
                      ' – '
                      '${Fmt.moneyUsd(service.integer('approved_max_usd'))}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  if (service.str('rationale') != null)
                    Text(service.str('rationale')!),
                  if (service.str('evidence') != null)
                    Text(
                      'Evidence: ${service.str('evidence')}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
        ],
        section('Approach', content.approach),
        section('Next steps', content.nextSteps),
        section('Unknowns', content.unknowns),
        if (content.evidenceCitations.isNotEmpty) ...[
          Text('Evidence citations', style: theme.textTheme.titleSmall),
          const SizedBox(height: 4),
          for (final citation in content.evidenceCitations)
            Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: Text(
                '${Fmt.humanize(citation.str('field'))} '
                '(${citation.str('source') ?? 'source unknown'}): '
                '${citation.str('detail') ?? ''}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
        ],
        if (review.pricingNote != null) ...[
          const SizedBox(height: 6),
          NoticeBanner(message: 'Pricing note: ${review.pricingNote}'),
        ],
      ],
    );
  }
}

class _ActionsCard extends StatelessWidget {
  const _ActionsCard({
    required this.review,
    required this.canDecide,
    required this.onDecide,
    required this.onEdit,
  });
  final ApprovalReview review;
  final bool canDecide;
  final void Function(bool approve) onDecide;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      title: 'Decision',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const NoticeBanner(message: approvalNeverSends),
          const SizedBox(height: 14),
          if (!review.isDecidable)
            Text(
              'This draft is ${Fmt.humanize(review.status).toLowerCase()} '
              'and can no longer be decided or edited.',
            )
          else if (!canDecide)
            const Text(
              'Your role can view this draft but not decide it. '
              'Approving, rejecting and editing require the '
              'approvals.decide permission.',
            )
          else
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                FilledButton.icon(
                  onPressed: () => onDecide(true),
                  icon: const Icon(Icons.check),
                  label: const Text('Approve'),
                ),
                OutlinedButton.icon(
                  onPressed: () => onDecide(false),
                  icon: const Icon(Icons.close),
                  label: const Text('Reject'),
                ),
                OutlinedButton.icon(
                  onPressed: onEdit,
                  icon: const Icon(Icons.edit_outlined),
                  label: const Text('Edit draft'),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _HistoryCard extends ConsumerWidget {
  const _HistoryCard({required this.itemRef});
  final ApprovalRef itemRef;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(approvalHistoryProvider(itemRef));
    return SectionCard(
      title: 'Decision history',
      subtitle: 'Append-only audit events from the server',
      child: history.when(
        data: (events) => ApprovalHistoryTimeline(events: events),
        loading: () => const LoadingState(label: 'Loading history…'),
        error: (error, _) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            NoticeBanner(
              isError: true,
              message: error is Failure
                  ? error.message
                  : 'Could not load decision history.',
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: () => ref.invalidate(approvalHistoryProvider(itemRef)),
              icon: const Icon(Icons.refresh),
              label: const Text('Retry history'),
            ),
          ],
        ),
      ),
    );
  }
}

class _EditMessageDialog extends StatefulWidget {
  const _EditMessageDialog({required this.review, required this.onSave});
  final ApprovalReview review;
  final Future<Result<ApprovalReview>> Function({
    required String body,
    String? subject,
  })
  onSave;

  @override
  State<_EditMessageDialog> createState() => _EditMessageDialogState();
}

class _EditMessageDialogState extends State<_EditMessageDialog> {
  late final _subject = TextEditingController(text: widget.review.title);
  late final _body = TextEditingController(text: widget.review.body);
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _subject.dispose();
    _body.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_body.text.trim().isEmpty) {
      setState(() => _error = 'Draft body must not be empty.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final result = await widget.onSave(
      body: _body.text,
      subject: _subject.text,
    );
    if (!mounted) return;
    result.fold(
      (_) => Navigator.of(context).pop(true),
      (failure) => setState(() {
        _busy = false;
        _error = failure.message;
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Edit message draft'),
      content: SizedBox(
        width: 560,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const NoticeBanner(
                message:
                    'Saving returns the draft to awaiting approval. '
                    'The server checks pricing guardrails and rejects '
                    'violations. Nothing is sent.',
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                NoticeBanner(isError: true, message: _error!),
              ],
              const SizedBox(height: 14),
              TextField(
                controller: _subject,
                decoration: const InputDecoration(labelText: 'Subject'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _body,
                minLines: 6,
                maxLines: 14,
                decoration: const InputDecoration(
                  labelText: 'Body',
                  alignLabelWithHint: true,
                ),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        const SizedBox(width: 12),
        FilledButton(
          onPressed: _busy ? null : _save,
          child: Text(_busy ? 'Saving…' : 'Save draft'),
        ),
      ],
    );
  }
}

class _EditProposalDialog extends StatefulWidget {
  const _EditProposalDialog({required this.review, required this.onSave});
  final ApprovalReview review;
  final Future<Result<ProposalEditResult>> Function({
    required String title,
    required JsonMap content,
    required String pricingNote,
  })
  onSave;

  @override
  State<_EditProposalDialog> createState() => _EditProposalDialogState();
}

class _EditProposalDialogState extends State<_EditProposalDialog> {
  late final _title = TextEditingController(text: widget.review.title);
  late final _pricingNote = TextEditingController(
    text: widget.review.pricingNote,
  );
  late final _summary = TextEditingController(
    text: widget.review.content.executiveSummary,
  );
  late final _needs = TextEditingController(
    text: widget.review.content.observedNeeds.join('\n'),
  );
  late final _approach = TextEditingController(
    text: widget.review.content.approach.join('\n'),
  );
  late final _nextSteps = TextEditingController(
    text: widget.review.content.nextSteps.join('\n'),
  );
  late final _unknowns = TextEditingController(
    text: widget.review.content.unknowns.join('\n'),
  );
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    for (final controller in [
      _title,
      _pricingNote,
      _summary,
      _needs,
      _approach,
      _nextSteps,
      _unknowns,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  List<String> _lines(TextEditingController controller) => controller.text
      .split('\n')
      .map((line) => line.trim())
      .where((line) => line.isNotEmpty)
      .toList(growable: false);

  Future<void> _save() async {
    if (_title.text.trim().isEmpty ||
        _summary.text.trim().isEmpty ||
        _pricingNote.text.trim().isEmpty) {
      setState(
        () => _error =
            'Title, executive summary and pricing note are '
            'required by the API.',
      );
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    // Service lines and evidence citations are sent back unchanged; only
    // the text sections above are editable here.
    final original = widget.review.content.fields;
    final result = await widget.onSave(
      title: _title.text,
      pricingNote: _pricingNote.text,
      content: {
        'executive_summary': _summary.text.trim(),
        'observed_needs': _lines(_needs),
        'services': original['services'] ?? const [],
        'approach': _lines(_approach),
        'next_steps': _lines(_nextSteps),
        'evidence_citations': original['evidence_citations'] ?? const [],
        'unknowns': _lines(_unknowns),
      },
    );
    if (!mounted) return;
    result.fold(
      (saved) => Navigator.of(context).pop(saved),
      (failure) => setState(() {
        _busy = false;
        _error = failure.message;
      }),
    );
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    int minLines = 1,
    int maxLines = 1,
    String? helper,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: controller,
        minLines: minLines,
        maxLines: maxLines,
        decoration: InputDecoration(
          labelText: label,
          helperText: helper,
          alignLabelWithHint: minLines > 1,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Edit proposal draft'),
      content: SizedBox(
        width: 600,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const NoticeBanner(
                message:
                    'Saving creates a new proposal version awaiting '
                    'approval. The server checks pricing guardrails and '
                    'rejects violations. Service lines and evidence '
                    'citations are kept unchanged. Nothing is sent.',
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                NoticeBanner(isError: true, message: _error!),
              ],
              const SizedBox(height: 14),
              _field(_title, 'Title'),
              _field(_pricingNote, 'Pricing note', minLines: 2, maxLines: 4),
              _field(_summary, 'Executive summary', minLines: 3, maxLines: 8),
              _field(
                _needs,
                'Observed needs',
                minLines: 2,
                maxLines: 6,
                helper: 'One per line',
              ),
              _field(
                _approach,
                'Approach',
                minLines: 2,
                maxLines: 6,
                helper: 'One per line',
              ),
              _field(
                _nextSteps,
                'Next steps',
                minLines: 2,
                maxLines: 6,
                helper: 'One per line',
              ),
              _field(
                _unknowns,
                'Unknowns',
                minLines: 2,
                maxLines: 6,
                helper: 'One per line',
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        const SizedBox(width: 12),
        FilledButton(
          onPressed: _busy ? null : _save,
          child: Text(_busy ? 'Saving…' : 'Save new version'),
        ),
      ],
    );
  }
}
