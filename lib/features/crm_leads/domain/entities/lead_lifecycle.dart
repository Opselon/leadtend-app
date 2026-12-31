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
/// human review and are never auto-merged; deciding a pair
/// happens in the persisted review queue below.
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

/// One lead identity inside a persisted duplicate review
/// (`lead_a`/`lead_b` of `GET /leads/duplicates/reviews`).
final class DuplicateReviewLead {
  const DuplicateReviewLead(this.fields);
  final JsonMap fields;

  String? get id => fields.str('id');
  String? get businessName => fields.str('business_name');
  String? get city => fields.str('city');
  String? get countryCode => fields.str('country_code');
  String? get category => fields.str('category');
  String? get phone => fields.str('phone');
  String? get websiteUrl => fields.str('website_url');
  String? get status => fields.str('status');
  bool get inTrash => fields.str('deleted_at') != null;
}

/// One persisted duplicate-review pair. Status is
/// pending|merged|dismissed; decisions are human-only and a
/// decided pair is never resurrected by a rescan.
final class DuplicateReview {
  const DuplicateReview(this.fields);
  final JsonMap fields;

  String? get id => fields.str('id');
  int? get score => fields.integer('score');
  List<String> get matchReasons => fields.stringList('match_reasons');
  String? get status => fields.str('status');
  bool get isPending => status == 'pending';
  String? get keptLeadId => fields.str('kept_lead_id');
  String? get mergedLeadId => fields.str('merged_lead_id');
  String? get decisionNote => fields.str('decision_note');
  DateTime? get decidedAt => fields.date('decided_at');
  DateTime? get lastSeenAt => fields.date('last_seen_at');
  int? get seenCount => fields.integer('seen_count');
  DuplicateReviewLead get leadA => DuplicateReviewLead(fields.nested('lead_a'));
  DuplicateReviewLead get leadB => DuplicateReviewLead(fields.nested('lead_b'));
}

/// Dedup quality metrics. [precision] is null until a human
/// decides a pair — shown as unknown, never zero.
final class DuplicateQuality {
  const DuplicateQuality(this.fields);
  final JsonMap fields;

  int? get pending => fields.integer('pending');
  int? get merged => fields.integer('merged');
  int? get dismissed => fields.integer('dismissed');
  int? get decided => fields.integer('decided');
  double? get precision => fields.decimal('precision');
  String? get basis => fields.str('basis');
}

/// `GET /leads/duplicates/reviews` payload (`data` object).
final class DuplicateReviewQueue {
  const DuplicateReviewQueue(this.fields);
  final JsonMap fields;

  List<DuplicateReview> get items => fields
      .nestedList('items')
      .map(DuplicateReview.new)
      .toList(growable: false);
  DuplicateQuality get quality => DuplicateQuality(fields.nested('quality'));
}

/// `POST /leads/duplicates/scan` payload: scan counters plus the
/// refreshed pending queue. `truncated` says when the server's
/// 2000-lead scan cap hid older leads.
final class DuplicateScanResult {
  const DuplicateScanResult(this.fields);
  final JsonMap fields;

  JsonMap get _scan => fields.nested('scan');
  int? get leadsScanned => _scan.integer('leads_scanned');
  int? get leadsTotal => _scan.integer('leads_total');
  bool get truncated => _scan.boolean('truncated') ?? false;
  int? get candidatesFound => _scan.integer('candidates_found');
  int? get newPairs => _scan.integer('new_pairs');
  int? get refreshedPairs => _scan.integer('refreshed_pairs');
  int? get alreadyDecidedPairs => _scan.integer('already_decided_pairs');
  String? get basis => _scan.str('basis');
  List<DuplicateReview> get items => fields
      .nestedList('items')
      .map(DuplicateReview.new)
      .toList(growable: false);
  DuplicateQuality get quality => DuplicateQuality(fields.nested('quality'));
}

/// Dismiss/merge decision payload: the decided pair plus updated
/// quality metrics. Merge also reports keeper/loser and the
/// working-record counts moved to the keeper.
final class DuplicateDecisionResult {
  const DuplicateDecisionResult(this.fields);
  final JsonMap fields;

  DuplicateReview? get item {
    final item = fields.nested('item');
    return item.isEmpty ? null : DuplicateReview(item);
  }

  DuplicateQuality get quality => DuplicateQuality(fields.nested('quality'));
  String? get keptLeadId => fields.str('kept_lead_id');
  String? get mergedLeadId => fields.str('merged_lead_id');
  JsonMap get moved => fields.nested('moved');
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
