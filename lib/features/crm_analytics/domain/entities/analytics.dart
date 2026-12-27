import 'package:leadtend_app/core/domain/json_record.dart';

/// Internal analytics read models (staff only).
final class ExecutiveSummary {
  const ExecutiveSummary(this.fields);
  final JsonMap fields;
  int? get analyzedLeads => fields.integer('analyzed_leads');
  int? get enrichedLeads => fields.integer('enriched_leads');
  int? get awaitingApproval => fields.integer('awaiting_approval');
  int? get doNotContactLeads => fields.integer('do_not_contact_leads');
  int? get lostLeads => fields.integer('lost_leads');
  double? get closeRatePct => fields.decimal('close_rate_pct');
  List<({String label, int count})> get leadsByStatus => fields
      .nestedList('leads_by_status')
      .map(
        (row) => (
          label: row.str('key') ?? row.str('status') ?? '—',
          count: row.integer('count') ?? 0,
        ),
      )
      .toList(growable: false);
}

final class Coverage {
  const Coverage(this.fields);
  final JsonMap fields;
  int? get totalLeads => fields.integer('total_leads');
  int? get analyzedLeads => fields.integer('analyzed_leads');
  double? get analysisCoveragePct => fields.decimal('analysis_coverage_pct');
  int? get enrichedLeads => fields.integer('enriched_leads');
  double? get enrichmentCoveragePct =>
      fields.decimal('enrichment_coverage_pct');
  int? get decisionMakerLeads => fields.integer('decision_maker_leads');
  int? get contactableLeads => fields.integer('contactable_leads');
}

final class FunnelRow {
  const FunnelRow(this.fields);
  final JsonMap fields;
  String get label =>
      fields.str('key') ??
      fields.str('label') ??
      fields.str('status') ??
      fields.str('segment') ??
      '—';
  int get count => fields.integer('count') ?? fields.integer('leads') ?? 0;
}
