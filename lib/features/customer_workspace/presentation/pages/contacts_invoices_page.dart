import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/design_system.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/customer_workspace/domain/entities/migration_models.dart';
import 'package:leadtend_app/features/customer_workspace/presentation/widgets/workspace_widgets.dart';
import 'package:material_ui/material_ui.dart';

/// Own contacts/customers/suppliers and sales invoices (ADR
/// 0051). Receivables summary is server-computed per currency;
/// collection rate renders "—" when nothing is collectable yet
/// (unavailable is not zero).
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
  Object? _loadError;
  List<JsonMap> _contacts = const [];
  List<JsonMap> _invoices = const [];
  List<JsonMap> _summaries = const [];
  String? _kindFilter;
  String? _statusFilter;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final repo = ref.read(migrationRepositoryProvider);
    final contacts = await repo.contacts(kind: _kindFilter);
    final invoices = await repo.invoices(status: _statusFilter);
    final summary = await repo.invoiceSummary();
    if (!mounted) return;
    setState(() {
      _loading = false;
      _loadError =
          contacts.failureOrNull ??
          invoices.failureOrNull ??
          summary.failureOrNull;
      _contacts = itemsOf(contacts.valueOrNull);
      _invoices = itemsOf(invoices.valueOrNull);
      _summaries = summary.valueOrNull?.nestedList('summaries') ?? const [];
    });
  }

  Future<void> _reload() async {
    setState(() => _loading = true);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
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
                        if (_tab == 0) _contactsCard(context),
                        if (_tab == 1) ...[
                          _summaryCard(context),
                          const SizedBox(height: 16),
                          _invoicesCard(context),
                        ],
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _contactsCard(BuildContext context) {
    return SectionCard(
      title: 'Contacts',
      subtitle: '${_contacts.length} shown',
      trailing: IconButton(
        tooltip: 'Add contact',
        onPressed: _addContact,
        icon: const Icon(Icons.add),
      ),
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
                trailing: IconButton(
                  tooltip: 'Delete contact',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => _deleteContact(contact),
                ),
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
    return SectionCard(
      title: 'Invoices',
      subtitle: '${_invoices.length} shown',
      trailing: IconButton(
        tooltip: 'Add invoice',
        onPressed: _addInvoice,
        icon: const Icon(Icons.add),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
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
            const EmptyState(
              icon: Icons.receipt_long_outlined,
              title: 'No invoices yet',
              message:
                  'Add an invoice or import your existing invoices '
                  'from a CSV or Excel file.',
            )
          else
            for (final invoice in _invoices)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.receipt_long_outlined),
                title: Text(
                  '${invoice.str('number') ?? ''} · '
                  '${invoice.str('customer_name') ?? ''}',
                ),
                subtitle: Text(
                  [
                    invoice.str('status') ?? 'draft',
                    if (invoice.str('due_on') != null)
                      'due ${invoice.str('due_on')}',
                  ].join(' · '),
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      Fmt.moneyMinor(
                        invoice.integer('total_minor'),
                        currency: invoice.str('currency') ?? 'USD',
                      ),
                    ),
                    IconButton(
                      tooltip: 'Delete invoice',
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () => _deleteInvoice(invoice),
                    ),
                  ],
                ),
              ),
        ],
      ),
    );
  }

  Future<void> _deleteContact(JsonMap contact) async {
    final id = contact.str('id');
    if (id == null) return;
    final result = await ref
        .read(migrationRepositoryProvider)
        .deleteContact(id);
    if (!mounted) return;
    if (result.failureOrNull != null) {
      showSnack(context, result.failureOrNull!.message);
      return;
    }
    await _reload();
  }

  Future<void> _deleteInvoice(JsonMap invoice) async {
    final id = invoice.str('id');
    if (id == null) return;
    final result = await ref
        .read(migrationRepositoryProvider)
        .deleteInvoice(id);
    if (!mounted) return;
    if (result.failureOrNull != null) {
      showSnack(context, result.failureOrNull!.message);
      return;
    }
    await _reload();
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
    await _reload();
  }

  Future<void> _addInvoice() async {
    final number = TextEditingController();
    final customer = TextEditingController();
    final total = TextEditingController();
    final currency = TextEditingController(text: 'USD');
    var status = 'issued';
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: const Text('Add invoice'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'draft', label: Text('Draft')),
                    ButtonSegment(value: 'issued', label: Text('Issued')),
                    ButtonSegment(value: 'paid', label: Text('Paid')),
                  ],
                  selected: {status},
                  onSelectionChanged: (s) =>
                      setDialogState(() => status = s.first),
                ),
                const SizedBox(height: 12),
                WorkspaceField(controller: number, label: 'Invoice number'),
                const SizedBox(height: 12),
                WorkspaceField(controller: customer, label: 'Customer name'),
                const SizedBox(height: 12),
                WorkspaceField(
                  controller: total,
                  label: 'Total (minor units, 1250 = 12.50)',
                  keyboardType: TextInputType.number,
                ),
                const SizedBox(height: 12),
                WorkspaceField(controller: currency, label: 'Currency'),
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
    final totalMinor = int.tryParse(total.text.trim());
    if (number.text.trim().isEmpty ||
        customer.text.trim().isEmpty ||
        totalMinor == null) {
      showSnack(
        context,
        'Number, customer and an integer total in minor units are required.',
      );
      return;
    }
    final today = DateTime.now();
    final todayIso =
        '${today.year}-${today.month.toString().padLeft(2, '0')}-'
        '${today.day.toString().padLeft(2, '0')}';
    final result = await ref.read(migrationRepositoryProvider).createInvoice({
      'number': number.text.trim(),
      'customer_name': customer.text.trim(),
      'status': status,
      'currency': currency.text.trim().toUpperCase(),
      'subtotal_minor': totalMinor,
      'issued_on': todayIso,
      if (status == 'paid') 'paid_on': todayIso,
    });
    if (!mounted) return;
    if (result.failureOrNull != null) {
      showSnack(context, result.failureOrNull!.message);
      return;
    }
    await _reload();
  }
}
