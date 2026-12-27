import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/features/services/domain/entities/service.dart';

abstract final class ServiceModels {
  static Page<ServiceOffering> page(JsonMap json) => Page(
        items: json
            .nestedList('items')
            .map((item) => ServiceOffering(JsonRecord(item)))
            .toList(growable: false),
        total: json.integer('total') ?? 0,
        limit: json.integer('limit') ?? 0,
        offset: json.integer('offset') ?? 0,
      );

  static ServicePlans plans(JsonMap json) => ServicePlans(
        serviceCode: json.str('service_code') ?? '',
        tiers: json.nestedList('tiers').map(ServiceTier.new).toList(),
        addons: json.nestedList('addons').map(ServiceAddon.new).toList(),
        customizationFields: json
            .nestedList('customization_fields')
            .map(CustomizationField.new)
            .toList(),
      );
}
