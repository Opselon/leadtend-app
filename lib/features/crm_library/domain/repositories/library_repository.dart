import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/crm_library/domain/entities/library.dart';

/// Tag management & media library port (wave 51). Each operation
/// needs its own exact backend RBAC key; the backend enforces
/// RBAC + workspace isolation and this client only renders what
/// it is given. Nothing here is cached on device.
abstract interface class LibraryRepository {
  /// `GET /tags` (`tags.view`); limit clamps server-side (max 200).
  Future<Result<TagPage>> listTags({int limit = 50, int offset = 0});

  /// `GET /tags/{id}` (`tags.view`); 404 outside the workspace.
  Future<Result<WorkspaceTag>> getTag(String id);

  /// `PATCH /tags/{id}` (`tags.manage`); only provided fields are
  /// sent. The server trims values and treats blank/null as
  /// "unchanged", so a color cannot be cleared through this API.
  /// 409 when the name already exists in the workspace.
  Future<Result<WorkspaceTag>> patchTag(
    String id, {
    String? name,
    String? color,
  });

  /// `DELETE /tags/{id}` (`tags.manage`), 204; lead assignments
  /// cascade server-side.
  Future<Result<void>> deleteTag(String id);

  /// `GET /media` (`media.view`, scope `all` only — assigned-scope
  /// grants cover per-lead media, not the global library).
  /// [status] matches `license_status` OR `media_kind` server-side.
  Future<Result<MediaPage>> listMedia({
    int limit = 50,
    int offset = 0,
    String? status,
    String? leadId,
    String? accountId,
  });

  /// `POST /media` (`media.manage`; scope `all` when no [leadId]
  /// is linked), 201 with the created asset in a `data` envelope.
  /// [mediaKind] and [licenseStatus] must be backend enum values;
  /// [url] must start with http:// or https://. A duplicate URL
  /// in the workspace answers 409.
  Future<Result<MediaAsset>> createMedia({
    required String mediaKind,
    required String url,
    String? leadId,
    String? accountId,
    String? title,
    String? caption,
    String? source,
    String? sourceUrl,
    String? licenseStatus,
    String? licenseNotes,
    DateTime? capturedAt,
  });
}
