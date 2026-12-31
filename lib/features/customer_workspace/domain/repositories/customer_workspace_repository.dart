import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/customer_workspace/domain/entities/workspace.dart';

/// Port for the customer's own business workspace. Every call is
/// scoped server-side to the signed-in customer; the app only ever
/// sends the customer's own data back. Until the backend deploy,
/// calls fail honestly (404/403) and sections show an unavailable
/// state instead of crashing or faking data.
abstract interface class CustomerWorkspaceRepository {
  Future<Result<BusinessState>> business();
  Future<Result<BusinessState>> updateBusiness(BusinessProfile profile);

  Future<Result<List<AccountingEntry>>> accountingEntries({
    EntryKind? kind,
    String? category,
    String? query,
    String? from,
    String? to,
  });

  /// Fresh single entry (`customer.accounting.view`).
  Future<Result<AccountingEntry>> accountingEntry(String id);
  Future<Result<AccountingEntry>> createAccountingEntry(
    AccountingEntryDraft draft,
  );
  Future<Result<AccountingEntry>> updateAccountingEntry(
    String id,
    AccountingEntryDraft draft,
  );
  Future<Result<void>> deleteAccountingEntry(String id);

  /// One summary per currency the customer has entries in.
  Future<Result<List<AccountingSummary>>> accountingSummary();

  Future<Result<List<InventoryItem>>> inventoryItems({
    String? query,
    bool lowStockOnly = false,
  });

  /// Fresh single item (`customer.inventory.view`).
  Future<Result<InventoryItem>> inventoryItem(String id);
  Future<Result<InventoryItem>> createInventoryItem(InventoryItemDraft draft);
  Future<Result<InventoryItem>> updateInventoryItem(
    String id,
    InventoryItemDraft draft,
  );
  Future<Result<void>> deleteInventoryItem(String id);
  Future<Result<InventoryItem>> addStockMovement(
    String itemId, {
    required int delta,
    String? reason,
  });
  Future<Result<List<StockMovement>>> stockMovements(String itemId);
  Future<Result<InventorySummary>> inventorySummary();

  Future<Result<List<Campaign>>> campaigns({String? status, String? query});

  /// Fresh single campaign (`customer.marketing.view`).
  Future<Result<Campaign>> campaign(String id);
  Future<Result<Campaign>> createCampaign(CampaignDraft draft);
  Future<Result<Campaign>> updateCampaign(String id, CampaignDraft draft);
  Future<Result<void>> deleteCampaign(String id);
  Future<Result<MarketingSummary>> marketingSummary();

  Future<Result<CustomerKpis>> kpis();
}
