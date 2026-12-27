import 'package:leadtend_app/features/crm_growth/domain/entities/growth.dart';

/// Client-side guards mirroring backend validation, so obviously
/// invalid submissions never round-trip. The server stays
/// authoritative and its error envelope is shown verbatim.
String? validateSegmentDraft(SegmentDraft draft) {
  if (draft.name.trim().isEmpty) return 'Segment name must not be empty.';
  final d = draft.definition;
  if (d.status != null && !leadStatuses.contains(d.status)) {
    return 'Choose a valid lead status.';
  }
  if (d.segment != null && !prospectSegments.contains(d.segment)) {
    return 'Choose a valid prospect segment.';
  }
  if (d.hasChannel != null && !contactChannels.contains(d.hasChannel)) {
    return 'Choose a valid channel.';
  }
  if (d.minRating != null && (d.minRating! < 0 || d.minRating! > 5)) {
    return 'Minimum rating must be between 0 and 5.';
  }
  if (d.minReviewCount != null && d.minReviewCount! < 0) {
    return 'Minimum reviews must not be negative.';
  }
  if (d.countryCode != null &&
      d.countryCode!.trim().isNotEmpty &&
      d.countryCode!.trim().length != 2) {
    return 'Country code must be 2 letters.';
  }
  return null;
}

String? validateSenderProfileDraft(SenderProfileDraft draft) {
  if (!senderChannels.contains(draft.channel)) return 'Choose a channel.';
  if (draft.displayName.trim().isEmpty) {
    return 'Display name must not be empty.';
  }
  if (draft.handleOrAddress.trim().isEmpty) {
    return 'Handle or address must not be empty.';
  }
  final url = draft.profileUrl?.trim() ?? '';
  if (url.isNotEmpty) {
    final uri = Uri.tryParse(url);
    if (uri == null || !(uri.isScheme('https') || uri.isScheme('http'))) {
      return 'Profile URL must start with https:// or http://.';
    }
  }
  if (draft.channel == 'email' && !draft.handleOrAddress.trim().contains('@')) {
    return 'Enter a valid email address.';
  }
  return null;
}

/// Human-readable filter summary; only set fields, never invented.
List<String> segmentFilterLabels(SegmentDefinition d) => [
  if (d.search != null) 'Search: ${d.search}',
  if (d.category != null) 'Category: ${d.category}',
  if (d.city != null) 'City: ${d.city}',
  if (d.countryCode != null) 'Country: ${d.countryCode}',
  if (d.status != null) 'Status: ${d.status}',
  if (d.segment != null) 'Segment: ${d.segment}',
  if (d.hasChannel != null) 'Has channel: ${d.hasChannel}',
  if (d.minRating != null) 'Rating ≥ ${d.minRating}',
  if (d.minReviewCount != null) 'Reviews ≥ ${d.minReviewCount}',
  if (d.assignedTo != null) 'Assigned to: ${d.assignedTo}',
  if (d.tagIds.isNotEmpty) '${d.tagIds.length} required tag(s)',
];
