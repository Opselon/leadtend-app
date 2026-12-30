import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/crm_leads/domain/entities/lead_subresources.dart';
import 'package:leadtend_app/features/crm_leads/presentation/controllers/leads_controller.dart';
import 'package:material_ui/material_ui.dart';

/// Negotiation depth (wave 47): session summary, event recording,
/// assist suggestions and rehearsal simulation for one lead.
///
/// Honesty contract, mirrored from the backend: recording an event
/// is an internal record and sends nothing; assist returns
/// server-computed suggestions plus a draft in the approval queue
/// (never sent); simulate is a labelled rehearsal that is not
/// persisted as conversation. Each action renders only with the
/// exact backend permission (`negotiation.view` reads/simulates,
/// `negotiation.update` starts/records/assists).
class NegotiationDepth extends ConsumerWidget {
  const NegotiationDepth({
    super.key,
    required this.leadId,
    required this.capabilities,
  });

  final String leadId;
  final Capabilities capabilities;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final canUpdate = capabilities.has(Perm.negotiationUpdate);
    final session = ref.watch(leadNegotiationSessionProvider(leadId));
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 16),
        Text('Session', style: theme.textTheme.labelLarge),
        const SizedBox(height: 6),
        session.when(
          data: (value) => value == null
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const _Line(
                      'No negotiation session for this lead yet. '
                      'Reading never creates one.',
                    ),
                    if (canUpdate) ...[
                      const SizedBox(height: 10),
                      OutlinedButton.icon(
                        key: const Key('negotiation-start-session'),
                        onPressed: () => _startSession(context, ref),
                        icon: const Icon(Icons.play_circle_outline),
                        label: const Text('Start session'),
                      ),
                    ],
                  ],
                )
              : _SessionSummary(session: value),
          loading: () => const LinearProgressIndicator(),
          error: (error, _) => _Line(
            error is Failure
                ? error.message
                : 'Could not load the negotiation session.',
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            if (canUpdate)
              OutlinedButton.icon(
                key: const Key('negotiation-record-event'),
                onPressed: () => _recordEvent(context, ref),
                icon: const Icon(Icons.note_add_outlined),
                label: const Text('Record event'),
              ),
            if (canUpdate)
              OutlinedButton.icon(
                key: const Key('negotiation-assist'),
                onPressed: () => _assist(context, ref),
                icon: const Icon(Icons.lightbulb_outline),
                label: const Text('Get assist'),
              ),
            OutlinedButton.icon(
              key: const Key('negotiation-simulate'),
              onPressed: () => _simulate(context, ref),
              icon: const Icon(Icons.theater_comedy_outlined),
              label: const Text('Simulate'),
            ),
          ],
        ),
      ],
    );
  }

  Future<void> _startSession(BuildContext context, WidgetRef ref) async {
    final result = await _withProgress(
      context,
      'Starting session…',
      () => ref.read(leadsRepositoryProvider).startNegotiationSession(leadId),
    );
    if (result == null || !context.mounted) return;
    result.fold((_) {
      ref.invalidate(leadNegotiationSessionProvider(leadId));
      showSnack(context, 'Negotiation session ready.');
    }, (failure) => showSnack(context, failure.message));
  }

  Future<void> _recordEvent(BuildContext context, WidgetRef ref) async {
    var kind = NegotiationEventKinds.all.first;
    final bodyController = TextEditingController();
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: const Text('Record negotiation event'),
          content: SizedBox(
            width: 480,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: kind,
                    decoration: const InputDecoration(
                      labelText: 'Kind',
                      border: OutlineInputBorder(),
                    ),
                    items: [
                      for (final value in NegotiationEventKinds.all)
                        DropdownMenuItem(
                          value: value,
                          child: Text(Fmt.humanize(value)),
                        ),
                    ],
                    onChanged: (value) => setState(() => kind = value ?? kind),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    key: const Key('negotiation-event-body'),
                    controller: bodyController,
                    decoration: const InputDecoration(
                      labelText: 'What happened',
                      border: OutlineInputBorder(),
                    ),
                    minLines: 2,
                    maxLines: 5,
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 12),
                  const NoticeBanner(
                    message:
                        'Internal record only — this sends nothing '
                        'to the lead. A lead reply you paste here is '
                        'stored as your record of it.',
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            const SizedBox(width: 12),
            FilledButton(
              onPressed: bodyController.text.trim().isEmpty
                  ? null
                  : () => Navigator.of(dialogContext).pop(true),
              child: const Text('Record event'),
            ),
          ],
        ),
      ),
    );
    final body = bodyController.text.trim();
    if (saved != true || !context.mounted) return;
    final result = await _withProgress(
      context,
      'Recording event…',
      () => ref
          .read(leadsRepositoryProvider)
          .recordNegotiationEvent(leadId, kind: kind, body: body),
    );
    if (result == null || !context.mounted) return;
    result.fold((_) {
      ref.invalidate(leadNegotiationEventsProvider(leadId));
      ref.invalidate(leadNegotiationSessionProvider(leadId));
      showSnack(context, 'Event recorded. Nothing was sent.');
    }, (failure) => showSnack(context, failure.message));
  }

  Future<void> _assist(BuildContext context, WidgetRef ref) async {
    var channel = DraftChannels.all.first;
    final focusController = TextEditingController();
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: const Text('Negotiation assist'),
          content: SizedBox(
            width: 480,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    key: const Key('negotiation-assist-focus'),
                    controller: focusController,
                    decoration: const InputDecoration(
                      labelText: 'Objection or focus (optional)',
                      border: OutlineInputBorder(),
                    ),
                    minLines: 1,
                    maxLines: 3,
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: channel,
                    decoration: const InputDecoration(
                      labelText: 'Draft channel',
                      border: OutlineInputBorder(),
                    ),
                    items: [
                      for (final value in DraftChannels.all)
                        DropdownMenuItem(
                          value: value,
                          child: Text(Fmt.humanize(value)),
                        ),
                    ],
                    onChanged: (value) =>
                        setState(() => channel = value ?? channel),
                  ),
                  const SizedBox(height: 12),
                  const NoticeBanner(
                    message:
                        'The server computes objection suggestions '
                        'and stores a draft reply in the approval '
                        'queue. Nothing is sent to the lead.',
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            const SizedBox(width: 12),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Get assist'),
            ),
          ],
        ),
      ),
    );
    final focus = focusController.text.trim();
    if (saved != true || !context.mounted) return;
    final result = await _withProgress(
      context,
      'Computing suggestions…',
      () => ref
          .read(leadsRepositoryProvider)
          .negotiationAssist(
            leadId,
            focus: focus.isEmpty ? null : focus,
            channel: channel,
          ),
    );
    if (result == null || !context.mounted) return;
    await result.fold((assist) async {
      ref.invalidate(leadDraftsProvider(leadId));
      ref.invalidate(leadNegotiationSessionProvider(leadId));
      ref.invalidate(leadNegotiationEventsProvider(leadId));
      await showDialog<void>(
        context: context,
        builder: (_) => _AssistResultDialog(assist: assist),
      );
    }, (failure) async => showSnack(context, failure.message));
  }

  Future<void> _simulate(BuildContext context, WidgetRef ref) async {
    var turns = 4;
    final scenarioController = TextEditingController();
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: const Text('Rehearsal simulation'),
          content: SizedBox(
            width: 480,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    key: const Key('negotiation-simulate-scenario'),
                    controller: scenarioController,
                    decoration: const InputDecoration(
                      labelText: 'Scenario',
                      hintText: 'e.g. Owner says the price is too high',
                      border: OutlineInputBorder(),
                    ),
                    minLines: 2,
                    maxLines: 4,
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<int>(
                    isExpanded: true,
                    initialValue: turns,
                    decoration: const InputDecoration(
                      labelText: 'Turns',
                      border: OutlineInputBorder(),
                    ),
                    items: [
                      for (var value = 2; value <= 6; value++)
                        DropdownMenuItem(
                          value: value,
                          child: Text('$value turns'),
                        ),
                    ],
                    onChanged: (value) =>
                        setState(() => turns = value ?? turns),
                  ),
                  const SizedBox(height: 12),
                  const NoticeBanner(
                    message:
                        'Internal rehearsal only. The lead side is '
                        'simulated and fictional; nothing is sent '
                        'or saved as conversation.',
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            const SizedBox(width: 12),
            FilledButton(
              onPressed: scenarioController.text.trim().isEmpty
                  ? null
                  : () => Navigator.of(dialogContext).pop(true),
              child: const Text('Run simulation'),
            ),
          ],
        ),
      ),
    );
    final scenario = scenarioController.text.trim();
    if (saved != true || !context.mounted) return;
    final result = await _withProgress(
      context,
      'Running simulation…',
      () => ref
          .read(leadsRepositoryProvider)
          .negotiationSimulate(leadId, scenario: scenario, turns: turns),
    );
    if (result == null || !context.mounted) return;
    await result.fold((simulation) async {
      await showDialog<void>(
        context: context,
        builder: (_) => _SimulationResultDialog(simulation: simulation),
      );
    }, (failure) async => showSnack(context, failure.message));
  }
}

/// Blocking progress while a server action runs; null when the
/// widget unmounted mid-flight (nothing is claimed then).
Future<T?> _withProgress<T>(
  BuildContext context,
  String label,
  Future<T> Function() action,
) async {
  unawaited(
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        content: Row(
          children: [
            const CircularProgressIndicator(),
            const SizedBox(width: 16),
            Expanded(child: Text(label)),
          ],
        ),
      ),
    ),
  );
  final result = await action();
  if (!context.mounted) return null;
  Navigator.of(context, rootNavigator: true).pop();
  return result;
}

class _Line extends StatelessWidget {
  const _Line(this.message);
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

class _SessionSummary extends StatelessWidget {
  const _SessionSummary({required this.session});
  final NegotiationSession session;

  @override
  Widget build(BuildContext context) {
    final action = session.nextBestAction;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (session.contextSummary.isNotEmpty) ...[
          SelectableText(session.contextSummary),
          const SizedBox(height: 8),
        ],
        DetailRows(
          rows: [
            ('Recorded events', '${session.eventCount}'),
            (
              'Last event',
              session.lastEventAt == null
                  ? null
                  : Fmt.dateTime(session.lastEventAt),
            ),
            ('Next best action', action.title),
            ('Action detail', action.detail),
            (
              'Action priority',
              action.priority == null ? null : Fmt.humanize(action.priority),
            ),
            ('Last recorded lead reply', session.lastLeadReplyExcerpt),
            ('Last AI suggestion', session.lastAiSuggestionExcerpt),
          ],
        ),
        if (session.objections.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            'Open objections',
            style: Theme.of(context).textTheme.labelLarge,
          ),
          const SizedBox(height: 6),
          for (final objection in session.objections)
            ListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              leading: const Icon(Icons.report_problem_outlined),
              title: SelectableText(objection),
            ),
        ],
      ],
    );
  }
}

class _AssistResultDialog extends StatelessWidget {
  const _AssistResultDialog({required this.assist});
  final NegotiationAssist assist;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final draft = assist.draft;
    return AlertDialog(
      title: const Text('Assist suggestions'),
      content: SizedBox(
        width: 560,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const NoticeBanner(
                message:
                    'Server-computed suggestions. The draft below '
                    'is in the approval queue — it was not sent.',
              ),
              const SizedBox(height: 12),
              if (assist.suggestions.isEmpty)
                const _Line('No objection suggestions returned.')
              else
                for (final suggestion in assist.suggestions)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.lightbulb_outline),
                    title: SelectableText(suggestion.objection),
                    subtitle: SelectableText(
                      [
                        suggestion.responseAngle,
                        if (suggestion.evidence.isNotEmpty)
                          'Evidence: ${suggestion.evidence}',
                      ].join('\n'),
                    ),
                  ),
              const SizedBox(height: 8),
              Text('Next best action', style: theme.textTheme.labelLarge),
              const SizedBox(height: 6),
              SelectableText(
                [
                  if (assist.nextBestAction.title != null)
                    assist.nextBestAction.title!,
                  if (assist.nextBestAction.detail != null)
                    assist.nextBestAction.detail!,
                ].join('\n'),
              ),
              const SizedBox(height: 12),
              Text(
                'Draft reply (${Fmt.humanize(draft.channel)} · '
                '${Fmt.humanize(draft.status)})',
                style: theme.textTheme.labelLarge,
              ),
              const SizedBox(height: 6),
              if (draft.subject != null) ...[
                SelectableText(draft.subject!),
                const SizedBox(height: 6),
              ],
              SelectableText(draft.body),
              const SizedBox(height: 12),
              DetailRows(
                rows: [
                  ('Generation source', Fmt.humanize(assist.generationSource)),
                  (
                    'Guardrails applied',
                    assist.guardrails.isEmpty
                        ? null
                        : assist.guardrails.join(', '),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Done'),
        ),
      ],
    );
  }
}

class _SimulationResultDialog extends StatelessWidget {
  const _SimulationResultDialog({required this.simulation});
  final NegotiationSimulation simulation;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      title: const Text('Simulation — rehearsal only'),
      content: SizedBox(
        width: 560,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              NoticeBanner(
                message:
                    '${simulation.label ?? 'Simulation'}: the lead '
                    'side is fictional. Nothing was sent and this '
                    'is not saved as conversation.',
              ),
              const SizedBox(height: 12),
              SelectableText('Scenario: ${simulation.scenario}'),
              const SizedBox(height: 12),
              for (final turn in simulation.turns)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    turn.isLead
                        ? Icons.person_outline
                        : Icons.support_agent_outlined,
                  ),
                  title: Text(
                    turn.isLead ? 'Simulated lead' : 'Simulated operator',
                    style: theme.textTheme.labelLarge,
                  ),
                  subtitle: SelectableText(turn.text),
                ),
              if (simulation.coachingNotes.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text('Coaching notes', style: theme.textTheme.labelLarge),
                const SizedBox(height: 6),
                for (final note in simulation.coachingNotes)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    leading: const Icon(Icons.school_outlined),
                    title: SelectableText(note),
                  ),
              ],
              const SizedBox(height: 8),
              DetailRows(
                rows: [
                  (
                    'Generation source',
                    Fmt.humanize(simulation.generationSource),
                  ),
                  (
                    'Saved as conversation',
                    simulation.persisted ? 'Yes' : 'No',
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Done'),
        ),
      ],
    );
  }
}
