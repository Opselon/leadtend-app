import 'package:leadtend_app/features/crm_leads/domain/entities/lead.dart';
import 'package:leadtend_app/features/crm_leads/domain/entities/lead_subresources.dart';

/// Next pipeline statuses the UI may offer. The backend validates the
/// transition authoritatively; this only avoids obviously invalid offers.
List<String> nextLeadStatuses(String? current) {
  const order = LeadStatuses.all;
  if (current == null) return order;
  if (current == 'won') return const ['follow_up'];
  if (current == 'lost') return const ['new'];
  final index = order.indexOf(current);
  if (index < 0) return order;
  return [
    for (var i = index + 1; i < order.length; i++)
      if (order[i] != 'lost') order[i],
    'lost',
  ];
}

/// Groups analysis points by kind, preserving first-seen kind order.
/// Points without a kind land under `other` — never dropped.
Map<String, List<AnalysisPoint>> groupAnalysisPoints(
  List<AnalysisPoint> points,
) {
  final grouped = <String, List<AnalysisPoint>>{};
  for (final point in points) {
    final kind = point.kind;
    grouped
        .putIfAbsent(
          kind == null || kind.isEmpty ? 'other' : kind,
          () => [],
        )
        .add(point);
  }
  return grouped;
}

/// Drafts still waiting for a human decision. Approval never sends.
int awaitingApprovalCount(List<MessageDraft> drafts) =>
    drafts.where((d) => d.awaitingApproval).length;
