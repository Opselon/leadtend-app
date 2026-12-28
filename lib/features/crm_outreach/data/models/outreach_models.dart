import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/features/crm_outreach/domain/entities/outreach.dart';

/// Anti-corruption mappers: OpenAPI DTOs -> domain entities.
/// Missing fields stay null; nothing is invented.
abstract final class OutreachModels {
  static OutreachSettings settings(JsonMap json) => OutreachSettings(
    dailyCap: json.integer('daily_cap') ?? 0,
    windowStart: json.str('window_start') ?? '',
    windowEnd: json.str('window_end') ?? '',
    persisted: json.boolean('persisted') ?? false,
    updatedAt: json.date('updated_at'),
  );

  static JsonMap settingsBody({
    required int dailyCap,
    required String windowStart,
    required String windowEnd,
  }) => {
    'daily_cap': dailyCap,
    'window_start': windowStart,
    'window_end': windowEnd,
  };

  static OutreachQueueItem item(JsonMap json) => OutreachQueueItem(
    id: json.str('id') ?? '',
    leadId: json.str('lead_id') ?? '',
    businessName: json.str('business_name') ?? '',
    channel: json.str('channel') ?? '',
    status: json.str('status') ?? '',
    priority: json.integer('priority') ?? 0,
    countryCode: json.str('country_code'),
    plannedDate: json.str('planned_date'),
    plannedAt: json.date('planned_at'),
    timezone: json.str('timezone'),
    windowStart: json.str('window_start'),
    windowEnd: json.str('window_end'),
    reason: json.str('reason'),
    messageDraftId: json.str('message_draft_id'),
    senderIdentityId: json.str('sender_identity_id'),
    createdAt: json.date('created_at'),
    updatedAt: json.date('updated_at'),
  );

  static OutreachQueuePage queuePage(JsonMap json) => OutreachQueuePage(
    items: json.nestedList('items').map(item).toList(),
    total: json.integer('total') ?? 0,
    dailyCap: json.integer('daily_cap') ?? 0,
  );

  static JsonMap enqueueBody(EnqueueDraft draft) => {
    'lead_id': draft.leadId,
    'channel': draft.channel,
    if (draft.reason != null && draft.reason!.trim().isNotEmpty)
      'reason': draft.reason!.trim(),
    'priority': ?draft.priority,
  };

  static FirstBatchCandidate candidate(JsonMap json) => FirstBatchCandidate(
    leadId: json.str('lead_id') ?? '',
    businessName: json.str('business_name') ?? '',
    segment: json.str('segment') ?? '',
    status: json.str('status') ?? '',
    hasApprovedDraft: json.boolean('has_approved_draft') ?? false,
    timezone: json.str('timezone') ?? '',
    timezoneKnown: json.boolean('timezone_known') ?? false,
    reasons: json.stringList('reasons'),
    city: json.str('city'),
    countryCode: json.str('country_code'),
    industryGroup: json.str('industry_group'),
    contactability: json.integer('contactability'),
    priorityRank: json.integer('priority_rank'),
    successProbability: json.integer('success_probability'),
  );

  static FirstBatch firstBatch(JsonMap json) => FirstBatch(
    items: json.nestedList('items').map(candidate).toList(),
    dailyCap: json.integer('daily_cap') ?? 0,
  );

  static Suppression suppression(JsonMap json) => Suppression(
    id: json.str('id') ?? '',
    leadId: json.str('lead_id') ?? '',
    reason: json.str('reason') ?? '',
    source: json.str('source') ?? '',
    channel: json.str('channel'),
    createdAt: json.date('created_at'),
  );

  static Page<Suppression> suppressionPage(JsonMap json) => Page(
    items: json.nestedList('items').map(suppression).toList(),
    total: json.integer('total') ?? 0,
    limit: json.integer('limit') ?? 0,
    offset: json.integer('offset') ?? 0,
  );

  static JsonMap suppressionBody(SuppressionDraft draft) => {
    'lead_id': draft.leadId,
    'reason': draft.reason.trim(),
    'channel': draft.channel,
    'source': 'manual',
  };
}
