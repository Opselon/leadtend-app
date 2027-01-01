import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/network/api_client.dart';
import 'package:leadtend_app/features/b2b_commerce/domain/b2b_repository.dart';

/// Customer B2B commerce endpoints (`/api/v1/customer/b2b/*`,
/// backend ADR 0048). Participant-scoped server-side; the UI only
/// renders what the session may use and surfaces real errors.
final class B2bDataSource implements B2bRepository {
  const B2bDataSource(this._api);
  final ApiClient _api;

  static const _base = '/api/v1/customer/b2b';

  @override
  Future<Result<JsonMap>> stats() => _api.getMap('$_base/stats');

  @override
  Future<Result<JsonMap>> directory({String? q, String? category}) =>
      _api.getMap(
        '$_base/directory',
        query: {'limit': 100, 'q': ?q, 'category': ?category},
      );

  @override
  Future<Result<JsonMap>> directoryEntry(String businessId) =>
      _api.getMap('$_base/directory/$businessId');

  @override
  Future<Result<JsonMap>> relationships({String? status}) => _api.getMap(
    '$_base/relationships',
    query: {'limit': 100, 'status': ?status},
  );

  @override
  Future<Result<JsonMap>> qualifyRelationship(String id) =>
      _api.postMap('$_base/relationships/$id/qualify');

  @override
  Future<Result<JsonMap>> createRelationship(JsonMap body) =>
      _api.postMap('$_base/relationships', body: body);

  @override
  Future<Result<JsonMap>> updateRelationshipStatus(String id, JsonMap body) =>
      _api.postMap('$_base/relationships/$id/status', body: body);

  @override
  Future<Result<JsonMap>> relationshipNotes(String id, {int offset = 0}) =>
      _api.getMap(
        '$_base/relationships/$id/notes',
        query: {'limit': 50, 'offset': offset},
      );

  @override
  Future<Result<JsonMap>> addRelationshipNote(String id, JsonMap body) =>
      _api.postMap('$_base/relationships/$id/notes', body: body);

  @override
  Future<Result<JsonMap>> rfqs({String? status, String? side}) => _api.getMap(
    '$_base/rfqs',
    query: {'limit': 100, 'status': ?status, 'side': ?side},
  );

  @override
  Future<Result<JsonMap>> createRfq(JsonMap body) =>
      _api.postMap('$_base/rfqs', body: body);

  @override
  Future<Result<JsonMap>> rfq(String id) => _api.getMap('$_base/rfqs/$id');

  @override
  Future<Result<JsonMap>> rfqInvites(String id) =>
      _api.getMap('$_base/rfqs/$id/invites', query: {'limit': 100});

  @override
  Future<Result<JsonMap>> inviteSupplier(String rfqId, JsonMap body) =>
      _api.postMap('$_base/rfqs/$rfqId/invites', body: body);

  @override
  Future<Result<JsonMap>> submitQuotation(String rfqId, JsonMap body) =>
      _api.postMap('$_base/rfqs/$rfqId/quotations', body: body);

  @override
  Future<Result<JsonMap>> ownBusinesses() =>
      _api.getMap('/api/v1/customer/businesses', query: {'limit': 100});

  @override
  Future<Result<JsonMap>> quotations({String? status, String? side}) =>
      _api.getMap(
        '$_base/quotations',
        query: {'limit': 100, 'status': ?status, 'side': ?side},
      );

  @override
  Future<Result<JsonMap>> contracts({String? status, String? side}) =>
      _api.getMap(
        '$_base/contracts',
        query: {'limit': 100, 'status': ?status, 'side': ?side},
      );

  @override
  Future<Result<JsonMap>> purchaseOrders({String? status, String? side}) =>
      _api.getMap(
        '$_base/purchase-orders',
        query: {'limit': 100, 'status': ?status, 'side': ?side},
      );

  @override
  Future<Result<JsonMap>> createPurchaseOrder(JsonMap body) =>
      _api.postMap('$_base/purchase-orders', body: body);

  @override
  Future<Result<JsonMap>> events() =>
      _api.getMap('$_base/events', query: {'limit': 50});

  @override
  Future<Result<JsonMap>> action(String path) => _api.postMap('$_base/$path');
}
