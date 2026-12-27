import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/crm_dashboard/domain/entities/crm_dashboard.dart';

abstract interface class CrmDashboardRepository {
  Future<Result<CrmSummary>> summary();
  Future<Result<({List<PipelineColumn> columns, int pipelineValueUsd})>>
      pipeline();
}
