import 'package:leadtend_app/features/crm_dashboard/domain/entities/crm_dashboard.dart';

/// Open-pipeline value share per column. Pure Dart.
double pipelineShare(PipelineColumn column, int totalValueUsd) {
  final value = column.valueUsd ?? 0;
  if (totalValueUsd <= 0) return 0;
  return value / totalValueUsd;
}
