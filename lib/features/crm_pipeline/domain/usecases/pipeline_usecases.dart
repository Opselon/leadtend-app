import 'package:leadtend_app/features/crm_pipeline/domain/entities/pipeline.dart';

/// Client-side guards mirroring backend validation, so obviously
/// invalid submissions never round-trip. The server stays authoritative
/// and its error envelope is shown verbatim when it disagrees.
String? validateOpportunityDraft(
  OpportunityDraft draft, {
  required bool isCreate,
}) {
  if (draft.name.trim().isEmpty) return 'Name must not be empty.';
  if (isCreate && (draft.stageId == null || draft.stageId!.isEmpty)) {
    return 'Choose a pipeline stage.';
  }
  if (isCreate && draft.accountId == null && draft.leadId == null) {
    return 'Link an account or a lead — the server requires at least one.';
  }
  if (draft.amountUsd != null && draft.amountUsd! < 0) {
    return 'Amount must not be negative.';
  }
  return null;
}

String? validateStageDraft(StageDraft draft) {
  if (draft.name.trim().isEmpty) return 'Name must not be empty.';
  if (draft.isWon && draft.isLost) {
    return 'A stage cannot be both won and lost.';
  }
  return null;
}

/// Subtitle line for an opportunity row; only real fields.
String opportunitySubtitle(Opportunity opportunity, String? stageName) {
  final parts = <String>[
    ?stageName,
    ?opportunity.accountName,
    ?opportunity.leadBusinessName,
  ];
  return parts.join(' · ');
}

/// Stage name lookup; null when stages are not visible to the session.
String? stageNameOf(List<PipelineStage> stages, String stageId) {
  for (final stage in stages) {
    if (stage.id == stageId) return stage.name;
  }
  return null;
}
