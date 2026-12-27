import 'package:leadtend_app/core/domain/json_record.dart';

/// Internal CRM lead (staff only; backend RBAC + RLS enforced).
final class Lead {
  const Lead(this.record);
  final JsonRecord record;
  JsonMap get fields => record.fields;

  String get id => record.id;
  String get businessName => fields.str('business_name') ?? 'Untitled lead';
  String? get status => fields.str('status');
  String? get segment => fields.str('segment');
  String? get category => fields.str('category');
  String? get city => fields.str('city');
  String? get countryCode => fields.str('country_code');
  String? get address => fields.str('address');
  String? get phone => fields.str('phone');
  String? get email => fields.str('email');
  String? get websiteUrl => fields.str('website_url');
  String? get websiteStatus => fields.str('website_status');
  double? get rating => fields.decimal('rating');
  int? get reviewCount => fields.integer('review_count');
  int? get proposedPriceUsd => fields.integer('proposed_price_usd');
  String? get proposedPackage => fields.str('proposed_package');
  int? get successProbability => fields.integer('success_probability');
  bool get doNotContact => fields.boolean('do_not_contact') ?? false;
  String? get notes => fields.str('notes');
  DateTime? get createdAt => record.createdAt;
  DateTime? get updatedAt => record.updatedAt;
  List<JsonMap> get contactPoints => fields.nestedList('contact_points');
  List<JsonMap> get analysisPoints => fields.nestedList('analysis_points');

  String get locationLabel =>
      [city, countryCode].whereType<String>().join(', ');
}

abstract final class LeadStatuses {
  static const all = [
    'new',
    'qualified',
    'contacted',
    'follow_up',
    'meeting',
    'proposal',
    'won',
    'lost',
  ];
}
