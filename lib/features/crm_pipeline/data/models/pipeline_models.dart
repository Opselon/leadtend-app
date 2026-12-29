import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/features/crm_pipeline/domain/entities/pipeline.dart';

/// Anti-corruption mappers: OpenAPI DTOs -> domain entities. Missing
/// fields stay null; nothing is invented.
abstract final class PipelineModels {
  static PipelineStage stage(JsonMap json) => PipelineStage(
    id: json.str('id') ?? '',
    name: json.str('name') ?? '',
    position: json.integer('position') ?? 0,
    isWon: json.boolean('is_won') ?? false,
    isLost: json.boolean('is_lost') ?? false,
    createdAt: json.date('created_at'),
    updatedAt: json.date('updated_at'),
  );

  static Opportunity opportunity(JsonMap json) => Opportunity(
    id: json.str('id') ?? '',
    stageId: json.str('stage_id') ?? '',
    name: json.str('name') ?? '',
    status: json.str('status') ?? '',
    accountId: json.str('account_id'),
    accountName: json.str('account_name'),
    leadId: json.str('lead_id'),
    leadBusinessName: json.str('lead_business_name'),
    ownerUserId: json.str('owner_user_id'),
    amountUsd: json.integer('amount_usd'),
    probabilityPercent: json.integer('probability_percent'),
    serviceCode: json.str('service_code'),
    expectedCloseDate: json.date('expected_close_date'),
    createdAt: json.date('created_at'),
    updatedAt: json.date('updated_at'),
  );

  static OpportunityHistoryEntry historyEntry(JsonMap json) =>
      OpportunityHistoryEntry(
        id: json.str('id') ?? '',
        toStageId: json.str('to_stage_id') ?? '',
        fromStageId: json.str('from_stage_id'),
        reason: json.str('reason'),
        createdAt: json.date('created_at'),
      );

  static Page<Opportunity> opportunityPage(JsonMap json) => Page(
    items: json.nestedList('items').map(opportunity).toList(),
    total: json.integer('total') ?? 0,
    limit: json.integer('limit') ?? 0,
    offset: json.integer('offset') ?? 0,
  );

  static List<PipelineStage> stageList(JsonMap json) =>
      json.nestedList('items').map(stage).toList();

  static List<OpportunityHistoryEntry> historyList(JsonMap json) =>
      json.nestedList('items').map(historyEntry).toList();

  static String _dateOnly(DateTime value) =>
      '${value.year.toString().padLeft(4, '0')}-'
      '${value.month.toString().padLeft(2, '0')}-'
      '${value.day.toString().padLeft(2, '0')}';

  /// Exact CreateOpportunityRequest fields (stage_id required there).
  static JsonMap createOpportunityBody(OpportunityDraft draft) => {
    'name': draft.name.trim(),
    'stage_id': draft.stageId,
    if (draft.accountId != null) 'account_id': draft.accountId,
    if (draft.leadId != null) 'lead_id': draft.leadId,
    if (draft.amountUsd != null) 'amount_usd': draft.amountUsd,
    if (draft.expectedCloseDate != null)
      'expected_close_date': _dateOnly(draft.expectedCloseDate!),
  };

  /// Exact PatchOpportunityRequest fields. Stage changes go through
  /// /move (history + derived status), never through patch here.
  static JsonMap patchOpportunityBody(OpportunityDraft draft) => {
    'name': draft.name.trim(),
    if (draft.accountId != null) 'account_id': draft.accountId,
    if (draft.leadId != null) 'lead_id': draft.leadId,
    if (draft.amountUsd != null) 'amount_usd': draft.amountUsd,
    if (draft.expectedCloseDate != null)
      'expected_close_date': _dateOnly(draft.expectedCloseDate!),
  };

  /// Exact PatchOpportunityForecastRequest fields. Null inputs are
  /// omitted: the server COALESCEs, so omitted = unchanged and a
  /// value can never be cleared through this contract.
  static JsonMap forecastBody({int? probabilityPercent, String? serviceCode}) =>
      {
        'probability_percent': ?probabilityPercent,
        if (serviceCode != null && serviceCode.trim().isNotEmpty)
          'service_code': serviceCode.trim(),
      };

  /// Exact MoveOpportunityRequest fields.
  static JsonMap moveBody({required String stageId, String? reason}) => {
    'stage_id': stageId,
    if (reason != null && reason.trim().isNotEmpty) 'reason': reason.trim(),
  };

  /// Exact CreatePipelineStageRequest / PatchPipelineStageRequest
  /// fields. Position omitted on create = server appends.
  static JsonMap stageBody(StageDraft draft) => {
    'name': draft.name.trim(),
    if (draft.position != null) 'position': draft.position,
    'is_won': draft.isWon,
    'is_lost': draft.isLost,
  };
}
