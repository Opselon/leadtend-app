import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/features/customer_workspace/domain/entities/workspace.dart';

/// Read providers for the customer workspace. Failures (404/403
/// before the backend deploy, network) surface as AsyncError and the
/// pages render an honest unavailable state with retry — never a
/// crash, never fake data. Mutations go through the repository and
/// then invalidate the affected providers.

final businessProvider = FutureProvider.autoDispose<BusinessState>((ref) async {
  final result = await ref
      .watch(customerWorkspaceRepositoryProvider)
      .business();
  final value = result.valueOrNull;
  if (value == null) throw result.failureOrNull!;
  return value;
});

/// Accounting list filter (kind + search). Category/date filters are
/// applied by the page over the fetched rows when set locally.
typedef AccountingFilter = ({EntryKind? kind, String query});

final accountingEntriesProvider = FutureProvider.autoDispose
    .family<List<AccountingEntry>, AccountingFilter>((ref, filter) async {
      final result = await ref
          .watch(customerWorkspaceRepositoryProvider)
          .accountingEntries(
            kind: filter.kind,
            query: filter.query.isEmpty ? null : filter.query,
          );
      final value = result.valueOrNull;
      if (value == null) throw result.failureOrNull!;
      return value;
    });

final accountingSummaryProvider =
    FutureProvider.autoDispose<List<AccountingSummary>>((ref) async {
      final result = await ref
          .watch(customerWorkspaceRepositoryProvider)
          .accountingSummary();
      final value = result.valueOrNull;
      if (value == null) throw result.failureOrNull!;
      return value;
    });

typedef InventoryFilter = ({String query, bool lowStockOnly});

final inventoryItemsProvider = FutureProvider.autoDispose
    .family<List<InventoryItem>, InventoryFilter>((ref, filter) async {
      final result = await ref
          .watch(customerWorkspaceRepositoryProvider)
          .inventoryItems(
            query: filter.query.isEmpty ? null : filter.query,
            lowStockOnly: filter.lowStockOnly,
          );
      final value = result.valueOrNull;
      if (value == null) throw result.failureOrNull!;
      return value;
    });

final inventorySummaryProvider = FutureProvider.autoDispose<InventorySummary>((
  ref,
) async {
  final result = await ref
      .watch(customerWorkspaceRepositoryProvider)
      .inventorySummary();
  final value = result.valueOrNull;
  if (value == null) throw result.failureOrNull!;
  return value;
});

final stockMovementsProvider = FutureProvider.autoDispose
    .family<List<StockMovement>, String>((ref, itemId) async {
      final result = await ref
          .watch(customerWorkspaceRepositoryProvider)
          .stockMovements(itemId);
      final value = result.valueOrNull;
      if (value == null) throw result.failureOrNull!;
      return value;
    });

typedef CampaignFilter = ({String? status, String query});

final campaignsProvider = FutureProvider.autoDispose
    .family<List<Campaign>, CampaignFilter>((ref, filter) async {
      final result = await ref
          .watch(customerWorkspaceRepositoryProvider)
          .campaigns(
            status: filter.status,
            query: filter.query.isEmpty ? null : filter.query,
          );
      final value = result.valueOrNull;
      if (value == null) throw result.failureOrNull!;
      return value;
    });

final marketingSummaryProvider = FutureProvider.autoDispose<MarketingSummary>((
  ref,
) async {
  final result = await ref
      .watch(customerWorkspaceRepositoryProvider)
      .marketingSummary();
  final value = result.valueOrNull;
  if (value == null) throw result.failureOrNull!;
  return value;
});

final customerKpisProvider = FutureProvider.autoDispose<CustomerKpis>((
  ref,
) async {
  final result = await ref.watch(customerWorkspaceRepositoryProvider).kpis();
  final value = result.valueOrNull;
  if (value == null) throw result.failureOrNull!;
  return value;
});

/// Fresh single-record detail providers. Callers invalidate the
/// family entry before reading so every tap fetches the current
/// server record, never a cached or stale list row. Pages gate
/// the read on the exact view permission first, so without the
/// view key these providers are never read at all.
final accountingEntryDetailProvider = FutureProvider.autoDispose
    .family<AccountingEntry, String>((ref, id) async {
      final result = await ref
          .watch(customerWorkspaceRepositoryProvider)
          .accountingEntry(id);
      final value = result.valueOrNull;
      if (value == null) throw result.failureOrNull!;
      return value;
    });

final inventoryItemDetailProvider = FutureProvider.autoDispose
    .family<InventoryItem, String>((ref, id) async {
      final result = await ref
          .watch(customerWorkspaceRepositoryProvider)
          .inventoryItem(id);
      final value = result.valueOrNull;
      if (value == null) throw result.failureOrNull!;
      return value;
    });

final campaignDetailProvider = FutureProvider.autoDispose
    .family<Campaign, String>((ref, id) async {
      final result = await ref
          .watch(customerWorkspaceRepositoryProvider)
          .campaign(id);
      final value = result.valueOrNull;
      if (value == null) throw result.failureOrNull!;
      return value;
    });
