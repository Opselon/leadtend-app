import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/network/api_client.dart';
import 'package:leadtend_app/features/crm_directory/domain/entities/directory.dart';

/// Real endpoints only (backend OpenAPI, wave-15 audit):
/// /contacts, /accounts and their /contact-points subresources.
final class DirectoryRemoteDataSource {
  const DirectoryRemoteDataSource(this._api);
  final ApiClient _api;

  static String _base(DirectoryTarget target) =>
      target == DirectoryTarget.contact
      ? '/api/v1/contacts'
      : '/api/v1/accounts';

  Future<Result<JsonMap>> contacts({
    String? search,
    String? accountId,
    required int limit,
    required int offset,
  }) => _api.getMap(
    '/api/v1/contacts',
    query: {
      'limit': limit,
      'offset': offset,
      if (search != null && search.isNotEmpty) 'search': search,
      'account_id': ?accountId,
    },
  );

  Future<Result<JsonMap>> contact(String id) =>
      _api.getMap('/api/v1/contacts/$id');

  Future<Result<JsonMap>> createContact(JsonMap body) =>
      _api.postMap('/api/v1/contacts', body: body);

  Future<Result<JsonMap>> updateContact(String id, JsonMap body) =>
      _api.patchMap('/api/v1/contacts/$id', body: body);

  Future<Result<void>> deleteContact(String id) =>
      _api.deleteVoid('/api/v1/contacts/$id');

  Future<Result<JsonMap>> accounts({
    String? search,
    required int limit,
    required int offset,
  }) => _api.getMap(
    '/api/v1/accounts',
    query: {
      'limit': limit,
      'offset': offset,
      if (search != null && search.isNotEmpty) 'search': search,
    },
  );

  Future<Result<JsonMap>> account(String id) =>
      _api.getMap('/api/v1/accounts/$id');

  Future<Result<JsonMap>> createAccount(JsonMap body) =>
      _api.postMap('/api/v1/accounts', body: body);

  Future<Result<JsonMap>> updateAccount(String id, JsonMap body) =>
      _api.patchMap('/api/v1/accounts/$id', body: body);

  Future<Result<void>> deleteAccount(String id) =>
      _api.deleteVoid('/api/v1/accounts/$id');

  /// Accounts filtered by relationship type (accounts.view).
  /// Wave6 list envelope: items carry relationship_type + rollups.
  Future<Result<JsonMap>> accountsByRelationship({
    required String relationshipType,
    required int limit,
    required int offset,
  }) => _api.getMap(
    '/api/v1/accounts/by-relationship',
    query: {
      'relationship_type': relationshipType,
      'limit': limit,
      'offset': offset,
    },
  );

  /// Sets the relationship type (accounts.update).
  Future<Result<JsonMap>> patchAccountRelationship(String id, JsonMap body) =>
      _api.patchMap('/api/v1/accounts/$id/relationship', body: body);

  /// Sets decision-maker flag/role (contacts.update). Returns the
  /// full contact row, including is_decision_maker/decision_role.
  Future<Result<JsonMap>> patchContactDecisionMaker(String id, JsonMap body) =>
      _api.patchMap('/api/v1/contacts/$id/decision-maker', body: body);

  Future<Result<JsonMap>> contactPoints(
    DirectoryTarget target,
    String ownerId,
  ) => _api.getMap('${_base(target)}/$ownerId/contact-points');

  Future<Result<JsonMap>> createContactPoint(
    DirectoryTarget target,
    String ownerId,
    JsonMap body,
  ) => _api.postMap('${_base(target)}/$ownerId/contact-points', body: body);

  Future<Result<JsonMap>> updateContactPoint(
    DirectoryTarget target,
    String ownerId,
    String pointId,
    JsonMap body,
  ) => _api.patchMap(
    '${_base(target)}/$ownerId/contact-points/$pointId',
    body: body,
  );

  Future<Result<void>> deleteContactPoint(
    DirectoryTarget target,
    String ownerId,
    String pointId,
  ) => _api.deleteVoid('${_base(target)}/$ownerId/contact-points/$pointId');

  /// Atomic bulk edit of accounts (accounts.bulk_update, wave 67).
  /// `dry_run: true` validates and previews without writing.
  Future<Result<JsonMap>> bulkUpdateAccounts(JsonMap body) =>
      _api.postMap('/api/v1/accounts/bulk-update', body: body);
}
