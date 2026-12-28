import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/features/crm_sender_profiles/domain/entities/sender_profile.dart';

/// Anti-corruption mappers: sender-profile DTOs -> domain
/// entities. List rows are bare `SenderProfileResponse`
/// objects inside `{items}`; create/update answer the bare
/// row (a `{data}` wrapper, if one ever appears, is
/// unwrapped tolerantly). Missing fields stay null/empty;
/// nothing is invented.
abstract final class SenderProfileModels {
  static SenderProfile profile(JsonMap json) => SenderProfile(
    id: json.str('id') ?? '',
    workspaceId: json.str('workspace_id') ?? '',
    channel: json.str('channel') ?? '',
    displayName: json.str('display_name') ?? '',
    handleOrAddress: json.str('handle_or_address') ?? '',
    profileUrl: json.str('profile_url'),
    signature: json.str('signature'),
    isDefault: json.boolean('is_default') ?? false,
    isActive: json.boolean('is_active') ?? false,
    createdBy: json.str('created_by'),
    createdAt: json.date('created_at'),
    updatedAt: json.date('updated_at'),
  );

  static List<SenderProfile> list(JsonMap json) =>
      json.nestedList('items').map(profile).toList();

  static SenderProfile saved(JsonMap json) {
    final data = json.nested('data');
    return profile(data.str('id') != null ? data : json);
  }

  /// Exact request keys only. Name and handle are trimmed
  /// (the server trims them too); empty profile URL /
  /// signature are explicit null; both flags are always sent
  /// so a full-replace update never hits the server defaults
  /// (omitted `is_default` -> false, `is_active` -> true).
  static JsonMap body(SenderProfileInput input) => {
    'channel': input.channel,
    'display_name': input.displayName.trim(),
    'handle_or_address': input.handleOrAddress.trim(),
    'profile_url': _clean(input.profileUrl),
    'signature': _clean(input.signature),
    'is_default': input.isDefault,
    'is_active': input.isActive,
  };

  static String? _clean(String? value) {
    final trimmed = value?.trim() ?? '';
    return trimmed.isEmpty ? null : trimmed;
  }
}
