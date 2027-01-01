import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/design_system.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/b2b_commerce/domain/b2b_repository.dart';
import 'package:leadtend_app/features/b2b_commerce/presentation/pages/b2b_purchase_order_dialog.dart';
import 'package:leadtend_app/features/b2b_commerce/presentation/pages/b2b_relationship_dialogs.dart';
import 'package:leadtend_app/features/b2b_commerce/presentation/pages/b2b_rfq_dialogs.dart';
import 'package:material_ui/material_ui.dart';

/// Customer B2B commerce (backend ADR 0048, issue #58): supplier
/// directory, relationships, RFQs, quotations, contracts and
/// purchase orders, wired to the real `/customer/b2b/*` contract.
/// All data is live and participant-scoped server-side; empty and
/// error states are honest, never placeholder documents.
class B2bPage extends ConsumerStatefulWidget {
  const B2bPage({super.key});

  @override
  ConsumerState<B2bPage> createState() => _B2bPageState();
}

class _B2bPageState extends ConsumerState<B2bPage> {
  int _tab = 0;
  bool _loading = true;
  Failure? _failure;
  JsonMap _stats = const {};
  List<JsonMap> _directory = const [];
  List<JsonMap> _relationships = const [];
  List<JsonMap> _rfqs = const [];
  List<JsonMap> _quotations = const [];
  List<JsonMap> _contracts = const [];
  List<JsonMap> _purchaseOrders = const [];
  List<JsonMap> _events = const [];
  List<JsonMap> _ownBusinesses = const [];

  /// True when a relationship mutation succeeded server-side
  /// but the follow-up list refresh failed: the
  /// list may be stale and manage actions pause until a
  /// refresh succeeds.
  bool _relationshipsStale = false;

  /// Trading controls need the exact backend manage key; a
  /// view-only session never sees or fetches mutation data.
  bool get _canManage => ref.read(capabilitiesProvider).hasB2bManage;

  bool get _canView => ref.read(capabilitiesProvider).has('customer.b2b.view');

  B2bRepository get _repo => ref.read(b2bRepositoryProvider);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    // No customer.b2b.view = zero fetch, manage-only included
    //; the body renders an honest lock state.
    if (!_canView) {
      setState(() => _loading = false);
      return;
    }
    setState(() {
      _loading = true;
      _failure = null;
    });
    final canManage = _canManage;
    final results = await Future.wait([
      _repo.stats(),
      _repo.directory(),
      _repo.relationships(),
      _repo.rfqs(),
      _repo.quotations(),
      _repo.contracts(),
      _repo.purchaseOrders(),
      _repo.events(),
      if (canManage) _repo.ownBusinesses(),
    ]);
    if (!mounted) return;
    setState(() {
      _loading = false;
      // Stats is the canary: if it fails the whole surface is
      // unavailable (no business yet, or no access) and we say so.
      results[0].fold((body) => _stats = body, (failure) => _failure = failure);
      _directory = _items(results[1]);
      _relationships = _items(results[2]);
      _rfqs = _items(results[3]);
      _quotations = _items(results[4]);
      _contracts = _items(results[5]);
      _purchaseOrders = _items(results[6]);
      _events = _items(results[7]);
      _ownBusinesses = canManage ? _items(results[8]) : const [];
    });
  }

  List<JsonMap> _items(Result<JsonMap> result) =>
      result.fold(b2bItemsOf, (_) => const []);

  void _snack(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _act(String path, String label) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(label),
        content: const Text(
          'This sends the action to the other business and is '
          'recorded in the B2B event log.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final result = await _repo.action(path);
    if (!mounted) return;
    result.fold((_) {
      _snack('$label done.');
      unawaited(_load());
    }, (failure) => _snack(failure.message));
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          const PageHeader(
            title: 'B2B commerce',
            subtitle: 'Suppliers, RFQs, quotations, contracts, orders',
          ),
          PageBody(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
              child: _body(),
            ),
          ),
        ],
      ),
    );
  }

  Widget _body() {
    if (!_canView) {
      return const EmptyState(
        icon: Icons.lock_outline,
        title: 'B2B commerce unavailable',
        message:
            'This surface needs the customer.b2b.view permission. '
            'Nothing was loaded.',
      );
    }
    if (_loading) return const LoadingState(label: 'Loading B2B…');
    final failure = _failure;
    if (failure != null) return ErrorState(failure: failure, onRetry: _load);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SegmentedButton<int>(
            segments: const [
              ButtonSegment(value: 0, label: Text('Overview')),
              ButtonSegment(value: 1, label: Text('Directory')),
              ButtonSegment(value: 2, label: Text('RFQs')),
              ButtonSegment(value: 3, label: Text('Quotations')),
              ButtonSegment(value: 4, label: Text('Contracts')),
              ButtonSegment(value: 5, label: Text('Purchase orders')),
              ButtonSegment(value: 6, label: Text('Suppliers')),
            ],
            selected: {_tab},
            onSelectionChanged: (value) => setState(() => _tab = value.first),
          ),
        ),
        const SizedBox(height: 16),
        switch (_tab) {
          0 => _overview(),
          1 => _directoryTab(),
          2 => _rfqsTab(),
          3 => _quotationsTab(),
          4 => _contractsTab(),
          5 => _purchaseOrdersTab(),
          _ => _suppliersTab(),
        },
      ],
    );
  }

  Widget _overview() {
    String count(String key) => '${_stats.integer(key) ?? 0}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        KpiGrid(
          cards: [
            KpiCard(
              label: 'Directory businesses',
              value: count('directory_public_businesses'),
              icon: Icons.storefront_outlined,
            ),
            KpiCard(
              label: 'Supplier relationships',
              value: count('relationships'),
              icon: Icons.handshake_outlined,
            ),
            KpiCard(
              label: 'Open RFQs (buyer)',
              value: count('rfqs_open_as_buyer'),
              icon: Icons.request_quote_outlined,
            ),
            KpiCard(
              label: 'RFQ invites pending',
              value: count('rfq_invites_pending_as_supplier'),
              icon: Icons.mark_email_unread_outlined,
            ),
            KpiCard(
              label: 'Quotations submitted',
              value: count('quotations_submitted_as_supplier'),
              icon: Icons.description_outlined,
            ),
            KpiCard(
              label: 'Active contracts',
              value: count('contracts_active'),
              icon: Icons.assignment_turned_in_outlined,
            ),
            KpiCard(
              label: 'Open POs (buyer)',
              value: count('purchase_orders_open_as_buyer'),
              icon: Icons.shopping_cart_outlined,
            ),
            KpiCard(
              label: 'Open POs (supplier)',
              value: count('purchase_orders_open_as_supplier'),
              icon: Icons.local_shipping_outlined,
            ),
          ],
        ),
        const SizedBox(height: 16),
        SectionCard(
          title: 'Recent activity',
          subtitle: 'B2B event log for your businesses',
          child: _events.isEmpty
              ? const Text(
                  'No B2B activity yet. Publish your business to '
                  'the directory or send an RFQ to get started.',
                )
              : Column(
                  children: [
                    for (final event in _events)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.history_outlined),
                        title: Text(
                          '${Fmt.humanize(event.str('entity_type'))}: '
                          '${Fmt.humanize(event.str('from_status'))} → '
                          '${Fmt.humanize(event.str('to_status'))}',
                        ),
                        subtitle: Text(
                          [
                            Fmt.dateTime(event.date('created_at')),
                            if (event.str('note') != null) event.str('note')!,
                          ].join(' · '),
                        ),
                      ),
                  ],
                ),
        ),
      ],
    );
  }

  String _money(JsonMap doc, String key) =>
      Fmt.moneyMinor(doc.integer(key), currency: doc.str('currency'));

  Widget _empty(String title, String message, IconData icon) =>
      EmptyState(icon: icon, title: title, message: message);

  Widget _directoryTab() {
    if (_directory.isEmpty) {
      return _empty(
        'No directory listings',
        'No businesses have published a public B2B profile yet.',
        Icons.storefront_outlined,
      );
    }
    return SectionCard(
      title: 'Supplier directory',
      subtitle: 'Businesses open to B2B enquiries',
      child: Column(
        children: [
          for (final entry in _directory)
            ListTile(
              onTap: entry.str('business_id') == null
                  ? null
                  : () => unawaited(
                      showDirectoryEntryDialog(
                        context,
                        repo: _repo,
                        businessId: entry.str('business_id')!,
                      ),
                    ),
              contentPadding: EdgeInsets.zero,
              leading: CircleAvatar(
                child: Text(Fmt.initials(entry.str('name') ?? '?')),
              ),
              title: Row(
                children: [
                  Flexible(child: Text(entry.str('name') ?? 'Business')),
                  if (entry.boolean('verified') == true) ...[
                    const SizedBox(width: 6),
                    const Icon(Icons.verified_outlined, size: 18),
                  ],
                ],
              ),
              subtitle: Text(
                [
                  if (entry.str('headline') != null) entry.str('headline')!,
                  if (entry.str('category') != null) entry.str('category')!,
                  if (entry.str('city') != null || entry.str('country') != null)
                    [
                      entry.str('city'),
                      entry.str('country'),
                    ].whereType<String>().join(', '),
                  if (entry.integer('min_order_minor') != null)
                    'Min order ${_money(entry, 'min_order_minor')}',
                  if (entry.integer('lead_time_days') != null)
                    'Lead time ${entry.integer('lead_time_days')}d',
                ].join(' · '),
              ),
            ),
        ],
      ),
    );
  }

  Widget _docTile({
    required JsonMap doc,
    required String title,
    required List<String> subtitleParts,
    required List<(String, String)> actions,
    VoidCallback? onTap,
  }) {
    final id = doc.str('id');
    return ListTile(
      onTap: onTap,
      contentPadding: EdgeInsets.zero,
      title: Text(title),
      subtitle: Text(subtitleParts.join(' · ')),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          StatusChip(status: doc.str('status')),
          if (id != null && actions.isNotEmpty && _canManage)
            PopupMenuButton<String>(
              tooltip: 'Actions',
              onSelected: (path) {
                final label = actions.firstWhere((a) => a.$1 == path).$2;
                unawaited(_act(path.replaceAll('{id}', id), label));
              },
              itemBuilder: (context) => [
                for (final action in actions)
                  PopupMenuItem(value: action.$1, child: Text(action.$2)),
              ],
            ),
        ],
      ),
    );
  }

  Future<void> _createRfq() async {
    final created = await showCreateRfqDialog(
      context,
      repo: _repo,
      ownBusinesses: _ownBusinesses,
      directory: _directory,
    );
    if (created && mounted) {
      _snack('RFQ created.');
      unawaited(_load());
    }
  }

  Future<void> _openRfq(JsonMap rfq) async {
    final id = rfq.str('id');
    if (id == null) return;
    final changed = await showRfqDetailDialog(
      context,
      repo: _repo,
      rfqId: id,
      canManage: _canManage,
      ownBusinesses: _ownBusinesses,
      directory: _directory,
    );
    if (changed && mounted) unawaited(_load());
  }

  Widget _rfqsTab() {
    final header = _canManage
        ? Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.icon(
              onPressed: () => unawaited(_createRfq()),
              icon: const Icon(Icons.add),
              label: const Text('New RFQ'),
            ),
          )
        : null;
    if (_rfqs.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ?header,
          if (header != null) const SizedBox(height: 16),
          _empty(
            'No RFQs',
            'Requests for quotation you send or receive will appear here.',
            Icons.request_quote_outlined,
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ?header,
        if (header != null) const SizedBox(height: 16),
        SectionCard(
          title: 'Requests for quotation',
          child: Column(
            children: [
              for (final rfq in _rfqs)
                _docTile(
                  onTap: () => unawaited(_openRfq(rfq)),
                  doc: rfq,
                  title: rfq.str('title') ?? 'RFQ',
                  subtitleParts: [
                    Fmt.humanize(rfq.str('side')),
                    if (rfq.str('buyer_name') != null) rfq.str('buyer_name')!,
                    if (rfq.integer('budget_minor') != null)
                      'Budget ${_money(rfq, 'budget_minor')}',
                    '${rfq.integer('invite_count') ?? 0} invited',
                    '${rfq.integer('quotation_count') ?? 0} quotations',
                    if (rfq.date('deadline') != null)
                      'Deadline ${Fmt.date(rfq.date('deadline'))}',
                  ],
                  actions: const [
                    ('rfqs/{id}/open', 'Open RFQ'),
                    ('rfqs/{id}/close', 'Close RFQ'),
                    ('rfqs/{id}/decline', 'Decline invite'),
                    ('rfqs/{id}/cancel', 'Cancel RFQ'),
                  ],
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _quotationsTab() {
    if (_quotations.isEmpty) {
      return _empty(
        'No quotations',
        'Quotations you submit or receive will appear here.',
        Icons.description_outlined,
      );
    }
    return SectionCard(
      title: 'Quotations',
      child: Column(
        children: [
          for (final quote in _quotations)
            _docTile(
              doc: quote,
              title: quote.str('rfq_title') ?? 'Quotation',
              subtitleParts: [
                Fmt.humanize(quote.str('side')),
                if (quote.str('supplier_name') != null)
                  quote.str('supplier_name')!,
                _money(quote, 'total_minor'),
                if (quote.integer('lead_time_days') != null)
                  'Lead time ${quote.integer('lead_time_days')}d',
                if (quote.date('valid_until') != null)
                  'Valid until ${Fmt.date(quote.date('valid_until'))}',
              ],
              actions: const [
                ('quotations/{id}/accept', 'Accept quotation'),
                ('quotations/{id}/withdraw', 'Withdraw quotation'),
              ],
            ),
        ],
      ),
    );
  }

  Widget _contractsTab() {
    if (_contracts.isEmpty) {
      return _empty(
        'No contracts',
        'Accepted quotations become contracts here, with the '
            'agreed proposal snapshot preserved.',
        Icons.assignment_turned_in_outlined,
      );
    }
    return SectionCard(
      title: 'Contracts',
      child: Column(
        children: [
          for (final contract in _contracts)
            _docTile(
              doc: contract,
              title: contract.str('title') ?? 'Contract',
              subtitleParts: [
                Fmt.humanize(contract.str('side')),
                if (contract.str('buyer_name') != null)
                  'Buyer ${contract.str('buyer_name')}',
                if (contract.str('supplier_name') != null)
                  'Supplier ${contract.str('supplier_name')}',
                _money(contract, 'total_minor'),
              ],
              actions: const [
                ('contracts/{id}/accept', 'Accept contract'),
                ('contracts/{id}/complete', 'Complete contract'),
                ('contracts/{id}/dispute', 'Dispute contract'),
                ('contracts/{id}/cancel', 'Cancel contract'),
              ],
            ),
        ],
      ),
    );
  }

  Future<void> _createPurchaseOrder() async {
    final created = await showCreatePurchaseOrderDialog(
      context,
      repo: _repo,
      ownBusinesses: _ownBusinesses,
      contracts: _contracts,
      relationships: _relationships,
    );
    if (created == null || !mounted) return;
    setState(() => _purchaseOrders = [created, ..._purchaseOrders]);
    _snack(
      'Purchase order ${created.str('reference') ?? ''} '
      '(${Fmt.humanize(created.str('status'))}) created.',
    );
    unawaited(_load());
  }

  Widget _purchaseOrdersTab() {
    final header = _canManage
        ? Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.icon(
              key: const Key('b2b-new-purchase-order'),
              onPressed: () => unawaited(_createPurchaseOrder()),
              icon: const Icon(Icons.add),
              label: const Text('New purchase order'),
            ),
          )
        : null;
    if (_purchaseOrders.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ?header,
          if (header != null) const SizedBox(height: 16),
          _empty(
            'No purchase orders',
            'Purchase orders you issue against active contracts, '
                'or directly to qualified suppliers, will appear here.',
            Icons.shopping_cart_outlined,
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ?header,
        if (header != null) const SizedBox(height: 16),
        SectionCard(
          title: 'Purchase orders',
          child: Column(
            children: [
              for (final po in _purchaseOrders)
                _docTile(
                  doc: po,
                  title: po.str('reference') ?? 'Purchase order',
                  subtitleParts: [
                    Fmt.humanize(po.str('side')),
                    if (po.str('buyer_name') != null)
                      'Buyer ${po.str('buyer_name')}',
                    if (po.str('supplier_name') != null)
                      'Supplier ${po.str('supplier_name')}',
                    _money(po, 'total_minor'),
                    if (po.date('expected_delivery_at') != null)
                      'Delivery ${Fmt.date(po.date('expected_delivery_at'))}',
                  ],
                  actions: const [
                    ('purchase-orders/{id}/issue', 'Issue PO'),
                    ('purchase-orders/{id}/acknowledge', 'Acknowledge PO'),
                    ('purchase-orders/{id}/fulfill', 'Fulfill PO'),
                    ('purchase-orders/{id}/cancel', 'Cancel PO'),
                  ],
                ),
            ],
          ),
        ),
      ],
    );
  }

  /// Qualify/re-qualify one supplier relationship (
  /// customer.b2b.manage, no step-up): confirm, then the
  /// server recomputes the score from stored facts only and
  /// returns the fresh relationship with its breakdown.
  /// Refusals stay verbatim in the dialog; the list row is
  /// replaced only from the server-confirmed response.
  Future<void> _qualify(JsonMap rel) async {
    final id = rel.str('id');
    if (id == null) return;
    final updated = await showDialog<JsonMap>(
      context: context,
      barrierDismissible: false,
      builder: (context) => _QualifyDialog(
        supplierName: rel.str('supplier_name') ?? 'Supplier',
        onQualify: () => _repo.qualifyRelationship(id),
      ),
    );
    if (updated == null || !mounted) return;
    setState(() {
      _relationships = [
        for (final row in _relationships)
          if (row.str('id') == id) updated else row,
      ];
    });
    _snack(
      'Qualification updated: '
      '${updated.integer('qualification_score') ?? '—'}/100 '
      '(${Fmt.humanize(updated.str('status'))}).',
    );
  }

  /// Refresh only the relationships list after a
  /// server-confirmed mutation. A failed refresh
  /// keeps the confirmed row, marks the list stale and
  /// pauses manage actions until a refresh succeeds.
  Future<void> _refreshRelationships() async {
    final result = await _repo.relationships();
    if (!mounted) return;
    result.fold(
      (body) => setState(() {
        _relationships = b2bItemsOf(body);
        _relationshipsStale = false;
      }),
      (_) => setState(() => _relationshipsStale = true),
    );
  }

  Future<void> _createRelationship() async {
    final created = await showCreateRelationshipDialog(
      context,
      repo: _repo,
      ownBusinesses: _ownBusinesses,
      directory: _directory,
    );
    if (created == null || !mounted) return;
    setState(() => _relationships = [created, ..._relationships]);
    _snack(
      'Supplier "${created.str('supplier_name') ?? 'Supplier'}" added '
      '(${Fmt.humanize(created.str('status'))}).',
    );
    await _refreshRelationships();
  }

  Future<void> _changeRelationshipStatus(JsonMap rel) async {
    final updated = await showRelationshipStatusDialog(
      context,
      repo: _repo,
      relationship: rel,
    );
    if (updated == null || !mounted) return;
    setState(() {
      _relationships = [
        for (final row in _relationships)
          if (row.str('id') == updated.str('id')) updated else row,
      ];
    });
    _snack(
      '"${updated.str('supplier_name') ?? 'Supplier'}" is now '
      '${Fmt.humanize(updated.str('status'))}.',
    );
    await _refreshRelationships();
  }

  Future<void> _openRelationshipNotes(JsonMap rel) async {
    final changed = await showRelationshipNotesDialog(
      context,
      repo: _repo,
      relationship: rel,
      canManage: _canManage && !_relationshipsStale,
    );
    if (changed && mounted) await _refreshRelationships();
  }

  Widget _suppliersTab() {
    final managePaused = !_canManage || _relationshipsStale;
    final header = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_relationshipsStale) ...[
          const NoticeBanner(
            message:
                'The supplier list could not be refreshed after '
                'the last change, so it may be stale. Supplier '
                'changes are paused until a refresh succeeds.',
            isError: true,
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              key: const Key('b2b-rel-retry-refresh'),
              onPressed: () => unawaited(_refreshRelationships()),
              icon: const Icon(Icons.refresh_outlined),
              label: const Text('Retry refresh'),
            ),
          ),
          const SizedBox(height: 16),
        ],
        if (_canManage)
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.icon(
              key: const Key('b2b-rel-add'),
              onPressed: managePaused
                  ? null
                  : () => unawaited(_createRelationship()),
              icon: const Icon(Icons.add),
              label: const Text('Add supplier'),
            ),
          ),
      ],
    );
    if (_relationships.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          header,
          if (_canManage) const SizedBox(height: 16),
          _empty(
            'No supplier relationships',
            'Add a verified supplier from the directory to '
                'build your approved supplier list.',
            Icons.handshake_outlined,
          ),
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        header,
        if (_canManage || _relationshipsStale) const SizedBox(height: 16),
        SectionCard(
          title: 'Supplier relationships',
          child: Column(
            children: [
              for (final rel in _relationships) ...[
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: CircleAvatar(
                    child: Text(Fmt.initials(rel.str('supplier_name') ?? '?')),
                  ),
                  title: Row(
                    children: [
                      Flexible(
                        child: Text(rel.str('supplier_name') ?? 'Supplier'),
                      ),
                      if (rel.boolean('supplier_verified') == true) ...[
                        const SizedBox(width: 6),
                        const Icon(Icons.verified_outlined, size: 18),
                      ],
                    ],
                  ),
                  subtitle: Text(
                    [
                      if (rel.integer('qualification_score') != null)
                        'Qualification ${rel.integer('qualification_score')}/100',
                      if (rel.date('qualified_at') != null)
                        'Qualified ${Fmt.date(rel.date('qualified_at'))}',
                      '${rel.integer('note_count') ?? 0} notes',
                      'Since ${Fmt.date(rel.date('created_at'))}',
                    ].join(' · '),
                  ),
                  trailing: StatusChip(status: rel.str('status')),
                ),
                if (rel.str('id') != null)
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      OutlinedButton.icon(
                        key: Key('b2b-notes-${rel.str('id')}'),
                        onPressed: () => unawaited(_openRelationshipNotes(rel)),
                        icon: const Icon(Icons.sticky_note_2_outlined),
                        label: Text(
                          'Notes (${rel.integer('note_count') ?? 0})',
                        ),
                      ),
                      if (_canManage) ...[
                        OutlinedButton.icon(
                          key: Key('b2b-rel-status-${rel.str('id')}'),
                          onPressed: managePaused
                              ? null
                              : () => unawaited(_changeRelationshipStatus(rel)),
                          icon: const Icon(Icons.swap_horiz_outlined),
                          label: const Text('Change status'),
                        ),
                        OutlinedButton.icon(
                          key: Key('b2b-qualify-${rel.str('id')}'),
                          onPressed: managePaused
                              ? null
                              : () => unawaited(_qualify(rel)),
                          icon: const Icon(Icons.fact_check_outlined),
                          label: Text(
                            rel.integer('qualification_score') == null
                                ? 'Qualify supplier'
                                : 'Re-qualify supplier',
                          ),
                        ),
                      ],
                    ],
                  ),
                const SizedBox(height: 8),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

/// Confirm + result dialog for relationship qualification
///. The breakdown shown is the server's own:
/// formula and per-factor points verbatim, never recomputed
/// or invented in the app.
class _QualifyDialog extends StatefulWidget {
  const _QualifyDialog({required this.supplierName, required this.onQualify});
  final String supplierName;
  final Future<Result<JsonMap>> Function() onQualify;

  @override
  State<_QualifyDialog> createState() => _QualifyDialogState();
}

class _QualifyDialogState extends State<_QualifyDialog> {
  bool _busy = false;
  String? _error;
  JsonMap? _result;

  Future<void> _run() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final result = await widget.onQualify();
    if (!mounted) return;
    result.fold(
      (body) => setState(() {
        _busy = false;
        _result = body;
      }),
      (failure) => setState(() {
        _busy = false;
        _error = failure.message;
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final result = _result;
    return AlertDialog(
      title: Text(result == null ? 'Qualify supplier' : 'Qualification result'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (_error != null) ...[
              NoticeBanner(message: _error!, isError: true),
              const SizedBox(height: 12),
            ],
            if (result == null)
              Text(
                'Recompute the qualification score for '
                '"${widget.supplierName}" from stored facts only '
                '(verified business, public profile, approved '
                'document, team size, fulfilled purchase orders)? '
                'A prospect scoring 50 or more becomes qualified. '
                'The result is recorded in the B2B event log.',
              )
            else ...[
              Text(
                'Score ${result.integer('qualification_score') ?? '—'}'
                '/100 · Status ${Fmt.humanize(result.str('status'))}',
                key: const Key('b2b-qualify-score'),
              ),
              const SizedBox(height: 8),
              ..._breakdownLines(result),
            ],
          ],
        ),
      ),
      actions: [
        if (result == null) ...[
          TextButton(
            onPressed: _busy ? null : () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            key: const Key('b2b-qualify-confirm'),
            onPressed: _busy ? null : _run,
            child: Text(_busy ? 'Qualifying…' : 'Qualify'),
          ),
        ] else
          FilledButton(
            key: const Key('b2b-qualify-done'),
            onPressed: () => Navigator.pop(context, result),
            child: const Text('Done'),
          ),
      ],
    );
  }

  List<Widget> _breakdownLines(JsonMap result) {
    final breakdown = result.nested('score_breakdown');
    final formula = breakdown.str('formula');
    final factors = breakdown.nestedList('factors');
    if (formula == null && factors.isEmpty) {
      return const [Text('The server returned no score breakdown.')];
    }
    return [
      if (formula != null) Text(formula),
      for (final factor in factors)
        Text(
          '${Fmt.humanize(factor.str('factor'))}: '
          '${factor.integer('points') ?? '—'}'
          '/${factor.integer('max_points') ?? '—'}',
        ),
    ];
  }
}
