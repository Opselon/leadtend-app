import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/design_system/design_system.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/core/utils/format.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/customer_workspace/domain/entities/workspace.dart';
import 'package:leadtend_app/features/customer_workspace/presentation/controllers/ops_controller.dart';
import 'package:leadtend_app/features/customer_workspace/presentation/pages/ops_audit_stock_page.dart';
import 'package:leadtend_app/features/customer_workspace/presentation/widgets/workspace_widgets.dart';
import 'package:material_ui/material_ui.dart';

/// Business-operations depth pages (ADR 0045). Every figure comes
/// from the server; loading/empty/error/permission states are
/// honest, lists are virtualized, touch targets are >=48dp.

enum OpsFieldType {
  text,
  multiline,
  integer,
  money,
  percent,
  select,
  date,
  toggle,
}

class OpsField {
  const OpsField(
    this.key,
    this.label,
    this.type, {
    this.required = false,
    this.options = const [],
  });
  final String key;
  final String label;
  final OpsFieldType type;
  final bool required;
  final List<String> options;
}

class OpsResourceConfig {
  const OpsResourceConfig({
    required this.resource,
    required this.title,
    required this.subtitle,
    required this.fields,
    required this.titleKey,
    required this.viewPermission,
    required this.managePermission,
    this.subtitleKeys = const [],
    this.moneyKeys = const [],
    this.kindFilter,
  });
  final String resource;

  /// Exact backend RBAC keys for this resource (rbac_guard):
  /// list/detail need [viewPermission], create/update/delete
  /// need [managePermission]. Without the view key the page
  /// fetches nothing; view-only sessions get no write action.
  final String viewPermission;
  final String managePermission;
  final String title;
  final String subtitle;
  final List<OpsField> fields;
  final String titleKey;
  final List<String> subtitleKeys;
  final List<String> moneyKeys;
  final String? kindFilter;
}

String _display(JsonMap row, OpsResourceConfig config) {
  final parts = <String>[];
  for (final key in config.subtitleKeys) {
    final value = row[key];
    if (value == null || value == '') continue;
    parts.add(Fmt.humanize(value.toString()));
  }
  for (final key in config.moneyKeys) {
    final minor = row.integer(key);
    if (minor != null) {
      parts.add(Fmt.moneyMinor(minor, currency: row.str('currency')));
    }
  }
  return parts.join(' · ');
}

/// Generic list + create/edit/delete page for one ops resource.
class OpsResourcePage extends ConsumerStatefulWidget {
  const OpsResourcePage({
    super.key,
    required this.config,
    this.embedded = false,
  });
  final OpsResourceConfig config;
  final bool embedded;

  @override
  ConsumerState<OpsResourcePage> createState() => _OpsResourcePageState();
}

class _OpsResourcePageState extends ConsumerState<OpsResourcePage> {
  String _query = '';

  OpsFilter get _filter => (
    resource: widget.config.resource,
    query: _query.trim(),
    kind: widget.config.kindFilter,
  );

  void _refresh() => ref.invalidate(opsListProvider);

  /// Fresh single-record detail (GET /customer/ops/{resource}/
  /// {id}); editing starts from that fresh record, never from
  /// the possibly stale list row.
  Future<void> _openDetail(JsonMap row, {required bool canManage}) async {
    final fresh = await showDialog<JsonMap>(
      context: context,
      builder: (_) => _OpsRecordDetailDialog(
        config: widget.config,
        id: row.str('id') ?? '',
        canManage: canManage,
      ),
    );
    if (fresh != null && mounted) await _openEditor(fresh);
  }

  /// Menu Edit also starts from a fresh single-record fetch,
  /// never the cached list row: saving a stale row could
  /// overwrite newer server values or clear omitted fields.
  /// A failed fetch shows the server message verbatim and
  /// opens nothing.
  Future<void> _openEditorFresh(JsonMap row) async {
    final result = await ref
        .read(opsRepositoryProvider)
        .recordDetail(widget.config.resource, row.str('id') ?? '');
    if (!mounted) return;
    final failure = result.failureOrNull;
    if (failure != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(failure.message)));
      return;
    }
    await _openEditor(result.valueOrNull);
  }

  Future<void> _openEditor(JsonMap? existing) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) =>
          _OpsEditorDialog(config: widget.config, existing: existing),
    );
    if (saved == true) _refresh();
  }

  Future<void> _delete(JsonMap row) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete this record?'),
        content: Text(
          '"${row.str(widget.config.titleKey) ?? 'Record'}" will be removed. '
          'Records referenced by documents or orders cannot be deleted.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final result = await ref
        .read(opsRepositoryProvider)
        .delete(widget.config.resource, row.str('id') ?? '');
    if (!mounted) return;
    final failure = result.failureOrNull;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(failure?.message ?? 'Deleted')));
    if (failure == null) _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final config = widget.config;
    final caps = ref.watch(capabilitiesProvider);
    if (!caps.has(config.viewPermission)) {
      return Padding(
        padding: const EdgeInsets.all(20),
        child: EmptyState(
          icon: Icons.lock_outline,
          title: 'Not available for your account',
          message:
              '${config.title} needs the ${config.viewPermission} '
              'permission, which your session does not hold. '
              'Nothing was loaded.',
        ),
      );
    }
    final canManage = caps.has(config.managePermission);
    final rows = ref.watch(opsListProvider(_filter));
    final body = RefreshIndicator(
      onRefresh: () async => _refresh(),
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          if (!widget.embedded)
            SliverToBoxAdapter(
              child: PageHeader(title: config.title, subtitle: config.subtitle),
            ),
          SliverToBoxAdapter(
            child: PageBody(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
                child: SearchField(
                  hint: 'Search ${config.title.toLowerCase()}…',
                  onChanged: (value) => setState(() => _query = value),
                ),
              ),
            ),
          ),
          rows.when(
            loading: () => const SliverToBoxAdapter(
              child: PageBody(
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: 20),
                  child: SkeletonList(rows: 4, shrinkWrap: true),
                ),
              ),
            ),
            error: (error, _) => SliverToBoxAdapter(
              child: PageBody(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: WorkspaceUnavailable(
                    section: config.title,
                    failure: asFailure(
                      error,
                      'Could not load ${config.title}.',
                    ),
                    onRetry: _refresh,
                  ),
                ),
              ),
            ),
            data: (items) {
              if (items.isEmpty) {
                return SliverToBoxAdapter(
                  child: PageBody(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: EmptyState(
                        icon: Icons.inbox_outlined,
                        title: 'No ${config.title.toLowerCase()} yet',
                        message:
                            'Add your first record — it is stored in '
                            'your own books on the LeadTend server.',
                        action: canManage
                            ? FilledButton.icon(
                                onPressed: () => _openEditor(null),
                                icon: const Icon(Icons.add),
                                label: const Text('Add'),
                              )
                            : null,
                      ),
                    ),
                  ),
                );
              }
              return SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 96),
                sliver: SliverList.builder(
                  itemCount: items.length,
                  itemBuilder: (context, index) {
                    final row = items[index];
                    final subtitle = _display(row, config);
                    return Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      child: ListTile(
                        minTileHeight: 56,
                        title: Text(
                          row.str(config.titleKey) ?? 'Record',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        subtitle: subtitle.isEmpty
                            ? null
                            : Text(
                                subtitle,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                        trailing: PopupMenuButton<String>(
                          tooltip:
                              'Actions for '
                              '${row.str(config.titleKey) ?? 'record'}',
                          iconSize: 24,
                          onSelected: (action) {
                            if (action == 'details') {
                              _openDetail(row, canManage: canManage);
                            }
                            if (action == 'edit') _openEditorFresh(row);
                            if (action == 'delete') _delete(row);
                          },
                          itemBuilder: (_) => [
                            const PopupMenuItem(
                              value: 'details',
                              child: Text('View details'),
                            ),
                            if (canManage) ...[
                              const PopupMenuItem(
                                value: 'edit',
                                child: Text('Edit'),
                              ),
                              const PopupMenuItem(
                                value: 'delete',
                                child: Text('Delete'),
                              ),
                            ],
                          ],
                        ),
                        onTap: () => _openDetail(row, canManage: canManage),
                      ),
                    );
                  },
                ),
              );
            },
          ),
        ],
      ),
    );
    if (widget.embedded) return body;
    return Scaffold(
      floatingActionButton: canManage
          ? FloatingActionButton.extended(
              onPressed: () => _openEditor(null),
              icon: const Icon(Icons.add),
              label: const Text('Add'),
            )
          : null,
      body: body,
    );
  }
}

/// Read-only fresh detail for one ops record. Depends on
/// OpsRepository.recordDetail (GET /customer/ops/{resource}/
/// {id}, view permission per resource) and the resource field
/// definitions for labels/formatting. Pops with the fresh
/// record when the user chooses Edit (manage sessions only),
/// so the editor never starts from a stale list row. Server
/// failures render verbatim; nothing is cached on device.
class _OpsRecordDetailDialog extends ConsumerStatefulWidget {
  const _OpsRecordDetailDialog({
    required this.config,
    required this.id,
    required this.canManage,
  });
  final OpsResourceConfig config;
  final String id;
  final bool canManage;

  @override
  ConsumerState<_OpsRecordDetailDialog> createState() =>
      _OpsRecordDetailDialogState();
}

class _OpsRecordDetailDialogState
    extends ConsumerState<_OpsRecordDetailDialog> {
  JsonMap? _record;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final result = await ref
        .read(opsRepositoryProvider)
        .recordDetail(widget.config.resource, widget.id);
    if (!mounted) return;
    setState(() {
      _loading = false;
      _record = result.valueOrNull;
      _error = result.failureOrNull?.message;
    });
  }

  String _value(JsonMap record, OpsField field) {
    final raw = record[field.key];
    if (raw == null || raw == '') return 'Not set';
    return switch (field.type) {
      OpsFieldType.money => Fmt.moneyMinor(
        record.integer(field.key),
        currency: record.str('currency'),
      ),
      OpsFieldType.percent =>
        raw is num
            ? '${(raw / 100).toStringAsFixed(raw % 100 == 0 ? 0 : 2)}%'
            : raw.toString(),
      OpsFieldType.toggle => raw == true ? 'Yes' : 'No',
      OpsFieldType.select => Fmt.humanize(raw.toString()),
      _ => raw.toString(),
    };
  }

  @override
  Widget build(BuildContext context) {
    final config = widget.config;
    final record = _record;
    return AlertDialog(
      title: Text(
        record?.str(config.titleKey) ?? '${config.title} record',
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
      content: SizedBox(
        width: 440,
        child: _loading
            ? const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: Center(child: CircularProgressIndicator()),
              )
            : _error != null
            ? Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton(onPressed: _load, child: const Text('Retry')),
                ],
              )
            : SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final field in config.fields)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              field.label,
                              style: Theme.of(context).textTheme.labelMedium,
                            ),
                            const SizedBox(height: 2),
                            Text(_value(record!, field)),
                          ],
                        ),
                      ),
                    if (record!.date('created_at') != null)
                      Text(
                        'Created ${Fmt.dateTime(record.date('created_at'))}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    if (record.date('updated_at') != null)
                      Text(
                        'Updated ${Fmt.dateTime(record.date('updated_at'))}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                  ],
                ),
              ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
        if (widget.canManage && record != null)
          FilledButton(
            onPressed: () => Navigator.pop(context, record),
            child: const Text('Edit'),
          ),
      ],
    );
  }
}

class _OpsEditorDialog extends ConsumerStatefulWidget {
  const _OpsEditorDialog({required this.config, this.existing});
  final OpsResourceConfig config;
  final JsonMap? existing;

  @override
  ConsumerState<_OpsEditorDialog> createState() => _OpsEditorDialogState();
}

class _OpsEditorDialogState extends ConsumerState<_OpsEditorDialog> {
  final _formKey = GlobalKey<FormState>();
  final Map<String, TextEditingController> _controllers = {};
  final Map<String, String?> _selects = {};
  final Map<String, bool> _toggles = {};
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    for (final field in widget.config.fields) {
      final value = widget.existing?[field.key];
      switch (field.type) {
        case OpsFieldType.select:
          _selects[field.key] =
              value?.toString() ??
              (field.options.isNotEmpty ? field.options.first : null);
        case OpsFieldType.toggle:
          _toggles[field.key] = value == true;
        case OpsFieldType.money:
          _controllers[field.key] = TextEditingController(
            text: minorToInput(value is num ? value.toInt() : null),
          );
        case OpsFieldType.percent:
          _controllers[field.key] = TextEditingController(
            text: value is num ? (value / 100).toString() : '',
          );
        default:
          _controllers[field.key] = TextEditingController(
            text: value?.toString() ?? '',
          );
      }
    }
  }

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  JsonMap _body() {
    final body = <String, Object?>{};
    for (final field in widget.config.fields) {
      switch (field.type) {
        case OpsFieldType.select:
          if (_selects[field.key] != null) {
            body[field.key] = _selects[field.key];
          }
        case OpsFieldType.toggle:
          body[field.key] = _toggles[field.key] ?? false;
        case OpsFieldType.money:
          final text = _controllers[field.key]!.text.trim();
          if (text.isNotEmpty) body[field.key] = parseMoneyToMinor(text);
        case OpsFieldType.percent:
          final text = _controllers[field.key]!.text.trim();
          if (text.isNotEmpty) {
            body[field.key] = ((double.tryParse(text) ?? 0) * 100).round();
          }
        case OpsFieldType.integer:
          final text = _controllers[field.key]!.text.trim();
          if (text.isNotEmpty) body[field.key] = int.tryParse(text);
        default:
          final text = _controllers[field.key]!.text.trim();
          if (text.isNotEmpty) {
            body[field.key] = text;
          } else if (widget.existing != null && !field.required) {
            body[field.key] = null;
          }
      }
    }
    return body;
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    final repo = ref.read(opsRepositoryProvider);
    final id = widget.existing?.str('id');
    final result = id == null
        ? await repo.create(widget.config.resource, _body())
        : await repo.update(widget.config.resource, id, _body());
    if (!mounted) return;
    final failure = result.failureOrNull;
    if (failure == null) {
      Navigator.pop(context, true);
    } else {
      setState(() {
        _saving = false;
        _error = failure.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        widget.existing == null
            ? 'Add ${widget.config.title.toLowerCase()}'
            : 'Edit record',
      ),
      content: SizedBox(
        width: 440,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final field in widget.config.fields) ...[
                  if (field.type == OpsFieldType.select)
                    DropdownButtonFormField<String>(
                      isExpanded: true,
                      initialValue: _selects[field.key],
                      decoration: InputDecoration(labelText: field.label),
                      items: [
                        for (final option in field.options)
                          DropdownMenuItem(
                            value: option,
                            child: Text(Fmt.humanize(option)),
                          ),
                      ],
                      onChanged: (value) =>
                          setState(() => _selects[field.key] = value),
                    )
                  else if (field.type == OpsFieldType.toggle)
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(field.label),
                      value: _toggles[field.key] ?? false,
                      onChanged: (value) =>
                          setState(() => _toggles[field.key] = value),
                    )
                  else
                    WorkspaceField(
                      controller: _controllers[field.key]!,
                      label: field.label,
                      maxLines: field.type == OpsFieldType.multiline ? 3 : 1,
                      keyboardType: switch (field.type) {
                        OpsFieldType.integer => TextInputType.number,
                        OpsFieldType.money || OpsFieldType.percent =>
                          const TextInputType.numberWithOptions(decimal: true),
                        _ => TextInputType.text,
                      },
                      validator: (value) {
                        if (field.required &&
                            (value == null || value.trim().isEmpty)) {
                          return '${field.label} is required';
                        }
                        if (field.type == OpsFieldType.money &&
                            value != null &&
                            value.trim().isNotEmpty &&
                            parseMoneyToMinor(value) == null) {
                          return 'Enter an amount like 1250.75';
                        }
                        if (field.type == OpsFieldType.percent &&
                            value != null &&
                            value.trim().isNotEmpty &&
                            (double.tryParse(value.trim()) == null ||
                                double.parse(value.trim()) < 0 ||
                                double.parse(value.trim()) > 100)) {
                          return 'Enter a percentage between 0 and 100';
                        }
                        if (field.type == OpsFieldType.integer &&
                            value != null &&
                            value.trim().isNotEmpty &&
                            int.tryParse(value.trim()) == null) {
                          return 'Enter a whole number';
                        }
                        return null;
                      },
                    ),
                  const SizedBox(height: 12),
                ],
                if (_error != null)
                  Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _saving ? null : _save,
          child: Text(_saving ? 'Saving…' : 'Save'),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------------
// Resource configurations
// ---------------------------------------------------------------------

const partiesConfig = OpsResourceConfig(
  resource: 'parties',
  title: 'Customers & suppliers',
  subtitle: 'Your own contacts, balances and pipeline stages',
  titleKey: 'name',
  subtitleKeys: ['kind', 'company', 'email', 'stage'],
  viewPermission: Perm.customerCrmView,
  managePermission: Perm.customerCrmManage,
  fields: [
    OpsField(
      'kind',
      'Type',
      OpsFieldType.select,
      required: true,
      options: ['customer', 'supplier', 'both', 'lead'],
    ),
    OpsField('name', 'Name', OpsFieldType.text, required: true),
    OpsField('company', 'Company', OpsFieldType.text),
    OpsField('email', 'Email', OpsFieldType.text),
    OpsField('phone', 'Phone', OpsFieldType.text),
    OpsField('stage', 'Pipeline stage', OpsFieldType.text),
    OpsField('engagement_score', 'Engagement (0-100)', OpsFieldType.integer),
    OpsField('notes', 'Notes', OpsFieldType.multiline),
  ],
);

const taxRatesConfig = OpsResourceConfig(
  resource: 'tax-rates',
  title: 'Tax rates',
  subtitle: 'Rates applied per document line',
  titleKey: 'name',
  subtitleKeys: ['country'],
  viewPermission: Perm.customerAccountingView,
  managePermission: Perm.customerAccountingManage,
  fields: [
    OpsField('name', 'Name', OpsFieldType.text, required: true),
    OpsField('rate_bps', 'Rate %', OpsFieldType.percent, required: true),
    OpsField('country', 'Country', OpsFieldType.text),
    OpsField('is_default', 'Default rate', OpsFieldType.toggle),
  ],
);

const warehousesConfig = OpsResourceConfig(
  resource: 'warehouses',
  title: 'Warehouses',
  subtitle: 'Stock locations for multi-warehouse inventory',
  titleKey: 'name',
  subtitleKeys: ['code', 'address'],
  viewPermission: Perm.customerInventoryView,
  managePermission: Perm.customerInventoryManage,
  fields: [
    OpsField('name', 'Name', OpsFieldType.text, required: true),
    OpsField('code', 'Code', OpsFieldType.text),
    OpsField('address', 'Address', OpsFieldType.text),
    OpsField('is_default', 'Default warehouse', OpsFieldType.toggle),
  ],
);

const variantsConfig = OpsResourceConfig(
  resource: 'variants',
  title: 'Item variants',
  subtitle: 'SKU variants with their own cost and sale price',
  titleKey: 'name',
  subtitleKeys: ['sku'],
  moneyKeys: ['sale_price_minor'],
  viewPermission: Perm.customerInventoryView,
  managePermission: Perm.customerInventoryManage,
  fields: [
    OpsField('item_id', 'Item ID', OpsFieldType.text, required: true),
    OpsField('sku', 'SKU', OpsFieldType.text, required: true),
    OpsField('name', 'Variant name', OpsFieldType.text, required: true),
    OpsField('unit_cost_minor', 'Unit cost', OpsFieldType.money),
    OpsField('sale_price_minor', 'Sale price', OpsFieldType.money),
    OpsField('currency', 'Currency', OpsFieldType.text),
  ],
);

const segmentsConfig = OpsResourceConfig(
  resource: 'segments',
  title: 'Segments',
  subtitle: 'Audience segments for campaigns',
  titleKey: 'name',
  subtitleKeys: ['description'],
  viewPermission: Perm.customerMarketingView,
  managePermission: Perm.customerMarketingManage,
  fields: [
    OpsField('name', 'Name', OpsFieldType.text, required: true),
    OpsField('description', 'Description', OpsFieldType.multiline),
  ],
);

const contentConfig = OpsResourceConfig(
  resource: 'content',
  title: 'Content calendar',
  subtitle: 'Scheduled marketing content',
  titleKey: 'title',
  subtitleKeys: ['channel', 'status', 'scheduled_at'],
  viewPermission: Perm.customerMarketingView,
  managePermission: Perm.customerMarketingManage,
  fields: [
    OpsField('title', 'Title', OpsFieldType.text, required: true),
    OpsField('channel', 'Channel', OpsFieldType.text, required: true),
    OpsField(
      'status',
      'Status',
      OpsFieldType.select,
      options: ['draft', 'scheduled', 'published', 'cancelled'],
    ),
    OpsField('scheduled_at', 'Scheduled at (ISO 8601)', OpsFieldType.text),
    OpsField('body', 'Body', OpsFieldType.multiline),
  ],
);

const attributionsConfig = OpsResourceConfig(
  resource: 'attributions',
  title: 'Attribution',
  subtitle: 'Source/medium conversions and revenue',
  titleKey: 'source',
  subtitleKeys: ['medium', 'utm_campaign', 'conversions_count'],
  moneyKeys: ['revenue_minor'],
  viewPermission: Perm.customerMarketingView,
  managePermission: Perm.customerMarketingManage,
  fields: [
    OpsField('source', 'Source', OpsFieldType.text, required: true),
    OpsField('medium', 'Medium', OpsFieldType.text),
    OpsField('utm_campaign', 'UTM campaign', OpsFieldType.text),
    OpsField('conversions_count', 'Conversions', OpsFieldType.integer),
    OpsField('revenue_minor', 'Revenue', OpsFieldType.money),
    OpsField('spent_minor', 'Spent', OpsFieldType.money),
    OpsField('currency', 'Currency', OpsFieldType.text),
    OpsField('occurred_on', 'Date (YYYY-MM-DD)', OpsFieldType.date),
  ],
);

const customFieldsConfig = OpsResourceConfig(
  resource: 'custom-fields',
  title: 'Custom fields',
  subtitle: 'Your own fields on parties, documents, items, campaigns',
  titleKey: 'label',
  subtitleKeys: ['entity', 'field_key', 'field_type'],
  viewPermission: Perm.customerCrmView,
  managePermission: Perm.customerCrmManage,
  fields: [
    OpsField(
      'entity',
      'Entity',
      OpsFieldType.select,
      required: true,
      options: ['party', 'document', 'item', 'campaign'],
    ),
    OpsField(
      'field_key',
      'Field key (snake_case)',
      OpsFieldType.text,
      required: true,
    ),
    OpsField('label', 'Label', OpsFieldType.text, required: true),
    OpsField(
      'field_type',
      'Type',
      OpsFieldType.select,
      required: true,
      options: ['text', 'number', 'boolean', 'date', 'select'],
    ),
    OpsField('required', 'Required', OpsFieldType.toggle),
    OpsField('sort_order', 'Sort order', OpsFieldType.integer),
  ],
);

const pipelineStagesConfig = OpsResourceConfig(
  resource: 'pipeline-stages',
  title: 'Pipeline stages',
  subtitle: 'Custom stages for your customer CRM',
  titleKey: 'name',
  subtitleKeys: ['probability_percent'],
  viewPermission: Perm.customerCrmView,
  managePermission: Perm.customerCrmManage,
  fields: [
    OpsField('name', 'Stage name', OpsFieldType.text, required: true),
    OpsField('sort_order', 'Sort order', OpsFieldType.integer),
    OpsField('probability_percent', 'Win probability %', OpsFieldType.integer),
    OpsField('is_won', 'Won stage', OpsFieldType.toggle),
    OpsField('is_lost', 'Lost stage', OpsFieldType.toggle),
  ],
);

const tagsConfig = OpsResourceConfig(
  resource: 'tags',
  title: 'Tags',
  subtitle: 'Labels for parties and records',
  titleKey: 'name',
  subtitleKeys: ['color'],
  viewPermission: Perm.customerCrmView,
  managePermission: Perm.customerCrmManage,
  fields: [
    OpsField('name', 'Tag name', OpsFieldType.text, required: true),
    OpsField('color', 'Color (#RRGGBB)', OpsFieldType.text),
  ],
);

const tasksConfig = OpsResourceConfig(
  resource: 'tasks',
  title: 'Tasks & reminders',
  subtitle: 'Follow-ups with due dates and reminders',
  titleKey: 'title',
  subtitleKeys: ['status', 'priority', 'due_at'],
  viewPermission: Perm.customerCrmView,
  managePermission: Perm.customerCrmManage,
  fields: [
    OpsField('title', 'Title', OpsFieldType.text, required: true),
    OpsField('description', 'Description', OpsFieldType.multiline),
    OpsField(
      'status',
      'Status',
      OpsFieldType.select,
      options: ['open', 'in_progress', 'done', 'cancelled'],
    ),
    OpsField(
      'priority',
      'Priority',
      OpsFieldType.select,
      options: ['low', 'normal', 'high', 'urgent'],
    ),
    OpsField('due_at', 'Due at (ISO 8601)', OpsFieldType.text),
    OpsField('remind_at', 'Remind at (ISO 8601)', OpsFieldType.text),
  ],
);

const notesConfig = OpsResourceConfig(
  resource: 'notes',
  title: 'Notes & attachments',
  subtitle: 'Notes with optional attachment links',
  titleKey: 'title',
  subtitleKeys: ['body', 'attachment_name'],
  viewPermission: Perm.customerCrmView,
  managePermission: Perm.customerCrmManage,
  fields: [
    OpsField('title', 'Title', OpsFieldType.text),
    OpsField('body', 'Note', OpsFieldType.multiline, required: true),
    OpsField('attachment_url', 'Attachment URL', OpsFieldType.text),
    OpsField('attachment_name', 'Attachment name', OpsFieldType.text),
  ],
);

/// Tabbed CRM customization: parties, tasks, notes, custom fields,
/// pipeline stages, tags.
class CrmCustomizationPage extends StatelessWidget {
  const CrmCustomizationPage({super.key});

  @override
  Widget build(BuildContext context) {
    const tabs = [
      ('Parties', partiesConfig),
      ('Tasks', tasksConfig),
      ('Notes', notesConfig),
      ('Fields', customFieldsConfig),
      ('Stages', pipelineStagesConfig),
      ('Tags', tagsConfig),
    ];
    //: append-only audit trail (customer.crm.view).
    return DefaultTabController(
      length: tabs.length + 1,
      child: Scaffold(
        body: Column(
          children: [
            const PageHeader(
              title: 'CRM',
              subtitle: 'Parties, tasks, notes and customization',
            ),
            TabBar(
              isScrollable: true,
              tabs: [
                for (final (label, _) in tabs) Tab(text: label),
                const Tab(text: 'Audit trail'),
              ],
            ),
            Expanded(
              child: TabBarView(
                children: [
                  for (final (_, config) in tabs)
                    OpsResourcePage(config: config, embedded: true),
                  const OpsAuditTrailTab(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Tabbed marketing depth: segments, content, attribution.
class MarketingDepthPage extends StatelessWidget {
  const MarketingDepthPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const DefaultTabController(
      length: 4,
      child: Scaffold(
        body: Column(
          children: [
            PageHeader(
              title: 'Marketing depth',
              subtitle: 'Segments, content, attribution and calendar',
            ),
            TabBar(
              isScrollable: true,
              tabs: [
                Tab(text: 'Segments'),
                Tab(text: 'Content'),
                Tab(text: 'Attribution'),
                Tab(text: 'Calendar'),
              ],
            ),
            Expanded(
              child: TabBarView(
                children: [
                  OpsResourcePage(config: segmentsConfig, embedded: true),
                  OpsResourcePage(config: contentConfig, embedded: true),
                  OpsResourcePage(config: attributionsConfig, embedded: true),
                  _MarketingCalendarTab(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Marketing calendar (GET /customer/ops/marketing/calendar,
/// `customer.marketing.view`): campaigns and scheduled
/// content overlapping an explicit range around today, in
/// server start order. Without the view permission nothing
/// is fetched, matching the audit/stock tabs.
class _MarketingCalendarTab extends ConsumerWidget {
  const _MarketingCalendarTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final caps = ref.watch(capabilitiesProvider);
    if (!caps.has(Perm.customerMarketingView)) {
      return const Padding(
        padding: EdgeInsets.all(20),
        child: EmptyState(
          icon: Icons.lock_outline,
          title: 'Not available for your account',
          message:
              'The marketing calendar needs the '
              'customer.marketing.view permission, which your '
              'session does not hold. Nothing was loaded.',
        ),
      );
    }
    final today = DateTime.now();
    final from = today.subtract(const Duration(days: 30));
    final to = today.add(const Duration(days: 90));
    final range = (from: wireDate(from), to: wireDate(to));
    final events = ref.watch(marketingCalendarProvider(range));
    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(marketingCalendarProvider),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 96),
        children: [
          Text(
            'Campaigns and scheduled content from '
            '${Fmt.date(from)} to ${Fmt.date(to)}.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 12),
          events.when(
            loading: () => const SkeletonList(rows: 4, shrinkWrap: true),
            error: (error, _) => WorkspaceUnavailable(
              section: 'Marketing calendar',
              failure: asFailure(error, 'Could not load the calendar.'),
              onRetry: () => ref.invalidate(marketingCalendarProvider),
            ),
            data: (page) {
              if (page.items.isEmpty) {
                return const EmptyState(
                  icon: Icons.calendar_month_outlined,
                  title: 'No marketing events in this range',
                  message:
                      'Campaigns with start dates and scheduled '
                      'content will appear here.',
                );
              }
              return Column(
                children: [
                  for (final event in page.items)
                    Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      child: ListTile(
                        minTileHeight: 64,
                        leading: Icon(
                          event.str('event_kind') == 'content'
                              ? Icons.article_outlined
                              : Icons.campaign_outlined,
                        ),
                        title: Text(event.str('title') ?? 'Untitled'),
                        subtitle: Text(
                          [
                            Fmt.humanize(event.str('event_kind')),
                            if (event.str('channel') != null)
                              Fmt.humanize(event.str('channel')),
                            if (event.str('status') != null)
                              Fmt.humanize(event.str('status')),
                            if (event.date('starts_at') != null)
                              Fmt.dateTime(event.date('starts_at')),
                            if (event.date('ends_at') != null &&
                                event.date('ends_at') !=
                                    event.date('starts_at'))
                              'until ${Fmt.dateTime(event.date('ends_at'))}',
                          ].join(' · '),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

/// Tabbed inventory depth: warehouses, variants, stock levels
/// and warehouse stock adjustments.
class InventoryDepthPage extends ConsumerWidget {
  const InventoryDepthPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return const DefaultTabController(
      length: 4,
      child: Scaffold(
        body: Column(
          children: [
            PageHeader(
              title: 'Warehouses & variants',
              subtitle: 'Multi-warehouse stock and SKU variants',
            ),
            TabBar(
              isScrollable: true,
              tabs: [
                Tab(text: 'Warehouses'),
                Tab(text: 'Variants'),
                Tab(text: 'Stock levels'),
                Tab(text: 'Adjust stock'),
              ],
            ),
            Expanded(
              child: TabBarView(
                children: [
                  OpsResourcePage(config: warehousesConfig, embedded: true),
                  OpsResourcePage(config: variantsConfig, embedded: true),
                  _StockLevelsTab(),
                  StockAdjustmentTab(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StockLevelsTab extends ConsumerWidget {
  const _StockLevelsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final levels = ref.watch(
      opsListProvider((resource: 'stock-levels', query: '', kind: null)),
    );
    return levels.when(
      loading: () => const Padding(
        padding: EdgeInsets.all(20),
        child: SkeletonList(rows: 4, shrinkWrap: true),
      ),
      error: (error, _) => Padding(
        padding: const EdgeInsets.all(20),
        child: WorkspaceUnavailable(
          section: 'Stock levels',
          failure: asFailure(error, 'Could not load stock levels.'),
          onRetry: () => ref.invalidate(opsListProvider),
        ),
      ),
      data: (items) {
        if (items.isEmpty) {
          return const Padding(
            padding: EdgeInsets.all(20),
            child: EmptyState(
              icon: Icons.warehouse_outlined,
              title: 'No warehouse stock yet',
              message:
                  'Receive a purchase order or record a stock '
                  'adjustment to populate warehouse levels.',
            ),
          );
        }
        return ListView.builder(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 96),
          itemCount: items.length,
          itemBuilder: (context, index) {
            final row = items[index];
            return Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: ListTile(
                minTileHeight: 56,
                title: Text(row.str('item_name') ?? 'Item'),
                subtitle: Text(
                  '${row.str('warehouse_name') ?? ''} · '
                  '${row.decimal('quantity') ?? 0} ${row.str('unit') ?? ''} · '
                  '${Fmt.moneyMinor(row.integer('value_minor'), currency: row.str('currency'))}',
                ),
              ),
            );
          },
        );
      },
    );
  }
}
