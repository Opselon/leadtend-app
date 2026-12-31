// Widget tests with fake repositories — never the real API. They
// prove honest 404 degradation, form validation + submit, KPI
// rendering and the support-chat send flow.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/theme.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/features/auth/presentation/controllers/auth_controller.dart';
import 'package:leadtend_app/features/customer_workspace/customer_workspace.dart';
import 'package:leadtend_app/features/support/domain/entities/support_chat.dart';
import 'package:leadtend_app/features/support/domain/repositories/support_chat_repository.dart';
import 'package:leadtend_app/features/support/presentation/pages/chat_pages.dart';
import 'package:material_ui/material_ui.dart';

final class FakeWorkspace implements CustomerWorkspaceRepository {
  FakeWorkspace({this.failure});
  final Failure? failure;
  AccountingEntryDraft? createdEntry;
  InventoryItemDraft? createdItem;
  CampaignDraft? createdCampaign;
  BusinessProfile? savedBusiness;

  Result<T> _fail<T>() => Err(failure!);

  @override
  Future<Result<BusinessState>> business() async => failure != null
      ? _fail()
      : const Ok(
          BusinessState(
            business: BusinessProfile(
              businessName: 'Acme Dental',
              industry: 'Dental',
              socialLinks: {'instagram': 'https://instagram.com/acme'},
            ),
            completionPercent: 72,
            missingFields: ['website'],
          ),
        );

  @override
  Future<Result<BusinessState>> updateBusiness(BusinessProfile profile) async {
    savedBusiness = profile;
    return Ok(BusinessState(business: profile, completionPercent: 80));
  }

  @override
  Future<Result<List<AccountingEntry>>> accountingEntries({
    EntryKind? kind,
    String? category,
    String? query,
    String? from,
    String? to,
  }) async => failure != null ? _fail() : const Ok([]);

  @override
  Future<Result<AccountingEntry>> accountingEntry(String id) async =>
      failure != null
      ? _fail()
      : Ok(
          AccountingEntry(
            id: id,
            kind: EntryKind.income,
            category: 'Sales',
            amountMinor: 10000,
            occurredOn: '2026-12-01',
          ),
        );

  @override
  Future<Result<AccountingEntry>> createAccountingEntry(
    AccountingEntryDraft draft,
  ) async {
    createdEntry = draft;
    return Ok(
      AccountingEntry(
        id: 'e1',
        kind: draft.kind,
        category: draft.category,
        amountMinor: draft.amountMinor,
        currency: draft.currency,
        occurredOn: draft.occurredOn,
      ),
    );
  }

  @override
  Future<Result<List<AccountingSummary>>> accountingSummary() async =>
      failure != null ? _fail() : const Ok([]);

  @override
  Future<Result<List<InventoryItem>>> inventoryItems({
    String? query,
    bool lowStockOnly = false,
  }) async => failure != null
      ? _fail()
      : const Ok([
          InventoryItem(
            id: 'i1',
            name: 'Gloves',
            quantity: 3,
            unit: 'box',
            lowStockThreshold: 5,
            isLowStock: true,
          ),
        ]);

  @override
  Future<Result<InventoryItem>> inventoryItem(String id) async =>
      failure != null
      ? _fail()
      : Ok(InventoryItem(id: id, name: 'Gloves', quantity: 3));

  @override
  Future<Result<InventoryItem>> createInventoryItem(
    InventoryItemDraft draft,
  ) async {
    createdItem = draft;
    return Ok(InventoryItem(id: 'i2', name: draft.name));
  }

  @override
  Future<Result<InventorySummary>> inventorySummary() async => failure != null
      ? _fail()
      : const Ok(
          InventorySummary(
            itemCount: 1,
            totalUnits: 3,
            inventoryValueMinor: 3000,
            lowStockCount: 1,
            lowStockItems: [
              InventoryItem(id: 'i1', name: 'Gloves', quantity: 3),
            ],
          ),
        );

  @override
  Future<Result<List<Campaign>>> campaigns({
    String? status,
    String? query,
  }) async => failure != null
      ? _fail()
      : const Ok([
          Campaign(
            id: 'c1',
            name: 'Spring ads',
            channel: 'google_ads',
            status: 'active',
            spentMinor: 50000,
            leadsCount: 0,
          ),
        ]);

  @override
  Future<Result<Campaign>> campaign(String id) async =>
      failure != null ? _fail() : Ok(Campaign(id: id, name: 'Spring ads'));

  @override
  Future<Result<Campaign>> createCampaign(CampaignDraft draft) async {
    createdCampaign = draft;
    return Ok(Campaign(id: 'c2', name: draft.name));
  }

  @override
  Future<Result<MarketingSummary>> marketingSummary() async => failure != null
      ? _fail()
      : const Ok(MarketingSummary(campaignCount: 1, activeCampaigns: 1));

  @override
  Future<Result<CustomerKpis>> kpis() async => failure != null
      ? _fail()
      : const Ok(
          CustomerKpis(
            revenueMinor: 200000,
            expensesMinor: 80000,
            profitMinor: 120000,
            healthScore: 74,
            healthBreakdown: [
              HealthBreakdownItem(
                key: 'profile',
                label: 'Profile',
                points: 18,
                maxPoints: 25,
              ),
            ],
          ),
        );

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

final class FakeChat implements SupportChatRepository {
  final List<SupportChatMessage> messages = [
    const SupportChatMessage(
      id: 'm1',
      body: 'Hello, how can we help?',
      senderRole: 'staff',
    ),
  ];
  String? sentBody;

  @override
  Future<Result<List<SupportConversation>>> myConversations() async =>
      const Ok([
        SupportConversation(
          id: '9',
          subject: 'Billing question',
          status: 'open',
          unreadCount: 1,
          lastMessagePreview: 'Hello, how can we help?',
        ),
      ]);

  @override
  Future<Result<List<SupportChatMessage>>> myMessages(
    String conversationId,
  ) async => Ok(List.of(messages));

  @override
  Future<Result<SupportChatMessage>> sendMyMessage(
    String conversationId,
    String body,
  ) async {
    sentBody = body;
    final message = SupportChatMessage(
      id: 'm${messages.length + 1}',
      body: body,
      senderRole: 'customer',
    );
    messages.add(message);
    return Ok(message);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('${invocation.memberName}');
}

Widget _app(Widget home, {List<dynamic> overrides = const []}) {
  return ProviderScope(
    retry: noProviderRetry,
    overrides: [
      capabilitiesProvider.overrideWithValue(
        const Capabilities(
          roleKey: 'customer',
          roleName: 'Customer',
          permissions: [],
        ),
      ),
      ...overrides.cast(),
    ],
    child: MaterialApp(
      theme: LtTheme.dark(),
      home: Scaffold(body: home),
    ),
  );
}

void main() {
  testWidgets('accounting degrades honestly on 404 (backend not deployed)', (
    tester,
  ) async {
    final fake = FakeWorkspace(failure: const NotFoundFailure('not found'));
    await tester.pumpWidget(
      _app(
        const AccountingPage(),
        overrides: [
          customerWorkspaceRepositoryProvider.overrideWithValue(fake),
        ],
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Accounting not available yet'), findsOneWidget);
    expect(find.text('Try again'), findsWidgets);
  });

  testWidgets('business profile shows completion, missing, socials', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(
        const BusinessPage(),
        overrides: [
          customerWorkspaceRepositoryProvider.overrideWithValue(
            FakeWorkspace(),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Acme Dental'), findsOneWidget);
    expect(find.text('72%'), findsOneWidget);
    expect(find.text('Website'), findsWidgets);
    expect(find.text('Instagram'), findsOneWidget);
  });

  testWidgets('add accounting entry validates then submits minor units', (
    tester,
  ) async {
    final fake = FakeWorkspace();
    await tester.pumpWidget(
      _app(
        const AccountingPage(),
        overrides: [
          customerWorkspaceRepositoryProvider.overrideWithValue(fake),
        ],
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add entry').last);
    await tester.pumpAndSettle();
    // Empty submit shows validation, nothing sent.
    await tester.tap(find.text('Save entry'));
    await tester.pumpAndSettle();
    expect(find.text('Category is required'), findsOneWidget);
    expect(fake.createdEntry, isNull);
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Category *'),
      'Sales',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Amount *'),
      '1250.75',
    );
    await tester.tap(find.text('Save entry'));
    await tester.pumpAndSettle();
    expect(fake.createdEntry, isNotNull);
    expect(fake.createdEntry!.amountMinor, 125075);
    expect(fake.createdEntry!.category, 'Sales');
  });

  testWidgets('inventory shows low-stock alert', (tester) async {
    await tester.pumpWidget(
      _app(
        const InventoryPage(),
        overrides: [
          customerWorkspaceRepositoryProvider.overrideWithValue(
            FakeWorkspace(),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Low-stock alerts'), findsOneWidget);
    expect(find.text('Gloves'), findsWidgets);
    expect(find.text('Low stock'), findsOneWidget);
  });

  testWidgets('marketing null ROI/CPL render as —', (tester) async {
    await tester.pumpWidget(
      _app(
        const MarketingPage(),
        overrides: [
          customerWorkspaceRepositoryProvider.overrideWithValue(
            FakeWorkspace(),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Spring ads'), findsOneWidget);
    expect(find.text('Cost / lead'), findsOneWidget);
    expect(find.text('—'), findsWidgets);
  });

  testWidgets('KPI section shows health score and profit', (tester) async {
    await tester.pumpWidget(
      _app(
        const SingleChildScrollView(child: KpiSection()),
        overrides: [
          customerWorkspaceRepositoryProvider.overrideWithValue(
            FakeWorkspace(),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('74%'), findsOneWidget);
    expect(find.text('Profile'), findsOneWidget);
    expect(find.textContaining('1,200'), findsWidgets);
  });

  testWidgets('KPI section degrades on 404 without crashing', (tester) async {
    await tester.pumpWidget(
      _app(
        const SingleChildScrollView(child: KpiSection(compact: true)),
        overrides: [
          customerWorkspaceRepositoryProvider.overrideWithValue(
            FakeWorkspace(failure: const NotFoundFailure('nope')),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('KPIs not available yet'), findsOneWidget);
  });

  testWidgets('support chat list + thread send flow', (tester) async {
    final fake = FakeChat();
    final router = GoRouter(
      initialLocation: '/support/chat',
      routes: [
        GoRoute(
          path: '/support/chat',
          builder: (_, _) => const SupportChatListPage(),
        ),
        GoRoute(
          path: '/support/chat/:id',
          builder: (_, state) => SupportChatThreadPage(
            conversationId: state.pathParameters['id'] ?? '',
            subject: 'Billing question',
          ),
        ),
        GoRoute(
          path: '/support',
          builder: (_, _) => const Scaffold(body: Text('Support home')),
        ),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        retry: noProviderRetry,
        overrides: [supportChatRepositoryProvider.overrideWithValue(fake)],
        child: MaterialApp.router(theme: LtTheme.dark(), routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Billing question'), findsOneWidget);
    await tester.tap(find.text('Billing question'));
    await tester.pumpAndSettle();
    expect(find.text('Hello, how can we help?'), findsOneWidget);
    await tester.enterText(
      find.widgetWithText(TextField, 'Write a message…'),
      'Thanks!',
    );
    await tester.tap(find.text('Send'));
    await tester.pumpAndSettle();
    expect(fake.sentBody, 'Thanks!');
    expect(find.text('Thanks!'), findsOneWidget);
  });

  testWidgets('staff inbox hidden without permission', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        retry: noProviderRetry,
        overrides: [
          capabilitiesProvider.overrideWithValue(
            const Capabilities(
              roleKey: 'customer',
              roleName: 'Customer',
              permissions: [],
            ),
          ),
          supportChatRepositoryProvider.overrideWithValue(FakeChat()),
        ],
        child: MaterialApp(
          theme: LtTheme.dark(),
          home: const Scaffold(body: SupportInboxPage()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('No access to support chat'), findsOneWidget);
  });
}
