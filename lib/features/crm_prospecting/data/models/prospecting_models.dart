import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/features/crm_prospecting/domain/entities/prospecting.dart';

/// Anti-corruption mappers: prospecting DTOs -> domain entities.
/// Verified against backend source (`features/prospecting.rs` +
/// `api-contracts/prospecting.rs`), not only the OpenAPI text:
/// bare objects, history `{items}` with the stored request JSON in
/// `query`. Missing fields stay null; nothing is invented.
abstract final class ProspectingModels {
  static ProviderStatus providerStatus(JsonMap json) => ProviderStatus(
    provider: json.str('provider') ?? 'unavailable',
    attribution: json.str('attribution'),
  );

  static PlaceSummary place(JsonMap json) => PlaceSummary(
    placeId: json.str('place_id') ?? '',
    name: json.str('name') ?? '',
    category: json.str('category'),
    city: json.str('city'),
    countryCode: json.str('country_code'),
    address: json.str('address'),
    phone: json.str('phone'),
    websiteUrl: json.str('website_url'),
    rating: json.decimal('rating'),
    reviewCount: json.integer('review_count'),
    // The server derives has_website from the URL on save; trust
    // the flag when present, else the URL presence.
    hasWebsite: json.boolean('has_website') ?? json.str('website_url') != null,
  );

  static ProspectingSearchPage searchPage(JsonMap json) =>
      ProspectingSearchPage(
        results: json.nestedList('results').map(place).toList(),
        nextPageToken: json.str('next_page_token'),
        provider: json.str('provider') ?? '',
        attribution: json.str('attribution'),
      );

  static JsonMap searchBody(ProspectingSearchInput input) => {
    'query': input.query.trim(),
    'country': ?_clean(input.country)?.toUpperCase(),
    'city': ?_clean(input.city),
    'category': ?_clean(input.category),
    'page_token': ?_clean(input.pageToken),
  };

  /// Full place summary plus overrides, per `SaveProspectRequest`.
  /// `assigned_to` is deliberately not sent: assigned-scope savers
  /// keep the lead server-side, and assigning someone else needs
  /// `leads.assign` (all) — assignment happens in Leads.
  static JsonMap saveBody(
    PlaceSummary place, {
    required String provider,
    String? segment,
    String? notes,
  }) => {
    'place_id': place.placeId,
    'name': place.name,
    'category': ?place.category,
    'city': ?place.city,
    'country_code': ?place.countryCode,
    'address': ?place.address,
    'phone': ?place.phone,
    'website_url': ?place.websiteUrl,
    'rating': ?place.rating,
    'review_count': ?place.reviewCount,
    'has_website': place.hasWebsite,
    'provider': ?_clean(provider),
    'segment': ?segment,
    'notes': ?_clean(notes),
  };

  static SavedProspectLead savedLead(JsonMap json) => SavedProspectLead(
    id: json.str('id') ?? '',
    businessName: json.str('business_name') ?? '',
    segment: json.str('segment') ?? '',
    status: json.str('status') ?? '',
    placeId: json.str('place_id'),
    assignedTo: json.str('assigned_to'),
  );

  static SearchHistoryEntry historyEntry(JsonMap json) {
    final query = json.nested('query');
    return SearchHistoryEntry(
      id: json.str('id') ?? '',
      queryText: query.str('query') ?? '',
      country: query.str('country'),
      city: query.str('city'),
      category: query.str('category'),
      provider: json.str('provider') ?? '',
      resultCount: json.integer('result_count') ?? 0,
      createdAt: json.date('created_at'),
    );
  }

  static List<SearchHistoryEntry> history(JsonMap json) =>
      json.nestedList('items').map(historyEntry).toList();

  static String? _clean(String? value) {
    final trimmed = value?.trim() ?? '';
    return trimmed.isEmpty ? null : trimmed;
  }
}
