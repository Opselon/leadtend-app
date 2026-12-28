/// Outreach planner domain (wave 25). Planning NEVER sends: the
/// backend contract states `sent` is always false and queue statuses
/// are planned/done/skipped/cancelled — there is no sent state and
/// this client exposes no send action.
final class OutreachSettings {
  const OutreachSettings({
    required this.dailyCap,
    required this.windowStart,
    required this.windowEnd,
    required this.persisted,
    this.updatedAt,
  });
  final int dailyCap;
  final String windowStart;
  final String windowEnd;

  /// False = built-in defaults, never saved by an admin.
  final bool persisted;
  final DateTime? updatedAt;
}

final class OutreachQueueItem {
  const OutreachQueueItem({
    required this.id,
    required this.leadId,
    required this.businessName,
    required this.channel,
    required this.status,
    required this.priority,
    this.countryCode,
    this.plannedDate,
    this.plannedAt,
    this.timezone,
    this.windowStart,
    this.windowEnd,
    this.reason,
    this.messageDraftId,
    this.senderIdentityId,
    this.createdAt,
    this.updatedAt,
  });
  final String id;
  final String leadId;
  final String businessName;
  final String channel;
  final String status;
  final int priority;
  final String? countryCode;
  final String? plannedDate;
  final DateTime? plannedAt;
  final String? timezone;
  final String? windowStart;
  final String? windowEnd;
  final String? reason;
  final String? messageDraftId;
  final String? senderIdentityId;
  final DateTime? createdAt;
  final DateTime? updatedAt;
  bool get isPlanned => status == 'planned';
}

final class OutreachQueuePage {
  const OutreachQueuePage({
    required this.items,
    required this.total,
    required this.dailyCap,
  });
  final List<OutreachQueueItem> items;
  final int total;
  final int dailyCap;
}

final class FirstBatchCandidate {
  const FirstBatchCandidate({
    required this.leadId,
    required this.businessName,
    required this.segment,
    required this.status,
    required this.hasApprovedDraft,
    required this.timezone,
    required this.timezoneKnown,
    required this.reasons,
    this.city,
    this.countryCode,
    this.industryGroup,
    this.contactability,
    this.priorityRank,
    this.successProbability,
  });
  final String leadId;
  final String businessName;
  final String segment;
  final String status;
  final bool hasApprovedDraft;
  final String timezone;
  final bool timezoneKnown;
  final List<String> reasons;
  final String? city;
  final String? countryCode;
  final String? industryGroup;
  final int? contactability;
  final int? priorityRank;
  final int? successProbability;
}

final class FirstBatch {
  const FirstBatch({required this.items, required this.dailyCap});
  final List<FirstBatchCandidate> items;
  final int dailyCap;
}

final class Suppression {
  const Suppression({
    required this.id,
    required this.leadId,
    required this.reason,
    required this.source,
    this.channel,
    this.createdAt,
  });
  final String id;
  final String leadId;
  final String reason;
  final String source;

  /// Null = every channel (also sets do_not_contact server-side).
  final String? channel;
  final DateTime? createdAt;
}

/// Exact EnqueueOutreachRequest. Planning only — never sends.
final class EnqueueDraft {
  const EnqueueDraft({
    required this.leadId,
    required this.channel,
    this.reason,
    this.priority,
  });
  final String leadId;
  final String channel;
  final String? reason;
  final int? priority;
}

/// Exact CreateSuppressionRequest (source defaults server-side).
final class SuppressionDraft {
  const SuppressionDraft({
    required this.leadId,
    required this.reason,
    this.channel,
  });
  final String leadId;
  final String reason;
  final String? channel;
}

abstract final class OutreachChannels {
  static const all = [
    'email',
    'whatsapp',
    'instagram',
    'telegram',
    'sms',
    'other',
  ];
}

abstract final class OutreachStatuses {
  static const all = ['planned', 'done', 'skipped', 'cancelled'];
}
