import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/features/crm_dashboard/domain/entities/crm_dashboard.dart';

abstract final class CrmDashboardModels {
  static CrmSummary summary(JsonMap json) => CrmSummary(json);

  static ({List<PipelineColumn> columns, int pipelineValueUsd}) pipeline(
    JsonMap json,
  ) =>
      (
        columns: json.nestedList('columns').map(PipelineColumn.new).toList(),
        pipelineValueUsd: json.integer('pipeline_value_usd') ?? 0,
      );
}
