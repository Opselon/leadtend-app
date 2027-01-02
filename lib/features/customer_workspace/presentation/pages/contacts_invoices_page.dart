import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/design_system.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/customer_workspace/domain/entities/customer_invoice.dart';
import 'package:leadtend_app/features/customer_workspace/domain/entities/migration_models.dart';
import 'package:leadtend_app/features/customer_workspace/presentation/widgets/customer_contact_edit_dialog.dart';
import 'package:leadtend_app/features/customer_workspace/presentation/widgets/record_detail_dialog.dart';
import 'package:leadtend_app/features/customer_workspace/presentation/widgets/workspace_widgets.dart';
import 'package:material_ui/material_ui.dart';

/// Own contacts/customers/suppliers and sales invoices (ADR
/// 0052/0054). These are the customer's own receivables — what
/// their buyers owe them — never LeadTend billing, and recording
/// a status moves no money. Receivables summary is
/// server-computed per currency; collection rate renders "—"
/// when nothing is collectable yet (unavailable is not zero).
///
/// Permission-gated on the exact backend keys: a section without
/// its view key fetches nothing (manage-without-view included)
/// and manage actions appear only with the manage key. Invoice
/// detail/edit always start from a fresh GET of the single
/// invoice, never from a possibly stale list row.
class ContactsInvoicesPage extends ConsumerStatefulWidget {
  const ContactsInvoicesPage({super.key, this.initialTab = 0});

  /// 0 = contacts, 1 = invoices.
  final int initialTab;

  @override
  ConsumerState<ContactsInvoicesPage> createState() =>
      _ContactsInvoicesPageState();
}

class _ContactsInvoicesPageState extends ConsumerState<ContactsInvoicesPage> {
  late int _tab = widget.initialTab;
  bool _loading = true;
  bool _loadingMore = false;
  Object? _loadError;

  /// A refresh after a confirmed change failed: shown data may
  /// be stale, so manage actions stay disabled until a reload
  /// succeeds.
  bool _stale = false;
  List<JsonMap> _contacts = const [];
  List<CustomerInvoice> _invoices = const [];
  int _invoiceTotal = 0;
  List<JsonMap> _summaries = const [];
  String? _kindFilter;
  String? _statusFilter;
  String _invoiceQuery = '';
  Timer? _searchDebounce;

  Capabilities get _caps => ref.read(capabilitiesProvider);
  bool get _canViewContacts => _caps.has(Perm.customerContactsView);
  bool get _canManageContacts => _caps.has(Perm.customerContactsManage);
  bool get _canViewInvoices => _caps.has(Perm.customerInvoicesView);
  bool get _canManageInvoices => _caps.has(Perm.customerInvoicesManage);

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    final repo = ref.read(migrationRepositoryProvider);
    Object? error;
    var contacts = _contacts;
    var invoices = _invoices;
    var total = _invoiceTotal;
    var summaries = _summaries;
    if (_canViewContacts) {
      final result = await repo.contacts(kind: _kindFilter);
      error ??= result.failureOrNull;
      if (result.failureOrNull == null) {
        contacts = itemsOf(result.valueOrNull);
      }
    }
    if (_canViewInvoices) {
      final list = await repo.invoices(
        status: _statusFilter,
        query: _invoiceQuery.isEmpty ? null : _invoiceQuery,
      );
      error ??= list.failureOrNull;
      if (list.failureOrNull == null) {
        final envelope = asJsonMap(list.valueOrNull);
        invoices = itemsOf(list.valueOrNull)
            .map(CustomerInvoice.fromJson)
            .toList();
        total = envelope.integer('total') ?? invoices.length;
      }
      final summary = await repo.invoiceSummary();
      error ??= summary.failureOrNull;
      if (summary.failureOrNull == null) {
        summaries = summary.valueOrNull?.nestedList('summaries') ?? const [];
      }
    }
    if (!mounted) return;
    setState(() {
      _loading = false;
      // A failed refresh keeps the last good data visible but
      // marks it stale; a failed first load shows the error.
      final hadData = _contacts.isNotEmpty || _invoices.isNotEmpty;
      _loadError = error != null && !hadData ? error : null;
      _stale = error != null && hadData;
      _contacts = contacts;
      _invoices = invoices;
      _invoiceTotal = total;
      _summaries = summaries;
    });
    if (error != null && _stale) {
      showSnack(
        context,
        'Refresh failed — showing possibly stale data. '
        '${asFailure(error, 'Could not refresh.').message}',
      );
    }
  }

  Future<void> _reload() async {
    setState(() => _loading = true);
    await _load();
  }

  Future<void> _loadMoreInvoices() async {
    if (_loadingMore || !_canViewInvoices) return;
    setState(() => _loadingMore = true);
    final result = await ref
        .read(migrationRepositoryProvider)
        .invoices(
          status: _statusFilter,
          query: _invoiceQuery.isEmpty ? null : _invoiceQuery,
          offset: _invoices.length,
        );
    if (!mounted) return;
    setState(() => _loadingMore = false);
    final failure = result.failureOrNull;
    if (failure != null) {
      // Keep what is shown; the button stays for a retry.
      showSnack(context, failure.message);
      return;
    }
    final envelope = asJsonMap(result.valueOrNull);
    setState(() {
      _invoices = [
        ..._invoices,
        ...itemsOf(result.valueOrNull).map(CustomerInvoice.fromJson),
      ];
      _invoiceTotal = envelope.integer('total') ?? _invoices.length;
    });
  }

  @override
  Widget build(BuildContext context) {
    final caps = ref.watch(capabilitiesProvider);
    final canViewContacts = caps.has(Perm.customerContactsView);
    final canViewInvoices = caps.has(Perm.customerInvoicesView);
    return SafeArea(
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          PageHeader(
            title: 'Contacts & invoices',
            subtitle:
                'Your customers, suppliers and what they owe you. '
                'Bring existing records over with business migration.',
            actions: [
              FilledButton.icon(
                onPressed: () => context.push('/my-business/migration'),
                icon: const Icon(Icons.upload_file_outlined),
                label: const Text('Import'),
              ),
            ],
          ),
          PageBody(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
              child: _loading
                  ? const SkeletonList(rows: 4, shrinkWrap: true)
                  : _loadError != null
                  ? WorkspaceUnavailable(
                      section: 'Contacts & invoices',
                      failure: asFailure(
                        _loadError!,
                        'Could not load contacts and invoices.',
                      ),
                      onRetry: _reload,
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SegmentedButton<int>(
                          segments: const [
                            ButtonSegment(
                              value: 0,
                              icon: Icon(Icons.people_outline),
                              label: Text('Contacts'),
                            ),
                            ButtonSegment(
                              value: 1,
                              icon: Icon(Icons.receipt_long_outlined),
                              label: Text('Invoices'),
                            ),
                          ],
                          selected: {_tab},
                          onSelectionChanged: (s) =>
                              setState(() => _tab = s.first),
                        ),
                        const SizedBox(height: 16),
                        if (_stale) ...[
                          _staleBanner(context),
                          const SizedBox(height: 16),
                        ],
                        if (_tab == 0)
                          canViewContacts
                              ? _contactsCard(context)
                              : const _NoPermissionCard(
                                  section: 'Contacts',
                                  permission: Perm.customerContactsView,
                                ),
                        if (_tab == 1)
                          canViewInvoices
                              ? Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    _summaryCard(context),
                                    const SizedBox(height: 16),
                                    _invoicesCard(context),
                                  ],
                                )
                              : const _NoPermissionCard(
                                  section: 'Invoices',
                                  permission: Perm.customerInvoicesView,
                                ),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _staleBanner(BuildContext context) {
    final theme = Theme.of(context);
    return SectionCard(
      title: 'Data may be stale',
      subtitle:
          'The last refresh failed, so editing is paused until '
          'the data reloads.',
      trailing: TextButton(onPressed: _reload, child: const Text('Retry')),
      child: Text(
        'Changes already confirmed by the server are saved.',
        style: theme.textTheme.bodyMedium?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }

  Widget _contactsCard(BuildContext context) {
    final canManage = _canManageContacts && !_stale;
    return SectionCard(
      title: 'Contacts',
      subtitle: '${_contacts.length} shown',
      trailing: canManage
          ? IconButton(
              tooltip: 'Add contact',
              onPressed: _addContact,
              icon: const Icon(Icons.add),
            )
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            children: [
              for (final (value, label) in const [
                (null, 'All'),
                ('customer', 'Customers'),
                ('supplier', 'Suppliers'),
                ('contact', 'Contacts'),
              ])
                ChoiceChip(
                  label: Text(label),
                  selected: _kindFilter == value,
                  onSelected: (_) {
                    setState(() => _kindFilter = value);
                    _reload();
                  },
                ),
            ],
          ),
          const SizedBox(height: 8),
          if (_contacts.isEmpty)
            const EmptyState(
              icon: Icons.people_outline,
              title: 'No contacts yet',
              message:
                  'Add your first customer or supplier, or import '
                  'your existing list from a CSV or Excel file.',
            )
          else
            for (final contact in _contacts)
              ListTile(
                contentPadding: EdgeInsets.zero,
                onTap: () => _openContactDetail(contact),
                leading: CircleAvatar(
                  child: Text(
                    (contact.str('name') ?? '?').characters.first.toUpperCase(),
                  ),
                ),
                title: Text(contact.str('name') ?? ''),
                subtitle: Text(
                  [
                    contact.str('kind') ?? 'contact',
                    if (contact.str('company') != null) contact.str('company')!,
                    if (contact.str('email') != null) contact.str('email')!,
                    if (contact.str('phone') != null) contact.str('phone')!,
                  ].join(' · '),
                ),
                trailing: canManage
                    ? Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: 'Edit contact',
                            icon: const Icon(Icons.edit_outlined),
                            onPressed: () => _editContact(contact),
                          ),
                          IconButton(
                            tooltip: 'Delete contact',
                            icon: const Icon(Icons.delete_outline),
                            onPressed: () => _deleteContact(contact),
                          ),
                        ],
                      )
                    : null,
              ),
        ],
      ),
    );
  }

  Widget _summaryCard(BuildContext context) {
    final theme = Theme.of(context);
    return SectionCard(
      title: 'Receivables',
      subtitle: 'Per currency — amounts are never mixed across currencies.',
      child: _summaries.isEmpty
          ? Text(
              'No invoices yet.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final summary in _summaries) ...[
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      KpiCard(
                        label: 'Outstanding (${summary.str('currency')})',
                        value: Fmt.moneyMinor(
                          summary.integer('outstanding_minor'),
                          currency: summary.str('currency') ?? 'USD',
                        ),
                        hint:
                            '${(summary.integer('issued_count') ?? 0) + (summary.integer('overdue_count') ?? 0)} invoices',
                        icon: Icons.hourglass_top_outlined,
                      ),
                      KpiCard(
                        label: 'Overdue',
                        value: Fmt.moneyMinor(
                          summary.integer('overdue_minor'),
                          currency: summary.str('currency') ?? 'USD',
                        ),
                        hint:
                            '${summary.integer('overdue_count') ?? 0} invoices',
                        icon: Icons.warning_amber_outlined,
                      ),
                      KpiCard(
                        label: 'Paid',
                        value: Fmt.moneyMinor(
                          summary.integer('paid_minor'),
                          currency: summary.str('currency') ?? 'USD',
                        ),
                        hint: '${summary.integer('paid_count') ?? 0} invoices',
                        icon: Icons.check_circle_outline,
                      ),
                      KpiCard(
                        label: 'Collection rate',
                        value: Fmt.percent(
                          summary.decimal('collection_rate_percent'),
                        ),
                        hint: summary.decimal('collection_rate_percent') == null
                            ? 'Nothing collectable yet'
                            : 'Paid of paid + outstanding',
                        icon: Icons.percent_outlined,
                      ),
                    ],
                  ),
                ],
              ],
            ),
    );
  }

  Widget _invoicesCard(BuildContext context) {
    final canManage = _canManageInvoices && !_stale;
    return SectionCard(
      title: 'Invoices',
      subtitle: '${_invoices.length} of $_invoiceTotal shown',
      trailing: canManage
          ? IconButton(
              key: const Key('invoice-add-button'),
              tooltip: 'Add invoice',
              onPressed: () => _invoiceForm(),
              icon: const Icon(Icons.add),
            )
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            key: const Key('invoice-search-field'),
            decoration: const InputDecoration(
              labelText: 'Search number, customer or email',
              prefixIcon: Icon(Icons.search),
            ),
            onChanged: (value) {
              _searchDebounce?.cancel();
              _searchDebounce = Timer(const Duration(milliseconds: 350), () {
                if (!mounted) return;
                setState(() => _invoiceQuery = value.trim());
                _reload();
              });
            },
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            children: [
              for (final (value, label) in const [
                (null, 'All'),
                ('draft', 'Draft'),
                ('issued', 'Issued'),
                ('overdue', 'Overdue'),
                ('paid', 'Paid'),
                ('void', 'Void'),
              ])
                ChoiceChip(
                  label: Text(label),
                  selected: _statusFilter == value,
                  onSelected: (_) {
                    setState(() => _statusFilter = value);
                    _reload();
                  },
                ),
            ],
          ),
          const SizedBox(height: 8),
          if (_invoices.isEmpty)
            EmptyState(
              icon: Icons.receipt_long_outlined,
              title: 'No invoices yet',
              message: _invoiceQuery.isNotEmpty || _statusFilter != null
                  ? 'No invoices match this search or filter.'
                  : 'Add an invoice or import your existing invoices '
                        'from a CSV or Excel file.',
            )
          else ...[
            for (final invoice in _invoices)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.receipt_long_outlined),
                title: Text('${invoice.number} · ${invoice.customerName}'),
                subtitle: Text(
                  [
                    invoice.status.isEmpty ? 'unknown status' : invoice.status,
                    if (invoice.dueOn != null) 'due ${invoice.dueOn}',
                  ].join(' · '),
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      Fmt.moneyMinor(
                        invoice.totalMinor,
                        currency: invoice.currency.isEmpty
                            ? 'USD'
                            : invoice.currency,
                      ),
                    ),
                    if (canManage)
                      IconButton(
                        tooltip: 'Delete invoice',
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () => _deleteInvoice(invoice),
                      ),
                  ],
                ),
                onTap: invoice.id.isEmpty
                    ? null
                    : () => _invoiceDetail(invoice.id),
              ),
            if (_invoices.length < _invoiceTotal) ...[
              const SizedBox(height: 8),
              OutlinedButton(
                key: const Key('invoice-load-more'),
                onPressed: _loadingMore ? null : _loadMoreInvoices,
                child: Text(
                  _loadingMore
                      ? 'Loading…'
                      : 'Load more (${_invoiceTotal - _invoices.length} '
                            'remaining)',
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }

  /// Tap a contact: fresh single-record detail, gated on the
  /// exact `customer.contacts.view` key (no key = zero fetch;
  /// the contacts section itself already requires the key).
  Future<void> _openContactDetail(JsonMap contact) async {
    if (!_canViewContacts) return;
    final id = contact.str('id');
    if (id == null) return;
    final result = await ref.read(migrationRepositoryProvider).contact(id);
    if (!mounted) return;
    final fresh = result.valueOrNull;
    if (fresh == null) {
      await showRecordRefusalDialog(
        context,
        title: 'Contact details',
        message: result.failureOrNull!.message,
      );
      return;
    }
    final editChosen = await showRecordDetailDialog(
      context,
      title: 'Contact details',
      primaryActionLabel: _canManageContacts && !_stale ? 'Edit' : null,
      lines: [
        ('Name', fresh.str('name') ?? '—'),
        ('Kind', fresh.str('kind') ?? '—'),
        ('Company', fresh.str('company') ?? '—'),
        ('Email', fresh.str('email') ?? '—'),
        ('Phone', fresh.str('phone') ?? '—'),
        ('Notes', fresh.str('notes') ?? '—'),
        ('External ref', fresh.str('external_ref') ?? '—'),
        ('Created', fresh.str('created_at') ?? '—'),
        ('Updated', fresh.str('updated_at') ?? '—'),
      ],
    );
    if (editChosen && mounted) {
      await _editContactForm(id, fresh);
    }
  }

  /// Edit starts from a fresh single-contact GET, never the list
  /// row: the PUT is a full replace, so seeding from a stale row
  /// could erase fields the row does not carry (notes, external
  /// reference). View key seeds, manage key saves; the section
  /// itself already requires the view key, and the edit
  /// affordance only renders with the manage key.
  Future<void> _editContact(JsonMap contact) async {
    if (!_canViewContacts || !_canManageContacts || _stale) return;
    final id = contact.str('id');
    if (id == null) return;
    final result = await ref.read(migrationRepositoryProvider).contact(id);
    if (!mounted) return;
    final fresh = result.valueOrNull;
    if (fresh == null) {
      await showRecordRefusalDialog(
        context,
        title: 'Edit contact',
        message: result.failureOrNull!.message,
      );
      return;
    }
    await _editContactForm(id, fresh);
  }

  Future<void> _editContactForm(String id, JsonMap fresh) async {
    final saved = await showCustomerContactEditDialog(
      context,
      fresh: fresh,
      onSave: (body) async {
        final result = await ref
            .read(migrationRepositoryProvider)
            .updateContact(id, body);
        return result.failureOrNull?.message;
      },
    );
    if (!saved || !mounted) return;
    // Refresh only after the server confirmed the write.
    await _load();
  }

  Future<void> _deleteContact(JsonMap contact) async {
    final id = contact.str('id');
    if (id == null) return;
    final confirmed = await _confirmDelete(
      title: 'Delete contact?',
      body:
          'Delete ${contact.str('name') ?? 'this contact'}? '
          'This cannot be undone.',
    );
    if (!confirmed || !mounted) return;
    final result = await ref
        .read(migrationRepositoryProvider)
        .deleteContact(id);
    if (!mounted) return;
    if (result.failureOrNull != null) {
      showSnack(context, result.failureOrNull!.message);
      return;
    }
    await _load();
  }

  Future<void> _deleteInvoice(CustomerInvoice invoice) async {
    if (invoice.id.isEmpty) return;
    final confirmed = await _confirmDelete(
      title: 'Delete invoice?',
      body:
          'Delete invoice ${invoice.number} for '
          '${invoice.customerName} '
          '(${Fmt.moneyMinor(invoice.totalMinor, currency: invoice.currency.isEmpty ? 'USD' : invoice.currency)})? '
          'This cannot be undone.',
    );
    if (!confirmed || !mounted) return;
    final result = await ref
        .read(migrationRepositoryProvider)
        .deleteInvoice(invoice.id);
    if (!mounted) return;
    if (result.failureOrNull != null) {
      showSnack(context, result.failureOrNull!.message);
      return;
    }
    await _load();
  }

  Future<bool> _confirmDelete({
    required String title,
    required String body,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    return confirmed ?? false;
  }

  /// Fresh single-invoice fetch, then a read-only detail view.
  /// Edit starts from this fetched record only.
  Future<void> _invoiceDetail(String id) async {
    final result = await ref.read(migrationRepositoryProvider).invoice(id);
    if (!mounted) return;
    final failure = result.failureOrNull;
    if (failure != null) {
      showSnack(context, failure.message);
      return;
    }
    final invoice = CustomerInvoice.fromJson(result.valueOrNull ?? const {});
    final canManage = _canManageInvoices && !_stale;
    final action = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Invoice ${invoice.number}'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _detailRow('Customer', invoice.customerName),
              if (invoice.customerEmail != null)
                _detailRow('Customer email', invoice.customerEmail!),
              _detailRow(
                'Status',
                invoice.status.isEmpty ? 'unknown' : invoice.status,
              ),
              _detailRow(
                'Subtotal',
                Fmt.moneyMinor(
                  invoice.subtotalMinor,
                  currency: invoice.currency,
                ),
              ),
              _detailRow(
                'Tax',
                Fmt.moneyMinor(invoice.taxMinor, currency: invoice.currency),
              ),
              _detailRow(
                'Total',
                Fmt.moneyMinor(invoice.totalMinor, currency: invoice.currency),
              ),
              if (invoice.issuedOn != null)
                _detailRow('Issued', invoice.issuedOn!),
              if (invoice.dueOn != null) _detailRow('Due', invoice.dueOn!),
              if (invoice.paidOn != null) _detailRow('Paid', invoice.paidOn!),
              if (invoice.externalRef != null)
                _detailRow('External reference', invoice.externalRef!),
              if (invoice.notes != null) _detailRow('Notes', invoice.notes!),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Close'),
          ),
          if (canManage)
            FilledButton(
              key: const Key('invoice-edit-button'),
              onPressed: () => Navigator.pop(dialogContext, 'edit'),
              child: const Text('Edit'),
            ),
        ],
      ),
    );
    if (action == 'edit' && mounted) {
      await _invoiceForm(existing: invoice);
    }
  }

  Widget _detailRow(String label, String value) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 130,
            child: Text(
              label,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(child: Text(value)),
        ],
      ),
    );
  }

  /// Shared create/edit form. [existing] comes from the fresh
  /// single-invoice GET; the save is a full-replace PUT (or POST
  /// for a new invoice) and server refusals stay in the dialog
  /// verbatim.
  Future<void> _invoiceForm({CustomerInvoice? existing}) async {
    final draft = existing?.toDraft() ?? const CustomerInvoiceDraft();
    final number = TextEditingController(text: draft.number);
    final customer = TextEditingController(text: draft.customerName);
    final email = TextEditingController(text: draft.customerEmail);
    final currency = TextEditingController(text: draft.currency);
    final subtotal = TextEditingController(
      text: draft.subtotalMinor?.toString() ?? '',
    );
    final tax = TextEditingController(text: draft.taxMinor?.toString() ?? '');
    final issued = TextEditingController(text: draft.issuedOn);
    final due = TextEditingController(text: draft.dueOn);
    final paid = TextEditingController(text: draft.paidOn);
    final notes = TextEditingController(text: draft.notes);
    final externalRef = TextEditingController(text: draft.externalRef);
    var status = draft.status;
    String? contactId = draft.contactId;
    String? formError;
    var saving = false;

    final contactOptions = <(String?, String)>[
      (null, 'No linked contact'),
      for (final contact in _contacts)
        if (contact.str('id') != null)
          (contact.str('id'), contact.str('name') ?? 'Contact'),
      if (contactId != null && !_contacts.any((c) => c.str('id') == contactId))
        (contactId, 'Linked contact (unchanged)'),
    ];

    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) {
          int? minorOf(TextEditingController c) =>
              c.text.trim().isEmpty ? null : int.tryParse(c.text.trim());
          final subtotalMinor = minorOf(subtotal);
          final taxMinor = minorOf(tax);
          final totalPreview =
              (subtotal.text.trim().isEmpty || subtotalMinor != null) &&
                  (tax.text.trim().isEmpty || taxMinor != null)
              ? (subtotalMinor ?? 0) + (taxMinor ?? 0)
              : null;
          return AlertDialog(
            title: Text(existing == null ? 'Add invoice' : 'Edit invoice'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  WorkspaceField(controller: number, label: 'Invoice number'),
                  const SizedBox(height: 12),
                  WorkspaceField(controller: customer, label: 'Customer name'),
                  const SizedBox(height: 12),
                  WorkspaceField(
                    controller: email,
                    label: 'Customer email (optional)',
                    keyboardType: TextInputType.emailAddress,
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    initialValue: status,
                    decoration: const InputDecoration(labelText: 'Status'),
                    items: [
                      for (final value in customerInvoiceStatuses)
                        DropdownMenuItem(
                          value: value,
                          child: Text(Fmt.humanize(value)),
                        ),
                    ],
                    onChanged: (value) =>
                        setDialogState(() => status = value ?? status),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String?>(
                    isExpanded: true,
                    initialValue: contactId,
                    decoration: const InputDecoration(
                      labelText: 'Linked contact',
                    ),
                    items: [
                      for (final (value, label) in contactOptions)
                        DropdownMenuItem(value: value, child: Text(label)),
                    ],
                    onChanged: (value) =>
                        setDialogState(() => contactId = value),
                  ),
                  const SizedBox(height: 12),
                  WorkspaceField(controller: currency, label: 'Currency'),
                  const SizedBox(height: 12),
                  WorkspaceField(
                    controller: subtotal,
                    label: 'Subtotal (minor units, 1250 = 12.50)',
                    keyboardType: TextInputType.number,
                  ),
                  const SizedBox(height: 12),
                  WorkspaceField(
                    controller: tax,
                    label: 'Tax (minor units)',
                    keyboardType: TextInputType.number,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    totalPreview == null
                        ? 'Total: enter whole minor units'
                        : 'Total: ${Fmt.moneyMinor(totalPreview, currency: currency.text.trim().toUpperCase())} '
                              '(subtotal + tax, confirmed by the server)',
                  ),
                  const SizedBox(height: 12),
                  WorkspaceField(
                    controller: issued,
                    label: 'Issued date (YYYY-MM-DD, optional)',
                  ),
                  const SizedBox(height: 12),
                  WorkspaceField(
                    controller: due,
                    label: 'Due date (YYYY-MM-DD, optional)',
                  ),
                  const SizedBox(height: 12),
                  WorkspaceField(
                    controller: paid,
                    label: 'Paid date (YYYY-MM-DD, optional)',
                  ),
                  const SizedBox(height: 12),
                  WorkspaceField(
                    controller: externalRef,
                    label: 'External reference (optional)',
                  ),
                  const SizedBox(height: 12),
                  WorkspaceField(
                    controller: notes,
                    label: 'Notes (optional)',
                    maxLines: 3,
                  ),
                  if (formError != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      formError!,
                      style: TextStyle(
                        color: Theme.of(dialogContext).colorScheme.error,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: saving
                    ? null
                    : () => Navigator.pop(dialogContext, false),
                child: const Text('Cancel'),
              ),
              FilledButton(
                key: const Key('invoice-save-button'),
                onPressed: saving
                    ? null
                    : () async {
                        final subtotalMinor = minorOf(subtotal);
                        final taxMinor = minorOf(tax);
                        if ((subtotal.text.trim().isNotEmpty &&
                                subtotalMinor == null) ||
                            (tax.text.trim().isNotEmpty && taxMinor == null)) {
                          setDialogState(
                            () => formError =
                                'Subtotal and tax must be whole minor units.',
                          );
                          return;
                        }
                        final next = CustomerInvoiceDraft(
                          contactId: contactId,
                          number: number.text,
                          customerName: customer.text,
                          customerEmail: email.text,
                          status: status,
                          currency: currency.text,
                          subtotalMinor: subtotalMinor,
                          taxMinor: taxMinor,
                          issuedOn: issued.text,
                          dueOn: due.text,
                          paidOn: paid.text,
                          notes: notes.text,
                          externalRef: externalRef.text,
                        );
                        final problem = next.validate();
                        if (problem != null) {
                          setDialogState(() => formError = problem);
                          return;
                        }
                        setDialogState(() {
                          saving = true;
                          formError = null;
                        });
                        final repo = ref.read(migrationRepositoryProvider);
                        final result = existing == null
                            ? await repo.createInvoice(next.toInputJson())
                            : await repo.updateInvoice(
                                existing.id,
                                next.toInputJson(),
                              );
                        if (!dialogContext.mounted) return;
                        final failure = result.failureOrNull;
                        if (failure != null) {
                          setDialogState(() {
                            saving = false;
                            formError = failure.message;
                          });
                          return;
                        }
                        Navigator.pop(dialogContext, true);
                      },
                child: Text(saving ? 'Saving…' : 'Save'),
              ),
            ],
          );
        },
      ),
    );
    if (saved != true || !mounted) return;
    // Refresh only after the server confirmed the write.
    await _load();
  }

  Future<void> _addContact() async {
    final name = TextEditingController();
    final company = TextEditingController();
    final email = TextEditingController();
    final phone = TextEditingController();
    var kind = 'customer';
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: const Text('Add contact'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'customer', label: Text('Customer')),
                    ButtonSegment(value: 'supplier', label: Text('Supplier')),
                    ButtonSegment(value: 'contact', label: Text('Contact')),
                  ],
                  selected: {kind},
                  onSelectionChanged: (s) =>
                      setDialogState(() => kind = s.first),
                ),
                const SizedBox(height: 12),
                WorkspaceField(controller: name, label: 'Name'),
                const SizedBox(height: 12),
                WorkspaceField(controller: company, label: 'Company'),
                const SizedBox(height: 12),
                WorkspaceField(
                  controller: email,
                  label: 'Email',
                  keyboardType: TextInputType.emailAddress,
                ),
                const SizedBox(height: 12),
                WorkspaceField(
                  controller: phone,
                  label: 'Phone',
                  keyboardType: TextInputType.phone,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    if (saved != true || !mounted) return;
    if (name.text.trim().isEmpty) {
      showSnack(context, 'Name is required.');
      return;
    }
    final result = await ref.read(migrationRepositoryProvider).createContact({
      'kind': kind,
      'name': name.text.trim(),
      if (company.text.trim().isNotEmpty) 'company': company.text.trim(),
      if (email.text.trim().isNotEmpty) 'email': email.text.trim(),
      if (phone.text.trim().isNotEmpty) 'phone': phone.text.trim(),
    });
    if (!mounted) return;
    if (result.failureOrNull != null) {
      showSnack(context, result.failureOrNull!.message);
      return;
    }
    await _load();
  }
}

class _NoPermissionCard extends StatelessWidget {
  const _NoPermissionCard({required this.section, required this.permission});

  final String section;
  final String permission;

  @override
  Widget build(BuildContext context) {
    return SectionCard(
      title: section,
      child: EmptyState(
        icon: Icons.lock_outline,
        title: 'Not available for your account',
        message:
            'This section needs the $permission permission, which '
            'your session does not hold. Nothing was loaded.',
      ),
    );
  }
}
