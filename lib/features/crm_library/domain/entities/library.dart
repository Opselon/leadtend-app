import 'package:leadtend_app/core/domain/json_record.dart';

/// Tag management & global media library (wave 51). Entities wrap
/// the backend's documented JSON verbatim (`TagResponse`,
/// `TagListResponse`, Wave6 `items`/`total` list envelope and the
/// `data` object envelope on create); a missing field stays null
/// and the UI shows an honest empty state — nothing is invented.

/// One workspace tag (`GET /tags`, `GET /tags/{id}`, `tags.view`).
/// [leadCount] is loaded on list/detail; the PATCH response does
/// not carry it (null = not loaded, never zero).
final class WorkspaceTag {
  const WorkspaceTag(this.fields);
  final JsonMap fields;

  String get id => fields.str('id') ?? '';
  String get name => fields.str('name') ?? 'Untitled tag';
  String? get color => fields.str('color');
  int? get leadCount => fields.integer('lead_count');
  DateTime? get createdAt => fields.date('created_at');
  DateTime? get updatedAt => fields.date('updated_at');
}

final class TagPage {
  const TagPage(this.fields);
  final JsonMap fields;

  List<WorkspaceTag> get items =>
      fields.nestedList('items').map(WorkspaceTag.new).toList(growable: false);
  int get total => fields.integer('total') ?? 0;
  int get limit => fields.integer('limit') ?? 0;
  int get offset => fields.integer('offset') ?? 0;
  bool get hasMore => offset + items.length < total;
}

/// One media-library asset (`GET /media`, `media.view` with scope
/// `all`; created via `POST /media`, `media.manage`). A reference
/// only: the app shows the URL as copyable text and never fetches
/// or renders the remote asset.
final class MediaAsset {
  const MediaAsset(this.fields);
  final JsonMap fields;

  String get id => fields.str('id') ?? '';
  String? get leadId => fields.str('lead_id');
  String? get accountId => fields.str('account_id');
  String? get mediaKind => fields.str('media_kind');
  String get url => fields.str('url') ?? '';
  String? get title => fields.str('title');
  String? get caption => fields.str('caption');
  String? get source => fields.str('source');
  String? get sourceUrl => fields.str('source_url');
  String? get licenseStatus => fields.str('license_status');
  String? get licenseNotes => fields.str('license_notes');
  DateTime? get capturedAt => fields.date('captured_at');
  DateTime? get createdAt => fields.date('created_at');
  DateTime? get updatedAt => fields.date('updated_at');
}

/// Media list page. The Wave6 envelope carries only `items` and
/// `total`; [limit]/[offset] echo the request that produced it.
final class MediaPage {
  const MediaPage(this.fields, {required this.limit, required this.offset});
  final JsonMap fields;
  final int limit;
  final int offset;

  List<MediaAsset> get items =>
      fields.nestedList('items').map(MediaAsset.new).toList(growable: false);
  int get total => fields.integer('total') ?? 0;
  bool get hasMore => offset + items.length < total;
}

/// Media kinds accepted by `POST /media` (backend `MEDIA_KINDS`).
abstract final class LibraryMediaKinds {
  static const all = ['photo', 'video', 'document', 'other'];
}

/// License statuses accepted by `POST /media` (backend
/// `LICENSE_STATUSES`); the server default is `unknown`.
abstract final class LicenseStatuses {
  static const all = [
    'unknown',
    'owned',
    'licensed',
    'public_domain',
    'permission_granted',
    'restricted',
  ];
}
