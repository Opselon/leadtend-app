import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/network/api_client.dart';

extension _ResultMap<T> on Result<T> {
  Result<R> map<R>(R Function(T value) convert) =>
      fold((value) => Ok(convert(value)), (failure) => Err(failure));
}

/// Business-operations depth endpoints (`/customer/ops/...`, ADR
/// 0045): parties, documents/payments, orders/stock, warehouses,
/// variants, marketing segments/content/attribution, CRM
/// customization, reports and lead scores. Own data only; no
/// on-device cache of financial figures.
final class OpsRepository {
  const OpsRepository(this._api);
  final ApiClient _api;

  static const _base = '/api/v1/customer/ops';

  Future<Result<List<JsonMap>>> list(
    String resource, {
    String? query,
    String? kind,
    String? status,
    int limit = 100,
  }) async {
    final result = await _api.getRaw(
      '$_base/$resource',
      query: {
        'limit': limit,
        if (query != null && query.isNotEmpty) 'q': query,
        if (kind != null) 'kind': kind,
        if (status != null) 'status': status,
      },
    );
    return result.map((raw) {
      final map = raw is Map
          ? raw.cast<String, Object?>()
          : <String, Object?>{};
      final items = map['items'];
      if (items is! List) return <JsonMap>[];
      return [
        for (final item in items)
          if (item is Map) item.cast<String, Object?>(),
      ];
    });
  }

  Future<Result<JsonMap>> create(String resource, JsonMap body) async {
    final result = await _api.postMap('$_base/$resource', body: body);
    return result.map(_unwrapItem);
  }

  Future<Result<JsonMap>> update(
    String resource,
    String id,
    JsonMap body,
  ) async {
    final result = await _api.putMap('$_base/$resource/$id', body: body);
    return result.map(_unwrapItem);
  }

  Future<Result<void>> delete(String resource, String id) =>
      _api.deleteVoid('$_base/$resource/$id');

  Future<Result<JsonMap>> get(String resource, String id) async {
    final result = await _api.getMap('$_base/$resource/$id');
    return result.map(_unwrapItem);
  }

  Future<Result<JsonMap>> postAction(String path, JsonMap body) async {
    final result = await _api.postMap('$_base/$path', body: body);
    return result.map(_unwrapItem);
  }

  Future<Result<JsonMap>> report(String path) async {
    final result = await _api.getMap('$_base/$path');
    return result.map(_unwrapItem);
  }

  JsonMap _unwrapItem(JsonMap json) {
    final item = json['item'];
    if (item is Map) return item.cast<String, Object?>();
    return json;
  }
}

final opsRepositoryProvider = Provider<OpsRepository>(
  (ref) => OpsRepository(ref.watch(apiClientProvider)),
);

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
