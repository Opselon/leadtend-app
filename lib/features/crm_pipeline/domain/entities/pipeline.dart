/// Sales pipeline aggregates (opportunities + pipeline stages) from the
/// real API. Pure Dart; fields mirror OpportunityResponse /
/// PipelineStageResponse / OpportunityStageHistoryResponse in the
/// backend OpenAPI contract.
final class PipelineStage {
  const PipelineStage({
    required this.id,
    required this.name,
    required this.position,
    this.isWon = false,
    this.isLost = false,
    this.createdAt,
    this.updatedAt,
  });
  final String id;
  final String name;
  final int position;
  final bool isWon;
  final bool isLost;
  final DateTime? createdAt;
  final DateTime? updatedAt;
}

final class Opportunity {
  const Opportunity({
    required this.id,
    required this.stageId,
    required this.name,
    required this.status,
    this.accountId,
    this.accountName,
    this.leadId,
    this.leadBusinessName,
    this.ownerUserId,
    this.amountUsd,
    this.probabilityPercent,
    this.serviceCode,
    this.expectedCloseDate,
    this.createdAt,
    this.updatedAt,
  });
  final String id;
  final String stageId;
  final String name;

  /// Backend OpportunityStatusDto: open / won / lost (verbatim).
  final String status;
  final String? accountId;
  final String? accountName;
  final String? leadId;
  final String? leadBusinessName;
  final String? ownerUserId;

  /// Whole USD, not cents; null = amount unknown (server contract).
  final int? amountUsd;

  /// Forecast inputs. The plain OpportunityResponse does not carry
  /// them, so they stay null (not reported) until the forecast
  /// PATCH response reports the full opportunity row.
  final int? probabilityPercent;
  final String? serviceCode;
  final DateTime? expectedCloseDate;
  final DateTime? createdAt;
  final DateTime? updatedAt;
}

final class OpportunityHistoryEntry {
  const OpportunityHistoryEntry({
    required this.id,
    required this.toStageId,
    this.fromStageId,
    this.reason,
    this.createdAt,
  });
  final String id;
  final String toStageId;
  final String? fromStageId;
  final String? reason;
  final DateTime? createdAt;
}

/// OpportunityStatusDto values (OpenAPI enum).
const opportunityStatuses = <String>['open', 'won', 'lost'];

/// Write payload for create/patch opportunity. On create the server
/// requires name + stage_id + at least one of account_id / lead_id.
/// Null optional fields are omitted; the backend treats absent as
/// unchanged on patch, so the UI never pretends it can clear a field.
final class OpportunityDraft {
  const OpportunityDraft({
    required this.name,
    this.stageId,
    this.accountId,
    this.leadId,
    this.amountUsd,
    this.expectedCloseDate,
  });
  final String name;
  final String? stageId;
  final String? accountId;
  final String? leadId;
  final int? amountUsd;
  final DateTime? expectedCloseDate;
}

final class StageDraft {
  const StageDraft({
    required this.name,
    this.position,
    this.isWon = false,
    this.isLost = false,
  });
  final String name;

  /// Null on create = server appends after the last stage.
  final int? position;
  final bool isWon;
  final bool isLost;
}

/// Link option for the account/lead pickers (id + real display name).
final class LinkOption {
  const LinkOption(this.id, this.label);
  final String id;
  final String label;
}
