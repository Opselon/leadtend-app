import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/features/crm_leads/domain/entities/lead.dart';

abstract final class LeadModels {
  static Lead lead(JsonMap json) {
    final nested = json.nested('lead');
    return Lead(JsonRecord(nested.isEmpty ? json : nested));
  }

  static Page<Lead> page(JsonMap json) => Page(
        items: json.nestedList('items').map(lead).toList(growable: false),
        total: json.integer('total') ?? 0,
        limit: json.integer('limit') ?? 0,
        offset: json.integer('offset') ?? 0,
      );
}
