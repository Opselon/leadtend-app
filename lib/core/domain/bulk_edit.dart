import 'package:leadtend_app/core/domain/json_record.dart';

/// Outcome of one atomic bulk edit (`POST /leads/bulk-update`,
/// `POST /accounts/bulk-update`, wave 67). `applied` is false on
/// a dry run or when any item failed validation — in both cases
/// the server wrote nothing. Per-item messages are shown
/// verbatim; nothing here is invented client-side.
final class BulkEditOutcome {
  const BulkEditOutcome(this.fields);
  final JsonMap fields;

  bool get applied => fields.boolean('applied') ?? false;
  bool get dryRun => fields.boolean('dry_run') ?? false;
  int get updated => fields.integer('updated') ?? 0;
  List<BulkEditItem> get results => fields
      .nestedList('results')
      .map(BulkEditItem.new)
      .toList(growable: false);

  /// Items the server refused, with its verbatim message.
  List<BulkEditItem> get errors =>
      results.where((item) => item.status == 'error').toList(growable: false);
}

final class BulkEditItem {
  const BulkEditItem(this.fields);
  final JsonMap fields;

  String get id => fields.str('id') ?? '';

  /// `updated` | `would_update` | `error` (server vocabulary).
  String get status => fields.str('status') ?? '';
  String? get message => fields.str('message');
}
