/// Customer workspace bounded context: the signed-in customer's OWN
/// business data — business profile, accounting, inventory, marketing
/// and KPIs. Pure Dart. Money is always integer minor units plus an
/// ISO currency code; the server computes derived values (CPL, ROI,
/// health score) and the app never invents them (null renders "—").
library;

/// Social platforms the business profile can link, in display order.
const businessSocialPlatforms = [
  'instagram',
  'facebook',
  'x',
  'linkedin',
  'youtube',
  'tiktok',
  'telegram',
  'whatsapp',
];

final class BusinessLocation {
  const BusinessLocation({this.name, this.city, this.address, this.phone});
  final String? name;
  final String? city;
  final String? address;
  final String? phone;

  bool get isEmpty =>
      (name ?? '').isEmpty &&
      (city ?? '').isEmpty &&
      (address ?? '').isEmpty &&
      (phone ?? '').isEmpty;
}

final class BusinessProfile {
  const BusinessProfile({
    this.businessName,
    this.industry,
    this.website,
    this.description,
    this.logoUrl,
    this.country,
    this.city,
    this.address,
    this.phone,
    this.email,
    this.goals,
    this.socialLinks = const {},
    this.locations = const [],
    this.createdAt,
    this.updatedAt,
  });
  final String? businessName;
  final String? industry;
  final String? website;
  final String? description;
  final String? logoUrl;
  final String? country;
  final String? city;
  final String? address;
  final String? phone;
  final String? email;
  final String? goals;

  /// Platform key (see [businessSocialPlatforms]) -> URL or handle.
  final Map<String, String?> socialLinks;
  final List<BusinessLocation> locations;
  final DateTime? createdAt;
  final DateTime? updatedAt;
}

/// `GET /api/v1/customer/business`: [business] is null until the
/// customer registers their business; completion/missing fields are
/// server-computed.
final class BusinessState {
  const BusinessState({
    this.business,
    this.completionPercent,
    this.missingFields = const [],
  });
  final BusinessProfile? business;
  final int? completionPercent;
  final List<String> missingFields;
}

enum EntryKind {
  income,
  expense;

  static EntryKind fromWire(String? value) =>
      value == 'expense' ? EntryKind.expense : EntryKind.income;
  String get wire => name;
}

final class AccountingEntry {
  const AccountingEntry({
    required this.id,
    required this.kind,
    this.category,
    this.amountMinor,
    this.currency = 'USD',
    this.description,
    this.occurredOn,
    this.createdAt,
    this.updatedAt,
  });
  final String id;
  final EntryKind kind;
  final String? category;
  final int? amountMinor;
  final String currency;
  final String? description;

  /// Date-only wire value (`yyyy-mm-dd`), kept verbatim.
  final String? occurredOn;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  DateTime? get occurredDate =>
      occurredOn == null ? null : DateTime.tryParse(occurredOn!);
}

final class AccountingEntryDraft {
  const AccountingEntryDraft({
    required this.kind,
    required this.category,
    required this.amountMinor,
    required this.currency,
    required this.occurredOn,
    this.description,
  });
  final EntryKind kind;
  final String category;
  final int amountMinor;
  final String currency;
  final String occurredOn;
  final String? description;
}

final class CategoryTotal {
  const CategoryTotal({
    required this.kind,
    required this.category,
    this.totalMinor,
    this.count,
  });
  final EntryKind kind;
  final String category;
  final int? totalMinor;
  final int? count;
}

final class MonthTotal {
  const MonthTotal({
    required this.month,
    this.incomeMinor,
    this.expenseMinor,
    this.netMinor,
  });

  /// `yyyy-mm` as published by the server.
  final String month;
  final int? incomeMinor;
  final int? expenseMinor;
  final int? netMinor;
}

final class AccountingSummary {
  const AccountingSummary({
    this.currency = 'USD',
    this.totalIncomeMinor,
    this.totalExpenseMinor,
    this.netMinor,
    this.byCategory = const [],
    this.byMonth = const [],
  });
  final String currency;
  final int? totalIncomeMinor;
  final int? totalExpenseMinor;
  final int? netMinor;
  final List<CategoryTotal> byCategory;
  final List<MonthTotal> byMonth;
}

final class InventoryItem {
  const InventoryItem({
    required this.id,
    required this.name,
    this.sku,
    this.category,
    this.quantity,
    this.unit,
    this.unitCostMinor,
    this.currency = 'USD',
    this.lowStockThreshold,
    this.reorderNote,
    this.isLowStock = false,
    this.createdAt,
    this.updatedAt,
  });
  final String id;
  final String name;
  final String? sku;
  final String? category;
  final int? quantity;
  final String? unit;
  final int? unitCostMinor;
  final String currency;
  final int? lowStockThreshold;
  final String? reorderNote;
  final bool isLowStock;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  /// Stock value in minor units when both inputs are known.
  int? get valueMinor => (quantity != null && unitCostMinor != null)
      ? quantity! * unitCostMinor!
      : null;
}

final class InventoryItemDraft {
  const InventoryItemDraft({
    required this.name,
    required this.quantity,
    required this.currency,
    this.sku,
    this.category,
    this.unit,
    this.unitCostMinor,
    this.lowStockThreshold,
    this.reorderNote,
  });
  final String name;
  final String? sku;
  final String? category;
  final int quantity;
  final String? unit;
  final int? unitCostMinor;
  final String currency;
  final int? lowStockThreshold;
  final String? reorderNote;
}

final class StockMovement {
  const StockMovement({
    required this.id,
    this.delta,
    this.reason,
    this.createdAt,
  });
  final String id;
  final int? delta;
  final String? reason;
  final DateTime? createdAt;
}

final class InventorySummary {
  const InventorySummary({
    this.itemCount,
    this.totalUnits,
    this.inventoryValueMinor,
    this.currency = 'USD',
    this.lowStockCount,
    this.lowStockItems = const [],
  });
  final int? itemCount;
  final int? totalUnits;
  final int? inventoryValueMinor;
  final String currency;
  final int? lowStockCount;
  final List<InventoryItem> lowStockItems;
}

final class Campaign {
  const Campaign({
    required this.id,
    required this.name,
    this.channel,
    this.status,
    this.budgetMinor,
    this.spentMinor,
    this.currency = 'USD',
    this.leadsCount,
    this.conversionsCount,
    this.revenueMinor,
    this.startsOn,
    this.endsOn,
    this.notes,

    /// Server-computed; null means "not enough data" and renders "—".
    this.cplMinor,
    this.conversionRate,
    this.roiPercent,
  });
  final String id;
  final String name;
  final String? channel;
  final String? status;
  final int? budgetMinor;
  final int? spentMinor;
  final String currency;
  final int? leadsCount;
  final int? conversionsCount;
  final int? revenueMinor;
  final String? startsOn;
  final String? endsOn;
  final String? notes;
  final int? cplMinor;
  final double? conversionRate;
  final double? roiPercent;
}

final class CampaignDraft {
  const CampaignDraft({
    required this.name,
    required this.currency,
    this.channel,
    this.status,
    this.budgetMinor,
    this.spentMinor,
    this.leadsCount,
    this.conversionsCount,
    this.revenueMinor,
    this.startsOn,
    this.endsOn,
    this.notes,
  });
  final String name;
  final String? channel;
  final String? status;
  final int? budgetMinor;
  final int? spentMinor;
  final String currency;
  final int? leadsCount;
  final int? conversionsCount;
  final int? revenueMinor;
  final String? startsOn;
  final String? endsOn;
  final String? notes;
}

final class ChannelTotal {
  const ChannelTotal({
    required this.channel,
    this.campaigns,
    this.spentMinor,
    this.leads,
    this.conversions,
    this.revenueMinor,
  });
  final String channel;
  final int? campaigns;
  final int? spentMinor;
  final int? leads;
  final int? conversions;
  final int? revenueMinor;
}

final class MarketingSummary {
  const MarketingSummary({
    this.currency = 'USD',
    this.campaignCount,
    this.activeCampaigns,
    this.totalBudgetMinor,
    this.totalSpentMinor,
    this.totalLeads,
    this.totalConversions,
    this.totalRevenueMinor,
    this.byChannel = const [],
  });
  final String currency;
  final int? campaignCount;
  final int? activeCampaigns;
  final int? totalBudgetMinor;
  final int? totalSpentMinor;
  final int? totalLeads;
  final int? totalConversions;
  final int? totalRevenueMinor;
  final List<ChannelTotal> byChannel;
}

final class HealthBreakdownItem {
  const HealthBreakdownItem({
    required this.key,
    required this.label,
    this.points,
    this.maxPoints,
    this.detail,
  });
  final String key;
  final String label;
  final num? points;
  final num? maxPoints;
  final String? detail;
}

/// `GET /api/v1/customer/kpis`: every figure is server-computed from
/// the customer's own data. Missing figures stay null ("—"), real
/// zeros stay zero.
final class CustomerKpis {
  const CustomerKpis({
    this.currency = 'USD',
    this.revenueMinor,
    this.expensesMinor,
    this.profitMinor,
    this.profitMarginPercent,
    this.inventoryValueMinor,
    this.lowStockCount,
    this.itemCount,
    this.campaignsActive,
    this.campaignsSpentMinor,
    this.campaignsLeads,
    this.campaignsConversions,
    this.campaignsAvgCplMinor,
    this.campaignsRoiPercent,
    this.ordersTotal,
    this.ordersActive,
    this.ordersCompleted,
    this.ordersSpentMinor,
    this.bookingsUpcoming,
    this.bookingsTotal,
    this.contactsTotal,
    this.customersTotal,
    this.suppliersTotal,
    this.invoicesOutstandingMinor,
    this.invoicesOverdueCount,
    this.invoicesOverdueMinor,
    this.collectionRatePercent,
    this.importJobs,
    this.importedRows,
    this.profileCompletionPercent,
    this.businessCompletionPercent,
    this.healthScore,
    this.healthBreakdown = const [],
  });
  final String currency;
  final int? revenueMinor;
  final int? expensesMinor;
  final int? profitMinor;
  final double? profitMarginPercent;
  final int? inventoryValueMinor;
  final int? lowStockCount;
  final int? itemCount;
  final int? campaignsActive;
  final int? campaignsSpentMinor;
  final int? campaignsLeads;
  final int? campaignsConversions;
  final int? campaignsAvgCplMinor;
  final double? campaignsRoiPercent;
  final int? ordersTotal;
  final int? ordersActive;
  final int? ordersCompleted;
  final int? ordersSpentMinor;
  final int? bookingsUpcoming;
  final int? bookingsTotal;
  // Business migration + receivables (ADR 0050); null when the
  // server does not send the block yet (renders "—", not zero).
  final int? contactsTotal;
  final int? customersTotal;
  final int? suppliersTotal;
  final int? invoicesOutstandingMinor;
  final int? invoicesOverdueCount;
  final int? invoicesOverdueMinor;
  final double? collectionRatePercent;
  final int? importJobs;
  final int? importedRows;
  final int? profileCompletionPercent;
  final int? businessCompletionPercent;
  final num? healthScore;
  final List<HealthBreakdownItem> healthBreakdown;
}

/// Parses a user-typed major-unit amount ("12", "12.5", "12.50",
/// "1,250.75") into integer minor units. Returns null for anything
/// invalid or negative; never uses floating point for the result.
int? parseMoneyToMinor(String raw) {
  final value = raw.trim().replaceAll(',', '').replaceAll(' ', '');
  if (value.isEmpty) return null;
  final match = RegExp(r'^(\d+)(?:\.(\d{1,2}))?$').firstMatch(value);
  if (match == null) return null;
  final major = int.tryParse(match.group(1)!);
  if (major == null) return null;
  final fraction = (match.group(2) ?? '').padRight(2, '0');
  final minor = fraction.isEmpty ? 0 : int.parse(fraction);
  return major * 100 + minor;
}

/// Minor units back to an editable major-unit string ("12.50").
String minorToInput(int? minor) {
  if (minor == null) return '';
  final sign = minor < 0 ? '-' : '';
  final abs = minor.abs();
  final fraction = (abs % 100).toString().padLeft(2, '0');
  return '$sign${abs ~/ 100}.$fraction';
}

/// `yyyy-mm-dd` wire date for a picked day.
String wireDate(DateTime day) =>
    '${day.year.toString().padLeft(4, '0')}-'
    '${day.month.toString().padLeft(2, '0')}-'
    '${day.day.toString().padLeft(2, '0')}';
