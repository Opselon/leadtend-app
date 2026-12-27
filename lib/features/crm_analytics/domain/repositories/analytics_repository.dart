import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/crm_analytics/domain/entities/analytics.dart';

abstract interface class AnalyticsRepository {
  Future<Result<ExecutiveSummary>> executiveSummary();
  Future<Result<Coverage>> coverage();
  Future<Result<List<FunnelRow>>> funnel({String dimension = 'status'});
  Future<Result<JsonMap>> revenue();
  Future<Result<JsonMap>> approvalAging();
}
