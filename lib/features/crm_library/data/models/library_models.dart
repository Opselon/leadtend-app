import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/features/crm_library/domain/entities/library.dart';

/// Anti-corruption mappers: tag responses are top-level; the
/// media list is the Wave6 `items`/`total` envelope and media
/// create wraps the row in `data`. Payloads pass through
/// verbatim — no invented fields.
abstract final class LibraryModels {
  static TagPage tagPage(JsonMap json) => TagPage(json);

  static WorkspaceTag tag(JsonMap json) => WorkspaceTag(json);

  static MediaPage mediaPage(
    JsonMap json, {
    required int limit,
    required int offset,
  }) => MediaPage(json, limit: limit, offset: offset);

  static MediaAsset mediaAsset(JsonMap json) => MediaAsset(json.nested('data'));
}
