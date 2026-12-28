import 'package:leadtend_app/features/crm_prospecting/domain/entities/prospecting.dart';

/// Mirrors the backend search validation: the composed query
/// (keyword, else category + city) must not be empty, and a country
/// filter must be an ISO 3166-1 alpha-2 code. Returns an error
/// message, or null when the input is sendable.
String? validateProspectingSearch(ProspectingSearchInput input) {
  final composed = input.query.trim().isNotEmpty
      ? input.query.trim()
      : [input.category, input.city]
            .map((part) => part?.trim() ?? '')
            .where((part) => part.isNotEmpty)
            .join(' ');
  if (composed.isEmpty) {
    return 'Enter a keyword, category or city to search.';
  }
  final country = input.country?.trim() ?? '';
  if (country.isNotEmpty && !RegExp(r'^[A-Za-z]{2}$').hasMatch(country)) {
    return 'Country must be a 2-letter code, e.g. DE.';
  }
  return null;
}

/// Mirrors the backend save validation for the segment override.
String? validateProspectSegment(String? segment) {
  if (segment != null && !prospectSegments.contains(segment)) {
    return 'Choose a valid segment.';
  }
  return null;
}
