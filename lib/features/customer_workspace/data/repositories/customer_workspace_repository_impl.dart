import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/customer_workspace/data/datasources/workspace_remote_datasource.dart';
import 'package:leadtend_app/features/customer_workspace/data/models/workspace_models.dart';
import 'package:leadtend_app/features/customer_workspace/domain/entities/workspace.dart';
import 'package:leadtend_app/features/customer_workspace/domain/repositories/customer_workspace_repository.dart';

final class CustomerWorkspaceRepositoryImpl
    implements CustomerWorkspaceRepository {
  const CustomerWorkspaceRepositoryImpl(this._remote);
  final WorkspaceRemoteDataSource _remote;

  @override
  Future<Result<BusinessState>> business() async {
    final result = await _remote.business();
    return result.fold(
      (json) => Ok(WorkspaceModels.businessState(json)),
      Err.new,
    );
  }

  @override
  Future<Result<BusinessState>> updateBusiness(BusinessProfile profile) async {
    final result = await _remote.updateBusiness(
      WorkspaceModels.businessBody(profile),
    );
    return result.fold((json) {
      // PUT may answer the full state or just the business object.
      if (json.containsKey('business') ||
          json.containsKey('completion_percent')) {
        return Ok(WorkspaceModels.businessState(json));
      }
      return Ok(BusinessState(business: WorkspaceModels.business(json)));
    }, Err.new);
  }

  @override
  Future<Result<List<AccountingEntry>>> accountingEntries({
    EntryKind? kind,
    String? category,
    String? query,
    String? from,
    String? to,
  }) async {
    final result = await _remote.accountingEntries({
      'kind': ?kind?.wire,
      if (category != null && category.isNotEmpty) 'category': category,
      if (query != null && query.isNotEmpty) 'q': query,
      'from': ?from,
      'to': ?to,
    });
    return result.fold(
      (body) => Ok([
        for (final row in WorkspaceModels.rows(body))
          WorkspaceModels.entry(row),
      ]),
      Err.new,
    );
  }

  @override
  Future<Result<AccountingEntry>> accountingEntry(String id) async {
    final result = await _remote.accountingEntry(id);
    return result.fold((json) => Ok(WorkspaceModels.entry(json)), Err.new);
  }

  @override
  Future<Result<AccountingEntry>> createAccountingEntry(
    AccountingEntryDraft draft,
  ) async {
    final result = await _remote.createAccountingEntry(
      WorkspaceModels.entryBody(draft),
    );
    return result.fold((json) => Ok(WorkspaceModels.entry(json)), Err.new);
  }

  @override
  Future<Result<AccountingEntry>> updateAccountingEntry(
    String id,
    AccountingEntryDraft draft,
  ) async {
    final result = await _remote.updateAccountingEntry(
      id,
      WorkspaceModels.entryBody(draft),
    );
    return result.fold((json) => Ok(WorkspaceModels.entry(json)), Err.new);
  }

  @override
  Future<Result<void>> deleteAccountingEntry(String id) =>
      _remote.deleteAccountingEntry(id);

  @override
  Future<Result<List<AccountingSummary>>> accountingSummary() async {
    final result = await _remote.accountingSummary();
    return result.fold(
      (json) => Ok(WorkspaceModels.accountingSummaries(json)),
      Err.new,
    );
  }

  @override
  Future<Result<List<InventoryItem>>> inventoryItems({
    String? query,
    bool lowStockOnly = false,
  }) async {
    final result = await _remote.inventoryItems({
      if (query != null && query.isNotEmpty) 'q': query,
      if (lowStockOnly) 'low_stock': 'true',
    });
    return result.fold(
      (body) => Ok([
        for (final row in WorkspaceModels.rows(body)) WorkspaceModels.item(row),
      ]),
      Err.new,
    );
  }

  @override
  Future<Result<InventoryItem>> inventoryItem(String id) async {
    final result = await _remote.inventoryItem(id);
    return result.fold((json) => Ok(WorkspaceModels.item(json)), Err.new);
  }

  @override
  Future<Result<InventoryItem>> createInventoryItem(
    InventoryItemDraft draft,
  ) async {
    final result = await _remote.createInventoryItem(
      WorkspaceModels.itemBody(draft),
    );
    return result.fold((json) => Ok(WorkspaceModels.item(json)), Err.new);
  }

  @override
  Future<Result<InventoryItem>> updateInventoryItem(
    String id,
    InventoryItemDraft draft,
  ) async {
    final result = await _remote.updateInventoryItem(
      id,
      WorkspaceModels.itemBody(draft),
    );
    return result.fold((json) => Ok(WorkspaceModels.item(json)), Err.new);
  }

  @override
  Future<Result<void>> deleteInventoryItem(String id) =>
      _remote.deleteInventoryItem(id);

  @override
  Future<Result<InventoryItem>> addStockMovement(
    String itemId, {
    required int delta,
    String? reason,
  }) async {
    final result = await _remote.addStockMovement(itemId, {
      'delta': delta,
      'reason': ?reason,
    });
    return result.fold((json) {
      // The movement POST may answer the updated item or just the
      // movement; either way the list is refreshed by the caller.
      final row = WorkspaceModels.unwrap(json, const ['item']);
      if (row.containsKey('name') || row.containsKey('quantity')) {
        return Ok(WorkspaceModels.item(row));
      }
      return Ok(InventoryItem(id: itemId, name: ''));
    }, Err.new);
  }

  @override
  Future<Result<List<StockMovement>>> stockMovements(String itemId) async {
    final result = await _remote.stockMovements(itemId);
    return result.fold(
      (body) => Ok([
        for (final row in WorkspaceModels.rows(body))
          WorkspaceModels.movement(row),
      ]),
      Err.new,
    );
  }

  @override
  Future<Result<InventorySummary>> inventorySummary() async {
    final result = await _remote.inventorySummary();
    return result.fold(
      (json) => Ok(WorkspaceModels.inventorySummary(json)),
      Err.new,
    );
  }

  @override
  Future<Result<List<Campaign>>> campaigns({
    String? status,
    String? query,
  }) async {
    final result = await _remote.campaigns({
      if (status != null && status.isNotEmpty) 'status': status,
      if (query != null && query.isNotEmpty) 'q': query,
    });
    return result.fold(
      (body) => Ok([
        for (final row in WorkspaceModels.rows(body))
          WorkspaceModels.campaign(row),
      ]),
      Err.new,
    );
  }

  @override
  Future<Result<Campaign>> campaign(String id) async {
    final result = await _remote.campaign(id);
    return result.fold((json) => Ok(WorkspaceModels.campaign(json)), Err.new);
  }

  @override
  Future<Result<Campaign>> createCampaign(CampaignDraft draft) async {
    final result = await _remote.createCampaign(
      WorkspaceModels.campaignBody(draft),
    );
    return result.fold((json) => Ok(WorkspaceModels.campaign(json)), Err.new);
  }

  @override
  Future<Result<Campaign>> updateCampaign(
    String id,
    CampaignDraft draft,
  ) async {
    final result = await _remote.updateCampaign(
      id,
      WorkspaceModels.campaignBody(draft),
    );
    return result.fold((json) => Ok(WorkspaceModels.campaign(json)), Err.new);
  }

  @override
  Future<Result<void>> deleteCampaign(String id) => _remote.deleteCampaign(id);

  @override
  Future<Result<MarketingSummary>> marketingSummary() async {
    final result = await _remote.marketingSummary();
    return result.fold(
      (json) => Ok(WorkspaceModels.marketingSummary(json)),
      Err.new,
    );
  }

  @override
  Future<Result<CustomerKpis>> kpis() async {
    final result = await _remote.kpis();
    return result.fold((json) => Ok(WorkspaceModels.kpis(json)), Err.new);
  }
}
