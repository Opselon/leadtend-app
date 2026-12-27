import 'package:leadtend_app/core/domain/json_record.dart';

/// Public service catalog entry (real published pricing).
final class ServiceOffering {
  const ServiceOffering(this.record);
  final JsonRecord record;
  JsonMap get fields => record.fields;

  String get code => fields.str('service_code') ?? '';
  String get name => fields.str('service_name') ?? code;
  String? get group => fields.str('service_group');
  String? get tagline => fields.str('tagline');
  String? get priceLabel => fields.str('price_label');
  String? get priceType => fields.str('price_type');
  String? get billingPeriod => fields.str('billing_period');
  int? get basePriceUsd => fields.integer('base_price_usd');
  int? get effectivePriceUsd => fields.integer('effective_price_usd');
  int? get discountPercent => fields.integer('discount_percent');
  String get currency => fields.str('currency') ?? 'USD';
}

final class ServiceTier {
  const ServiceTier(this.fields);
  final JsonMap fields;
  String get tierKey => fields.str('tier_key') ?? '';
  String get name => fields.str('name') ?? tierKey;
  String? get tagline => fields.str('tier_tagline');
  int? get priceUsd => fields.integer('price_usd');
  String? get billingPeriod => fields.str('billing_period');
  bool get recommended => fields.boolean('is_recommended') ?? false;
  List<String> get features => fields.stringList('features');
}

final class ServiceAddon {
  const ServiceAddon(this.fields);
  final JsonMap fields;
  String get key => fields.str('addon_key') ?? '';
  String get title => fields.str('title') ?? key;
  String? get category => fields.str('category');
  String? get description => fields.str('description');
  String get inputType => fields.str('input_type') ?? 'toggle';
  int? get minPriceUsd => fields.integer('min_price_usd');
}

final class CustomizationField {
  const CustomizationField(this.fields);
  final JsonMap fields;
  String get key => fields.str('key') ?? '';
  String get label => fields.str('label') ?? key;
  String get type => fields.str('type') ?? 'text';
  List<String> get options => fields.stringList('options');
}

final class ServicePlans {
  const ServicePlans({
    required this.serviceCode,
    required this.tiers,
    required this.addons,
    required this.customizationFields,
  });
  final String serviceCode;
  final List<ServiceTier> tiers;
  final List<ServiceAddon> addons;
  final List<CustomizationField> customizationFields;
}
