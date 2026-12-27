import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/features/crm_analytics/domain/entities/analytics.dart';

final executiveSummaryProvider = FutureProvider.autoDispose<ExecutiveSummary>((
  ref,
) async {
  final result = await ref
      .watch(analyticsRepositoryProvider)
      .executiveSummary();
  final summary = result.valueOrNull;
  if (summary == null) throw result.failureOrNull!;
  return summary;
});

final coverageProvider = FutureProvider.autoDispose<Coverage>((ref) async {
  final result = await ref.watch(analyticsRepositoryProvider).coverage();
  final coverage = result.valueOrNull;
  if (coverage == null) throw result.failureOrNull!;
  return coverage;
});

final funnelProvider = FutureProvider.autoDispose
    .family<List<FunnelRow>, String>((ref, dimension) async {
      final result = await ref
          .watch(analyticsRepositoryProvider)
          .funnel(dimension: dimension);
      final rows = result.valueOrNull;
      if (rows == null) throw result.failureOrNull!;
      return rows;
    });

final revenueProvider = FutureProvider.autoDispose<JsonMap>((ref) async {
  final result = await ref.watch(analyticsRepositoryProvider).revenue();
  final revenue = result.valueOrNull;
  if (revenue == null) throw result.failureOrNull!;
  return revenue;
});
