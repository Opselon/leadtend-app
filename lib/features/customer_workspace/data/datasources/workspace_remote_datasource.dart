import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/network/api_client.dart';

/// Customer-workspace endpoints (own data only, session cookie).
/// No offline cache here by design: accounting/inventory/marketing
/// figures are never stored on device.
final class WorkspaceRemoteDataSource {
  const WorkspaceRemoteDataSource(this._api);
  final ApiClient _api;

  static const _base = '/api/v1/customer';

  Future<Result<JsonMap>> business() => _api.getMap('$_base/business');
  Future<Result<JsonMap>> updateBusiness(JsonMap body) =>
      _api.putMap('$_base/business', body: body);

  Future<Result<Object?>> accountingEntries(Map<String, Object?> query) =>
      _api.getRaw('$_base/accounting/entries', query: query);

  /// One own entry, fetched fresh for the detail dialog
  /// (`customer.accounting.view`); never a stale list row.
  Future<Result<JsonMap>> accountingEntry(String id) =>
      _api.getMap('$_base/accounting/entries/$id');
  Future<Result<JsonMap>> createAccountingEntry(JsonMap body) =>
      _api.postMap('$_base/accounting/entries', body: body);
  Future<Result<JsonMap>> updateAccountingEntry(String id, JsonMap body) =>
      _api.putMap('$_base/accounting/entries/$id', body: body);
  Future<Result<void>> deleteAccountingEntry(String id) =>
      _api.deleteVoid('$_base/accounting/entries/$id');
  Future<Result<JsonMap>> accountingSummary() =>
      _api.getMap('$_base/accounting/summary');

  Future<Result<Object?>> inventoryItems(Map<String, Object?> query) =>
      _api.getRaw('$_base/inventory/items', query: query);

  /// One own item, fetched fresh for the detail dialog
  /// (`customer.inventory.view`); never a stale list row.
  Future<Result<JsonMap>> inventoryItem(String id) =>
      _api.getMap('$_base/inventory/items/$id');
  Future<Result<JsonMap>> createInventoryItem(JsonMap body) =>
      _api.postMap('$_base/inventory/items', body: body);
  Future<Result<JsonMap>> updateInventoryItem(String id, JsonMap body) =>
      _api.putMap('$_base/inventory/items/$id', body: body);
  Future<Result<void>> deleteInventoryItem(String id) =>
      _api.deleteVoid('$_base/inventory/items/$id');
  Future<Result<JsonMap>> addStockMovement(String id, JsonMap body) =>
      _api.postMap('$_base/inventory/items/$id/movements', body: body);
  Future<Result<Object?>> stockMovements(String id) =>
      _api.getRaw('$_base/inventory/items/$id/movements');
  Future<Result<JsonMap>> inventorySummary() =>
      _api.getMap('$_base/inventory/summary');

  Future<Result<Object?>> campaigns(Map<String, Object?> query) =>
      _api.getRaw('$_base/marketing/campaigns', query: query);

  /// One own campaign, fetched fresh for the detail dialog
  /// (`customer.marketing.view`); never a stale list row.
  Future<Result<JsonMap>> campaign(String id) =>
      _api.getMap('$_base/marketing/campaigns/$id');
  Future<Result<JsonMap>> createCampaign(JsonMap body) =>
      _api.postMap('$_base/marketing/campaigns', body: body);
  Future<Result<JsonMap>> updateCampaign(String id, JsonMap body) =>
      _api.putMap('$_base/marketing/campaigns/$id', body: body);
  Future<Result<void>> deleteCampaign(String id) =>
      _api.deleteVoid('$_base/marketing/campaigns/$id');
  Future<Result<JsonMap>> marketingSummary() =>
      _api.getMap('$_base/marketing/summary');

  Future<Result<JsonMap>> kpis() => _api.getMap('$_base/kpis');
}
