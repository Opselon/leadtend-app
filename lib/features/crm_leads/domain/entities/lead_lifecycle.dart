import 'package:leadtend_app/core/domain/json_record.dart';

/// Lead lifecycle results (wave 50). Shapes mirror the real backend
/// contracts verified in the private backend source:
/// `GET /leads/duplicates` (Wave6ObjectResponse `{data: {...}}`),
/// `POST /leads/import` (CsvImportResponse),
/// `POST /leads/{id}/convert` (ConvertLeadResponse). Draft and
/// proposal generation reuse [MessageDraft] / [ProposalDraft] from
/// lead_subresources.dart. Tolerant parsing: missing optional
/// fields stay null — never invented.

/// One duplicate candidate pair. The server returns lead ids only
/// (no names), match reasons and a 0-100 score; candidates are for
/// human review and are never auto-merged — no merge action
/// exists server-side.
final class DuplicateCandidatePair {
  const DuplicateCandidatePair(this.fields);
  final JsonMap fields;

  String? get leadId => fields.str('lead_id');
  String? get duplicateLeadId => fields.str('duplicate_lead_id');
  List<String> get matchReasons => fields.stringList('match_reasons');
  int? get score => fields.integer('score');
}

/// `GET /leads/duplicates` payload (`data` object): candidate
/// pairs plus scan honesty counters. `truncated` says when the
/// server scan cap hid older leads; `basis` is the server's own
/// explanation, shown verbatim.
final class DuplicateCandidates {
  const DuplicateCandidates(this.fields);
  final JsonMap fields;

  List<DuplicateCandidatePair> get items => fields
      .nestedList('items')
      .map(DuplicateCandidatePair.new)
      .toList(growable: false);
  int get total => fields.integer('total') ?? items.length;
  int? get leadsScanned => fields.integer('leads_scanned');
  int? get leadsTotal => fields.integer('leads_total');
  bool get truncated => fields.boolean('truncated') ?? false;
  String? get basis => fields.str('basis');
}

/// One rejected CSV row from the import report.
final class CsvImportRowError {
  const CsvImportRowError(this.fields);
  final JsonMap fields;

  int? get row => fields.integer('row');
  String? get message => fields.str('message');
}

/// `POST /leads/import` report, shown verbatim: valid rows import
/// even when others fail; duplicates are skipped, never
/// overwritten.
final class CsvImportReport {
  const CsvImportReport(this.fields);
  final JsonMap fields;

  int get created => fields.integer('created') ?? 0;
  int get skippedDuplicates => fields.integer('skipped_duplicates') ?? 0;
  List<CsvImportRowError> get errors => fields
      .nestedList('errors')
      .map(CsvImportRowError.new)
      .toList(growable: false);
}

/// `POST /leads/{id}/convert` result. The lead itself is kept
/// unchanged by the server; the account (and optional contact /
/// opportunity) are new records. This app offers account +
/// optional contact only — opportunity creation needs a pipeline
/// stage and is not offered here (see PR notes).
final class ConvertedLead {
  const ConvertedLead(this.fields);
  final JsonMap fields;

  String? get leadId => fields.str('lead_id');
  JsonMap get _account => fields.nested('account');
  String? get accountId => _account.str('id');
  String? get accountName => _account.str('name');
  JsonMap get _contact => fields.nested('contact');
  String? get contactId => _contact.str('id');
  String? get contactName => _contact.str('full_name');
  JsonMap get _opportunity => fields.nested('opportunity');
  String? get opportunityId => _opportunity.str('id');
  String? get opportunityName => _opportunity.str('name');
  int get contactPointsCopied => fields.integer('contact_points_copied') ?? 0;

  /// True when the server returned the (unchanged) lead record.
  bool get leadReturned => fields.nested('lead').isNotEmpty;
}
