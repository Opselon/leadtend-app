import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/features/crm_dashboard/domain/entities/crm_dashboard.dart';

final crmSummaryProvider = FutureProvider.autoDispose<CrmSummary>((ref) async {
  final result = await ref.watch(crmDashboardRepositoryProvider).summary();
  final summary = result.valueOrNull;
  if (summary == null) throw result.failureOrNull!;
  return summary;
});

final crmPipelineProvider =
    FutureProvider.autoDispose<
      ({List<PipelineColumn> columns, int pipelineValueUsd})
    >((ref) async {
      final result = await ref.watch(crmDashboardRepositoryProvider).pipeline();
      final pipeline = result.valueOrNull;
      if (pipeline == null) throw result.failureOrNull!;
      return pipeline;
    });
