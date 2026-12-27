import 'package:leadtend_app/features/crm_leads/domain/entities/lead.dart';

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
