import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/features/crm_bi/domain/entities/bi.dart';

abstract final class BiModels {
  static List<BiMetric> metrics(JsonMap json) =>
      json.nestedList('items').map(BiMetric.new).toList(growable: false);
  static List<KpiValue> kpiValues(JsonMap json) =>
      json.nestedList('items').map(KpiValue.new).toList(growable: false);
  static List<KpiLibraryItem> library(JsonMap json) =>
      json.nestedList('items').map(KpiLibraryItem.new).toList(growable: false);
  static List<BiDashboard> dashboards(JsonMap json) =>
      json.nestedList('items').map(BiDashboard.new).toList(growable: false);
  static List<BiReport> reports(JsonMap json) =>
      json.nestedList('items').map(BiReport.new).toList(growable: false);
  static List<BiReportRun> reportRuns(JsonMap json) =>
      json.nestedList('items').map(BiReportRun.new).toList(growable: false);
}
