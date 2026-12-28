import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/domain/json_record.dart';

/// Read providers for business-operations depth (ADR 0045).
/// Failures surface as AsyncError; pages render honest
/// loading/empty/error/permission states, never fake data.

typedef OpsFilter = ({String resource, String query, String? kind});

final opsListProvider = FutureProvider.autoDispose
    .family<List<JsonMap>, OpsFilter>((ref, filter) async {
      final result = await ref
          .watch(opsRepositoryProvider)
          .list(filter.resource, query: filter.query, kind: filter.kind);
      final value = result.valueOrNull;
      if (value == null) throw result.failureOrNull!;
      return value;
    });

final opsReportProvider = FutureProvider.autoDispose.family<JsonMap, String>((
  ref,
  path,
) async {
  final result = await ref.watch(opsRepositoryProvider).report(path);
  final value = result.valueOrNull;
  if (value == null) throw result.failureOrNull!;
  return value;
});

/// Inventory items for order/document line pickers (wave-19 API).
final opsItemsProvider = FutureProvider.autoDispose<List<JsonMap>>((ref) async {
  final api = ref.watch(apiClientProvider);
  final result = await api.getRaw(
    '/api/v1/customer/inventory/items',
    query: {'limit': 100},
  );
  final raw = result.valueOrNull;
  if (raw == null) throw result.failureOrNull!;
  final map = raw is Map ? raw.cast<String, Object?>() : <String, Object?>{};
  final items = map['items'];
  if (items is! List) return const [];
  return [
    for (final item in items)
      if (item is Map) item.cast<String, Object?>(),
  ];
});
