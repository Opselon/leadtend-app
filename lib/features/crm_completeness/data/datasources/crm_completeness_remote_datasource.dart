import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/network/api_client.dart';

/// Real endpoints only (backend audit wave 61, CRM
/// completeness 0/10 before this wave). Definitions list
/// answers `{items}`; create/patch/archive/unarchive answer
/// the bare definition row; values answer
/// `{entity_type, entity_id, values, definitions}`; timeline
/// and exports answer `{items, total, limit, offset}` pages;
/// export answers the file itself with `x-export-rows` /
/// `x-export-truncated` headers. No caching anywhere: staff
/// record data is returned to the caller only.
final class CrmCompletenessRemoteDataSource {
  const CrmCompletenessRemoteDataSource(this._api);
  final ApiClient _api;

  Future<Result<JsonMap>> listDefinitions({
    String? entityType,
    bool includeArchived = false,
  }) => _api.getMap(
    '/api/v1/crm/custom-fields',
    query: {
      'entity_type': ?entityType,
      if (includeArchived) 'include_archived': true,
    },
  );

  Future<Result<JsonMap>> createDefinition(JsonMap body) =>
      _api.postMap('/api/v1/crm/custom-fields', body: body);

  Future<Result<JsonMap>> patchDefinition(String id, JsonMap body) =>
      _api.patchMap(
        '/api/v1/crm/custom-fields/${Uri.encodeComponent(id)}',
        body: body,
      );

  Future<Result<JsonMap>> archiveDefinition(String id) => _api.postMap(
    '/api/v1/crm/custom-fields/${Uri.encodeComponent(id)}/archive',
  );

  Future<Result<JsonMap>> unarchiveDefinition(String id) => _api.postMap(
    '/api/v1/crm/custom-fields/${Uri.encodeComponent(id)}/unarchive',
  );

  Future<Result<JsonMap>> values(String entityType, String entityId) =>
      _api.getMap(
        '/api/v1/crm/custom-fields/values',
        query: {'entity_type': entityType, 'entity_id': entityId},
      );

  Future<Result<JsonMap>> putValues(JsonMap body) =>
      _api.putMap('/api/v1/crm/custom-fields/values', body: body);

  Future<Result<JsonMap>> timeline(
    String entityType,
    String entityId, {
    List<String> kinds = const [],
    int limit = 50,
    int offset = 0,
  }) => _api.getMap(
    '/api/v1/crm/timeline',
    query: {
      'entity_type': entityType,
      'entity_id': entityId,
      if (kinds.isNotEmpty) 'kinds': kinds.join(','),
      'limit': limit,
      'offset': offset,
    },
  );

  Future<Result<({List<int> bytes, Map<String, String> headers})>> export(
    JsonMap body, {
    required String format,
  }) => _api.postBytesWithHeaders(
    '/api/v1/crm/export',
    body: body,
    accept: format == 'json' ? 'application/json' : 'text/csv',
  );

  Future<Result<JsonMap>> exports({int limit = 50, int offset = 0}) => _api
      .getMap('/api/v1/crm/exports', query: {'limit': limit, 'offset': offset});

  // Saved views (wave 62): list answers `{items}` (shared +
  // own private, no paging); create/patch/default answer the
  // bare view row; delete answers 204 with no body.
  Future<Result<JsonMap>> listViews({String? entityType}) =>
      _api.getMap('/api/v1/crm/views', query: {'entity_type': ?entityType});

  Future<Result<JsonMap>> createView(JsonMap body) =>
      _api.postMap('/api/v1/crm/views', body: body);

  Future<Result<JsonMap>> getView(String id) =>
      _api.getMap('/api/v1/crm/views/${Uri.encodeComponent(id)}');

  Future<Result<JsonMap>> patchView(String id, JsonMap body) =>
      _api.patchMap('/api/v1/crm/views/${Uri.encodeComponent(id)}', body: body);

  Future<Result<void>> deleteView(String id) =>
      _api.deleteVoid('/api/v1/crm/views/${Uri.encodeComponent(id)}');

  Future<Result<JsonMap>> setDefaultView(String id) =>
      _api.postMap('/api/v1/crm/views/${Uri.encodeComponent(id)}/default');
}
