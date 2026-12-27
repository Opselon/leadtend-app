import 'package:leadtend_app/core/domain/json_record.dart';

/// Internal CRM dashboard summary + pipeline (permission-gated).
final class CrmSummary {
  const CrmSummary(this.fields);
  final JsonMap fields;
  int? get totalLeads => fields.integer('total_leads');
  int? get pipelineValueUsd => fields.integer('pipeline_value_usd');
  int? get overdueTasks => fields.integer('overdue_tasks');
  int? get upcomingTasks => fields.integer('upcoming_tasks');

  List<({String label, int count})> get byStatus =>
      _counts(fields.nestedList('by_status'), 'status');
  List<({String label, int count})> get bySegment =>
      _counts(fields.nestedList('by_segment'), 'segment');
  List<({String label, int count})> get byCountry =>
      _counts(fields.nestedList('by_country'), 'country');

  static List<({String label, int count})> _counts(
    List<JsonMap> rows,
    String key,
  ) =>
      rows
          .map(
            (row) => (
              label: row.str(key) ?? row.str('key') ?? row.str('label') ?? '—',
              count: row.integer('count') ?? 0,
            ),
          )
          .toList(growable: false);
}

final class PipelineColumn {
  const PipelineColumn(this.fields);
  final JsonMap fields;
  String get status => fields.str('status') ?? '';
  int get count => fields.integer('count') ?? fields.nestedList('leads').length;
  int? get valueUsd =>
      fields.integer('value_usd') ?? fields.integer('pipeline_value_usd');
}
