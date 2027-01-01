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

/// Inclusive `yyyy-mm-dd` range for the marketing calendar.
typedef MarketingCalendarRange = ({String from, String to});

/// Marketing calendar events (GET /customer/ops/marketing/
/// calendar, `customer.marketing.view`) for one explicit
/// range, in server start order. Callers gate the fetch on
/// the view permission; failures surface as AsyncError.
final marketingCalendarProvider = FutureProvider.autoDispose
    .family<Page<JsonMap>, MarketingCalendarRange>((ref, range) async {
      final result = await ref
          .watch(opsRepositoryProvider)
          .marketingCalendar(from: range.from, to: range.to);
      final value = result.valueOrNull;
      if (value == null) throw result.failureOrNull!;
      return value;
    });

/// Inventory items for order/document line pickers (API).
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
