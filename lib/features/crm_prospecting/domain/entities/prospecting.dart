/// Prospecting domain (wave 28). Provider results are transient:
/// shown to staff and persisted only when a prospect is explicitly
/// saved as a lead server-side. Nothing here is cached on device.
library;

/// Active places provider (`GET /prospecting/provider`). The
/// endpoint has no rbac_guard permission (any authenticated
/// workspace member); the UI still only fetches it inside the
/// permission-gated prospecting page. `unavailable` means no
/// provider API key is configured server-side — search then
/// answers 503; there is no mock provider.
final class ProviderStatus {
  const ProviderStatus({required this.provider, this.attribution});
  final String provider;
  final String? attribution;
  bool get isAvailable => provider != 'unavailable' && provider.isNotEmpty;
}

/// One transient place result (`PlaceSummaryDto`).
final class PlaceSummary {
  const PlaceSummary({
    required this.placeId,
    required this.name,
    this.category,
    this.city,
    this.countryCode,
    this.address,
    this.phone,
    this.websiteUrl,
    this.rating,
    this.reviewCount,
    required this.hasWebsite,
  });
  final String placeId;
  final String name;
  final String? category;
  final String? city;
  final String? countryCode;
  final String? address;
  final String? phone;
  final String? websiteUrl;
  final double? rating;
  final int? reviewCount;
  final bool hasWebsite;

  /// Segment the server derives on save when no override is sent.
  String get derivedSegment => hasWebsite ? 'website_upgrade' : 'no_website';
}

/// One search page (`ProspectingSearchResponse`, bare object).
final class ProspectingSearchPage {
  const ProspectingSearchPage({
    required this.results,
    this.nextPageToken,
    required this.provider,
    this.attribution,
  });
  final List<PlaceSummary> results;
  final String? nextPageToken;
  final String provider;
  final String? attribution;
}

/// Search inputs (`ProspectingSearchRequest`). The server composes
/// the query from category + city when [query] is empty, and
/// rejects a fully empty search.
final class ProspectingSearchInput {
  const ProspectingSearchInput({
    this.query = '',
    this.country,
    this.city,
    this.category,
    this.pageToken,
  });
  final String query;
  final String? country;
  final String? city;
  final String? category;
  final String? pageToken;

  ProspectingSearchInput withPageToken(String? token) => ProspectingSearchInput(
    query: query,
    country: country,
    city: city,
    category: category,
    pageToken: token,
  );
}

/// The lead created by `POST /prospecting/save` (201 `LeadResponse`;
/// only the fields this slice renders — the full lead lives in the
/// Leads module).
final class SavedProspectLead {
  const SavedProspectLead({
    required this.id,
    required this.businessName,
    required this.segment,
    required this.status,
    this.placeId,
    this.assignedTo,
  });
  final String id;
  final String businessName;
  final String segment;
  final String status;
  final String? placeId;
  final String? assignedTo;
}

/// One recorded search (`GET /prospecting/history` item). [query]
/// is the serialized `PlacesSearchRequest` the server stored:
/// query/country/city/category/page_token, nulls included.
final class SearchHistoryEntry {
  const SearchHistoryEntry({
    required this.id,
    required this.queryText,
    this.country,
    this.city,
    this.category,
    required this.provider,
    required this.resultCount,
    this.createdAt,
  });
  final String id;
  final String queryText;
  final String? country;
  final String? city;
  final String? category;
  final String provider;
  final int resultCount;
  final DateTime? createdAt;
}

/// Segment overrides the save endpoint accepts (`SegmentDto`).
const prospectSegments = <String>['no_website', 'website_upgrade'];
