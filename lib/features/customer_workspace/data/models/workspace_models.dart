import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/features/customer_workspace/domain/entities/workspace.dart';

/// Defensive parsing for the customer-workspace contract. The backend
/// for these endpoints is being built in parallel, so wrappers and
/// alias field names are tolerated and documented here; anything
/// missing stays null/empty (honest "—"), never invented:
/// - Lists: `{items:[...]}`, `{data:[...]}` or a bare `[...]`.
/// - Single objects: bare, or wrapped (`{entry:{...}}`, `{item:{...}}`,
///   `{campaign:{...}}`, `{business:{...}}`).
/// - Accounting summary: `{summaries:[...]}` (contract), a single
///   summary object, or `{summary:{...}}`.
/// - Marketing summary totals accept `total_*` and bare aliases.
abstract final class WorkspaceModels {
  static List<JsonMap> rows(Object? body) {
    if (body is List) return asJsonMapList(body);
    final map = asJsonMap(body);
    for (final key in const ['items', 'data', 'results']) {
      final list = map.nestedList(key);
      if (list.isNotEmpty) return list;
    }
    return const [];
  }

  static JsonMap unwrap(JsonMap json, List<String> keys) {
    for (final key in keys) {
      final nested = json.nested(key);
      if (nested.isNotEmpty) return nested;
    }
    return json;
  }

  static BusinessState businessState(JsonMap json) {
    final raw = json['business'];
    return BusinessState(
      business: raw is Map ? business(asJsonMap(raw)) : null,
      completionPercent: json.integer('completion_percent'),
      missingFields: json.stringList('missing_fields'),
    );
  }

  static BusinessProfile business(JsonMap json) {
    final social = json.nested('social_links');
    return BusinessProfile(
      businessName: json.str('business_name'),
      industry: json.str('industry'),
      website: json.str('website'),
      description: json.str('description'),
      logoUrl: json.str('logo_url'),
      country: json.str('country'),
      city: json.str('city'),
      address: json.str('address'),
      phone: json.str('phone'),
      email: json.str('email'),
      goals: json.str('goals'),
      socialLinks: {
        for (final platform in businessSocialPlatforms)
          platform: social.str(platform),
      },
      locations: [
        for (final location in json.nestedList('locations'))
          BusinessLocation(
            name: location.str('name'),
            city: location.str('city'),
            address: location.str('address'),
            phone: location.str('phone'),
          ),
      ],
      createdAt: json.date('created_at'),
      updatedAt: json.date('updated_at'),
    );
  }

  static JsonMap businessBody(BusinessProfile profile) => {
    'business_name': profile.businessName,
    'industry': profile.industry,
    'website': profile.website,
    'description': profile.description,
    'logo_url': profile.logoUrl,
    'country': profile.country,
    'city': profile.city,
    'address': profile.address,
    'phone': profile.phone,
    'email': profile.email,
    'goals': profile.goals,
    'social_links': {
      for (final platform in businessSocialPlatforms)
        platform: profile.socialLinks[platform],
    },
    'locations': [
      for (final location in profile.locations)
        if (!location.isEmpty)
          {
            'name': location.name,
            'city': location.city,
            'address': location.address,
            'phone': location.phone,
          },
    ],
  };

  static AccountingEntry entry(JsonMap json) {
    final row = unwrap(json, const ['entry']);
    return AccountingEntry(
      id: row.str('id') ?? '',
      kind: EntryKind.fromWire(row.str('kind')),
      category: row.str('category'),
      amountMinor: row.integer('amount_minor'),
      currency: row.str('currency') ?? 'USD',
      description: row.str('description'),
      occurredOn: row.str('occurred_on'),
      createdAt: row.date('created_at'),
      updatedAt: row.date('updated_at'),
    );
  }

  static JsonMap entryBody(AccountingEntryDraft draft) => {
    'kind': draft.kind.wire,
    'category': draft.category,
    'amount_minor': draft.amountMinor,
    'currency': draft.currency,
    'description': draft.description,
    'occurred_on': draft.occurredOn,
  };

  static AccountingSummary accountingSummaryRow(JsonMap json) {
    return AccountingSummary(
      currency: json.str('currency') ?? 'USD',
      totalIncomeMinor: json.integer('total_income_minor'),
      totalExpenseMinor: json.integer('total_expense_minor'),
      netMinor: json.integer('net_minor'),
      byCategory: [
        for (final row in json.nestedList('by_category'))
          CategoryTotal(
            kind: EntryKind.fromWire(row.str('kind')),
            category: row.str('category') ?? '—',
            totalMinor: row.integer('total_minor'),
            count: row.integer('count'),
          ),
      ],
      byMonth: [
        for (final row in json.nestedList('by_month'))
          MonthTotal(
            month: row.str('month') ?? '',
            incomeMinor: row.integer('income_minor'),
            expenseMinor: row.integer('expense_minor'),
            netMinor: row.integer('net_minor'),
          ),
      ],
    );
  }

  /// Contract shape `{summaries:[...]}`; a single summary object or
  /// `{summary:{...}}` is normalized to a one-element list.
  static List<AccountingSummary> accountingSummaries(JsonMap json) {
    final list = json.nestedList('summaries');
    if (list.isNotEmpty) {
      return [for (final row in list) accountingSummaryRow(row)];
    }
    final single = unwrap(json, const ['summary']);
    if (single.containsKey('total_income_minor') ||
        single.containsKey('total_expense_minor') ||
        single.containsKey('net_minor') ||
        single.containsKey('by_category') ||
        single.containsKey('by_month')) {
      return [accountingSummaryRow(single)];
    }
    return const [];
  }

  static InventoryItem item(JsonMap json) {
    final row = unwrap(json, const ['item']);
    final quantity = row.integer('quantity');
    final threshold = row.integer('low_stock_threshold');
    return InventoryItem(
      id: row.str('id') ?? '',
      name: row.str('name') ?? '',
      sku: row.str('sku'),
      category: row.str('category'),
      quantity: quantity,
      unit: row.str('unit'),
      unitCostMinor: row.integer('unit_cost_minor'),
      currency: row.str('currency') ?? 'USD',
      lowStockThreshold: threshold,
      reorderNote: row.str('reorder_note'),
      // Server flag wins; the threshold comparison is only a fallback
      // when the flag is absent, from the customer's own numbers.
      isLowStock:
          row.boolean('is_low_stock') ??
          (quantity != null && threshold != null && quantity <= threshold),
      createdAt: row.date('created_at'),
      updatedAt: row.date('updated_at'),
    );
  }

  static JsonMap itemBody(InventoryItemDraft draft) => {
    'name': draft.name,
    'sku': draft.sku,
    'category': draft.category,
    'quantity': draft.quantity,
    'unit': draft.unit,
    'unit_cost_minor': draft.unitCostMinor,
    'currency': draft.currency,
    'low_stock_threshold': draft.lowStockThreshold,
    'reorder_note': draft.reorderNote,
  };

  static StockMovement movement(JsonMap json) {
    final row = unwrap(json, const ['movement']);
    return StockMovement(
      id: row.str('id') ?? '',
      delta: row.integer('delta'),
      reason: row.str('reason'),
      createdAt: row.date('created_at'),
    );
  }

  static InventorySummary inventorySummary(JsonMap json) {
    final row = unwrap(json, const ['summary']);
    return InventorySummary(
      itemCount: row.integer('item_count'),
      totalUnits: row.integer('total_units'),
      inventoryValueMinor: row.integer('inventory_value_minor'),
      currency: row.str('currency') ?? 'USD',
      lowStockCount: row.integer('low_stock_count'),
      lowStockItems: [
        for (final rowItem in row.nestedList('low_stock_items')) item(rowItem),
      ],
    );
  }

  static Campaign campaign(JsonMap json) {
    final row = unwrap(json, const ['campaign']);
    return Campaign(
      id: row.str('id') ?? '',
      name: row.str('name') ?? '',
      channel: row.str('channel'),
      status: row.str('status'),
      budgetMinor: row.integer('budget_minor'),
      spentMinor: row.integer('spent_minor'),
      currency: row.str('currency') ?? 'USD',
      leadsCount: row.integer('leads_count'),
      conversionsCount: row.integer('conversions_count'),
      revenueMinor: row.integer('revenue_minor'),
      startsOn: row.str('starts_on'),
      endsOn: row.str('ends_on'),
      notes: row.str('notes'),
      cplMinor: row.integer('cpl_minor'),
      conversionRate: row.decimal('conversion_rate'),
      roiPercent: row.decimal('roi_percent'),
    );
  }

  static JsonMap campaignBody(CampaignDraft draft) => {
    'name': draft.name,
    'channel': draft.channel,
    'status': draft.status,
    'budget_minor': draft.budgetMinor,
    'spent_minor': draft.spentMinor,
    'currency': draft.currency,
    'leads_count': draft.leadsCount,
    'conversions_count': draft.conversionsCount,
    'revenue_minor': draft.revenueMinor,
    'starts_on': draft.startsOn,
    'ends_on': draft.endsOn,
    'notes': draft.notes,
  };

  static MarketingSummary marketingSummary(JsonMap json) {
    final row = unwrap(json, const ['summary', 'totals']);
    int? first(List<String> keys) {
      for (final key in keys) {
        final value = row.integer(key);
        if (value != null) return value;
      }
      return null;
    }

    return MarketingSummary(
      currency: row.str('currency') ?? 'USD',
      campaignCount: first(const ['campaign_count', 'total_campaigns']),
      activeCampaigns: first(const ['active_campaigns', 'active']),
      totalBudgetMinor: first(const ['total_budget_minor', 'budget_minor']),
      totalSpentMinor: first(const ['total_spent_minor', 'spent_minor']),
      totalLeads: first(const ['total_leads', 'leads_count', 'leads']),
      totalConversions: first(const [
        'total_conversions',
        'conversions_count',
        'conversions',
      ]),
      totalRevenueMinor: first(const ['total_revenue_minor', 'revenue_minor']),
      byChannel: [
        for (final channel in row.nestedList('by_channel'))
          ChannelTotal(
            channel: channel.str('channel') ?? '—',
            campaigns:
                channel.integer('campaigns') ??
                channel.integer('campaign_count'),
            spentMinor:
                channel.integer('spent_minor') ??
                channel.integer('total_spent_minor'),
            leads:
                channel.integer('leads') ??
                channel.integer('leads_count') ??
                channel.integer('total_leads'),
            conversions:
                channel.integer('conversions') ??
                channel.integer('conversions_count') ??
                channel.integer('total_conversions'),
            revenueMinor:
                channel.integer('revenue_minor') ??
                channel.integer('total_revenue_minor'),
          ),
      ],
    );
  }

  static CustomerKpis kpis(JsonMap json) {
    final row = unwrap(json, const ['kpis']);
    final campaigns = row.nested('campaigns');
    final orders = row.nested('orders');
    final bookings = row.nested('bookings');
    final contacts = row.nested('contacts');
    final invoices = row.nested('invoices');
    final migration = row.nested('migration');
    return CustomerKpis(
      currency: row.str('currency') ?? 'USD',
      revenueMinor: row.integer('revenue_minor'),
      expensesMinor: row.integer('expenses_minor'),
      profitMinor: row.integer('profit_minor'),
      profitMarginPercent: row.decimal('profit_margin_percent'),
      inventoryValueMinor: row.integer('inventory_value_minor'),
      lowStockCount: row.integer('low_stock_count'),
      itemCount: row.integer('item_count'),
      campaignsActive: campaigns.integer('active'),
      campaignsSpentMinor: campaigns.integer('total_spent_minor'),
      campaignsLeads: campaigns.integer('total_leads'),
      campaignsConversions: campaigns.integer('total_conversions'),
      campaignsAvgCplMinor: campaigns.integer('avg_cpl_minor'),
      campaignsRoiPercent: campaigns.decimal('roi_percent'),
      ordersTotal: orders.integer('total'),
      ordersActive: orders.integer('active'),
      ordersCompleted: orders.integer('completed'),
      ordersSpentMinor: orders.integer('total_spent_minor'),
      bookingsUpcoming: bookings.integer('upcoming'),
      bookingsTotal: bookings.integer('total'),
      contactsTotal: contacts.integer('total'),
      customersTotal: contacts.integer('customers'),
      suppliersTotal: contacts.integer('suppliers'),
      invoicesOutstandingMinor: invoices.integer('outstanding_minor'),
      invoicesOverdueCount: invoices.integer('overdue_count'),
      invoicesOverdueMinor: invoices.integer('overdue_minor'),
      collectionRatePercent: invoices.decimal('collection_rate_percent'),
      importJobs: migration.integer('import_jobs'),
      importedRows: migration.integer('imported_rows'),
      profileCompletionPercent: row.integer('profile_completion_percent'),
      businessCompletionPercent: row.integer('business_completion_percent'),
      healthScore: row.decimal('health_score'),
      healthBreakdown: [
        for (final item in row.nestedList('health_breakdown'))
          HealthBreakdownItem(
            key: item.str('key') ?? '',
            label: item.str('label') ?? item.str('key') ?? '—',
            points: item.decimal('points'),
            maxPoints: item.decimal('max_points'),
            detail: item.str('detail'),
          ),
      ],
    );
  }
}
