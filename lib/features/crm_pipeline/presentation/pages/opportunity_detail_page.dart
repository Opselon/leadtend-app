import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/widgets.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/crm_pipeline/domain/entities/pipeline.dart';
import 'package:leadtend_app/features/crm_pipeline/domain/usecases/pipeline_usecases.dart';
import 'package:leadtend_app/features/crm_pipeline/presentation/controllers/pipeline_controller.dart';
import 'package:leadtend_app/features/crm_pipeline/presentation/widgets/picker_loader.dart';
import 'package:leadtend_app/features/crm_pipeline/presentation/widgets/pipeline_dialogs.dart';
import 'package:material_ui/material_ui.dart';

class OpportunityDetailPage extends ConsumerWidget {
  const OpportunityDetailPage({super.key, required this.opportunityId});
  final String opportunityId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final caps = ref.watch(capabilitiesProvider);
    final async = ref.watch(opportunityDetailProvider(opportunityId));
    final stages = caps.has(Perm.pipelineStagesView)
        ? ref.watch(pipelineStagesProvider).value ?? const <PipelineStage>[]
        : const <PipelineStage>[];
    return PageBody(
      child: async.when(
        loading: () => const LoadingState(label: 'Loading opportunity…'),
        error: (error, _) => ErrorState(
          failure: pipelineFailure(error),
          onRetry: () =>
              ref.invalidate(opportunityDetailProvider(opportunityId)),
        ),
        data: (opportunity) => ListView(
          padding: const EdgeInsets.only(bottom: 32),
          children: [
            PageHeader(
              title: opportunity.name,
              subtitle: Fmt.humanize(opportunity.status),
              actions: [
                IconButton(
                  tooltip: 'Back to pipeline',
                  icon: const Icon(Icons.arrow_back),
                  onPressed: () => context.go('/crm/pipeline'),
                ),
                if (caps.has(Perm.opportunitiesUpdate) &&
                    caps.has(Perm.pipelineStagesView))
                  IconButton(
                    tooltip: 'Move to stage',
                    icon: const Icon(Icons.swap_horiz),
                    onPressed: () => _move(context, ref, opportunity, stages),
                  ),
                if (caps.has(Perm.opportunitiesUpdate))
                  IconButton(
                    tooltip: 'Edit opportunity',
                    icon: const Icon(Icons.edit_outlined),
                    onPressed: () => _edit(context, ref, caps, opportunity),
                  ),
                if (caps.has(Perm.opportunitiesDelete))
                  IconButton(
                    tooltip: 'Delete opportunity',
                    icon: const Icon(Icons.delete_outline),
                    onPressed: () => _delete(context, ref, opportunity),
                  ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SectionCard(
                    title: 'Details',
                    child: DetailRows(
                      rows: [
                        ('Status', Fmt.humanize(opportunity.status)),
                        (
                          'Stage',
                          stageNameOf(stages, opportunity.stageId) ??
                              'Stage not visible to your role',
                        ),
                        ('Account', opportunity.accountName),
                        ('Lead', opportunity.leadBusinessName),
                        (
                          'Amount',
                          opportunity.amountUsd == null
                              ? 'Unknown'
                              : Fmt.moneyUsd(opportunity.amountUsd),
                        ),
                        (
                          'Expected close',
                          opportunity.expectedCloseDate == null
                              ? null
                              : Fmt.date(opportunity.expectedCloseDate),
                        ),
                        ('Created', Fmt.date(opportunity.createdAt)),
                        ('Updated', Fmt.date(opportunity.updatedAt)),
                      ],
                    ),
                  ),
                  if (caps.has(Perm.opportunitiesUpdate)) ...[
                    const SizedBox(height: 16),
                    _ForecastSection(opportunity: opportunity),
                  ],
                  const SizedBox(height: 16),
                  _HistorySection(opportunityId: opportunityId, stages: stages),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _move(
    BuildContext context,
    WidgetRef ref,
    Opportunity opportunity,
    List<PipelineStage> stages,
  ) async {
    var available = stages;
    if (available.isEmpty) {
      try {
        available = await ref.read(pipelineStagesProvider.future);
      } catch (_) {
        available = const [];
      }
    }
    if (!context.mounted) return;
    final moved = await showMoveOpportunityForm(
      context,
      opportunity: opportunity,
      stages: available,
      onSubmit: (stageId, reason) async {
        final result = await ref
            .read(pipelineRepositoryProvider)
            .moveOpportunity(opportunity.id, stageId: stageId, reason: reason);
        return result.failureOrNull;
      },
    );
    if (moved && context.mounted) {
      ref.invalidate(opportunityDetailProvider(opportunity.id));
      ref.invalidate(opportunityHistoryProvider(opportunity.id));
      ref.invalidate(opportunitiesProvider);
      showSnack(context, 'Opportunity moved.');
    }
  }

  Future<void> _edit(
    BuildContext context,
    WidgetRef ref,
    Capabilities caps,
    Opportunity opportunity,
  ) async {
    final pickers = await loadOpportunityPickers(ref, caps);
    if (!context.mounted) return;
    final saved = await showOpportunityForm(
      context,
      existing: opportunity,
      accounts: pickers.accounts,
      leads: pickers.leads,
      onSubmit: (draft) async {
        final result = await ref
            .read(pipelineRepositoryProvider)
            .updateOpportunity(opportunity.id, draft);
        return result.failureOrNull;
      },
    );
    if (saved && context.mounted) {
      ref.invalidate(opportunityDetailProvider(opportunity.id));
      ref.invalidate(opportunitiesProvider);
      showSnack(context, 'Opportunity saved.');
    }
  }

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    Opportunity opportunity,
  ) async {
    final confirmed = await confirmDialog(
      context,
      title: 'Delete opportunity?',
      message: 'Delete "${opportunity.name}"? This cannot be undone.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!confirmed || !context.mounted) return;
    final result = await ref
        .read(pipelineRepositoryProvider)
        .deleteOpportunity(opportunity.id);
    if (!context.mounted) return;
    result.fold((_) {
      ref.invalidate(opportunitiesProvider);
      showSnack(context, 'Opportunity deleted.');
      context.go('/crm/pipeline');
    }, (failure) => showSnack(context, failure.message));
  }
}

class _HistorySection extends ConsumerWidget {
  const _HistorySection({required this.opportunityId, required this.stages});
  final String opportunityId;
  final List<PipelineStage> stages;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(opportunityHistoryProvider(opportunityId));
    return SectionCard(
      title: 'Stage history',
      child: async.when(
        loading: () => const LoadingState(label: 'Loading history…'),
        error: (error, _) => ErrorState(
          failure: pipelineFailure(error),
          onRetry: () =>
              ref.invalidate(opportunityHistoryProvider(opportunityId)),
        ),
        data: (history) {
          if (history.isEmpty) {
            return const Text('No stage changes recorded yet.');
          }
          return Column(
            children: [
              for (final entry in history)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.swap_horiz),
                  title: Text(
                    '${_name(entry.fromStageId)} → ${_name(entry.toStageId)}',
                  ),
                  subtitle: Text(
                    [
                      if (entry.reason != null && entry.reason!.isNotEmpty)
                        entry.reason!,
                      Fmt.dateTime(entry.createdAt),
                    ].join(' · '),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  String _name(String? stageId) {
    if (stageId == null) return 'Created';
    return stageNameOf(stages, stageId) ?? 'Stage not visible to your role';
  }
}

/// Forecast inputs of one opportunity (opportunities.update):
/// win probability and catalog service. The plain opportunity
/// response does not carry them, so current values are shown only
/// when the server reported them (the PATCH response returns the
/// full row). Blank inputs are omitted and stay unchanged
/// server-side; a set value cannot be cleared through this
/// contract, and the UI says so.
class _ForecastSection extends ConsumerStatefulWidget {
  const _ForecastSection({required this.opportunity});
  final Opportunity opportunity;

  @override
  ConsumerState<_ForecastSection> createState() => _ForecastSectionState();
}

class _ForecastSectionState extends ConsumerState<_ForecastSection> {
  int? _reportedProbability;
  String? _reportedServiceCode;
  bool _saving = false;

  @override
  void didUpdateWidget(_ForecastSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.opportunity.id != widget.opportunity.id) {
      _reportedProbability = null;
      _reportedServiceCode = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final probability =
        _reportedProbability ?? widget.opportunity.probabilityPercent;
    final serviceCode = _reportedServiceCode ?? widget.opportunity.serviceCode;
    final known = probability != null || serviceCode != null;
    return SectionCard(
      title: 'Forecast',
      subtitle: 'Win probability and catalog service for forecasting',
      trailing: TextButton.icon(
        key: const Key('forecast-edit'),
        onPressed: _saving ? null : () => _edit(probability, serviceCode),
        icon: const Icon(Icons.edit_outlined),
        label: const Text('Change'),
      ),
      child: Text(
        known
            ? [
                if (probability != null) 'Win probability $probability%',
                if (serviceCode != null && serviceCode.isNotEmpty)
                  'Service $serviceCode',
              ].join(' · ')
            : 'Not reported by the server for this opportunity yet. '
                  'Set them here and the saved values will be shown '
                  'exactly as the server reports them.',
      ),
    );
  }

  Future<void> _edit(int? probability, String? serviceCode) async {
    final probabilityController = TextEditingController(
      text: probability?.toString() ?? '',
    );
    final serviceController = TextEditingController(text: serviceCode ?? '');
    String? error;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Forecast'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                key: const Key('forecast-probability-field'),
                controller: probabilityController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Win probability % (0–100)',
                  helperText: 'Blank keeps the current value.',
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                key: const Key('forecast-service-field'),
                controller: serviceController,
                decoration: const InputDecoration(
                  labelText: 'Catalog service code',
                  helperText:
                      'Blank keeps the current value. Unknown codes '
                      'are refused by the server.',
                ),
              ),
              if (error != null) ...[
                const SizedBox(height: 12),
                Text(
                  error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              key: const Key('forecast-save'),
              onPressed: () {
                final text = probabilityController.text.trim();
                if (text.isNotEmpty) {
                  final value = int.tryParse(text);
                  if (value == null || value < 0 || value > 100) {
                    setDialogState(
                      () => error =
                          'Win probability must be a whole number '
                          'between 0 and 100.',
                    );
                    return;
                  }
                }
                Navigator.of(dialogContext).pop(true);
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true || !mounted) return;
    final probabilityText = probabilityController.text.trim();
    setState(() => _saving = true);
    final result = await ref
        .read(pipelineRepositoryProvider)
        .setOpportunityForecast(
          widget.opportunity.id,
          probabilityPercent: probabilityText.isEmpty
              ? null
              : int.parse(probabilityText),
          serviceCode: serviceController.text.trim().isEmpty
              ? null
              : serviceController.text.trim(),
        );
    if (!mounted) return;
    setState(() => _saving = false);
    result.fold((updated) {
      setState(() {
        _reportedProbability = updated.probabilityPercent;
        _reportedServiceCode = updated.serviceCode;
      });
      showSnack(context, 'Forecast saved.');
    }, (failure) => showSnack(context, failure.message));
  }
}
