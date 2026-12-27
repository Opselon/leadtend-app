import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/features/crm_pipeline/domain/entities/pipeline.dart';
import 'package:leadtend_app/features/crm_pipeline/presentation/controllers/pipeline_controller.dart';

/// Picker data for opportunity forms, fetched lazily only when a dialog
/// opens and only with the matching view permission. A failed fetch
/// leaves that picker hidden (honest no-picker form), never fake data.
final class OpportunityPickers {
  const OpportunityPickers({
    this.stages = const [],
    this.accounts = const [],
    this.leads = const [],
  });
  final List<PipelineStage> stages;
  final List<LinkOption> accounts;
  final List<LinkOption> leads;
}

Future<OpportunityPickers> loadOpportunityPickers(
  WidgetRef ref,
  Capabilities caps,
) async {
  var stages = const <PipelineStage>[];
  var accounts = const <LinkOption>[];
  var leads = const <LinkOption>[];
  if (caps.has(Perm.pipelineStagesView)) {
    try {
      stages = await ref.read(pipelineStagesProvider.future);
    } catch (_) {
      stages = const [];
    }
  }
  if (caps.has(Perm.accountsView)) {
    final result = await ref.read(directoryRepositoryProvider).accounts();
    accounts = result.fold(
      (page) => [for (final a in page.items) LinkOption(a.id, a.name)],
      (_) => const [],
    );
  }
  if (caps.has(Perm.leadsView)) {
    final result = await ref.read(leadsRepositoryProvider).list();
    leads = result.fold(
      (page) => [for (final l in page.items) LinkOption(l.id, l.businessName)],
      (_) => const [],
    );
  }
  return OpportunityPickers(stages: stages, accounts: accounts, leads: leads);
}
