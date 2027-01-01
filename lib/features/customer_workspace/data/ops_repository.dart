import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/network/api_client.dart';
import 'package:leadtend_app/features/customer_workspace/domain/entities/ops_audit_stock.dart';

extension _ResultMap<T> on Result<T> {
  Result<R> map<R>(R Function(T value) convert) =>
      fold((value) => Ok(convert(value)), (failure) => Err(failure));
}

/// Business-operations depth endpoints (`/customer/ops/...`, ADR
/// 0045): parties, documents/payments, orders/stock, warehouses,
/// variants, marketing segments/content/attribution, CRM
/// customization, reports and lead scores. Own data only; no
/// on-device cache of financial figures.
class OpsRepository {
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
        'kind': ?kind,
        'status': ?status,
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
    final result = await _api.putMap(
      '$_base/$resource/${Uri.encodeComponent(id)}',
      body: body,
    );
    return result.map(_unwrapItem);
  }

  Future<Result<void>> delete(String resource, String id) =>
      _api.deleteVoid('$_base/$resource/${Uri.encodeComponent(id)}');

  /// GET /customer/ops/{resource}/{id}: one own record fetched
  /// fresh, so a detail view or editor never renders a stale
  /// list row. The view permission is per resource, exactly as
  /// the backend RBAC guard maps it: parties, custom-fields,
  /// pipeline-stages, tags, tasks and notes need
  /// `customer.crm.view`; tax-rates needs
  /// `customer.accounting.view`; warehouses, variants and
  /// orders need `customer.inventory.view`; segments, content
  /// and attributions need `customer.marketing.view`. Records
  /// are owner-scoped server-side; a missing or foreign id is
  /// a 404 whose message the caller renders verbatim.
  Future<Result<JsonMap>> recordDetail(String resource, String id) async {
    final result = await _api.getMap(
      '$_base/$resource/${Uri.encodeComponent(id)}',
    );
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

  /// POST /customer/ops/stock-adjustments
  /// (`customer.inventory.manage`, no step-up). The server
  /// confirms with the resulting quantity; nothing is applied
  /// locally before that confirmation.
  Future<Result<StockAdjustmentResult>> stockAdjustment(
    StockAdjustmentDraft draft,
  ) async {
    final result = await _api.postMap(
      '$_base/stock-adjustments',
      body: draft.toInputJson(),
    );
    return result.map(
      (json) => StockAdjustmentResult.fromJson(_unwrapItem(json)),
    );
  }

  /// GET /customer/ops/audit-events (`customer.crm.view`):
  /// owner-scoped append-only trail, newest first. [kind]
  /// filters `entity_kind` server-side; limit clamps to
  /// 1..100 server-side (default 50).
  Future<Result<Page<OpsAuditEvent>>> auditEvents({
    String? kind,
    int limit = 50,
    int offset = 0,
  }) async {
    final result = await _api.getRaw(
      '$_base/audit-events',
      query: {'limit': limit, 'offset': offset, 'kind': ?kind},
    );
    return result.map((raw) {
      final map = raw is Map
          ? raw.cast<String, Object?>()
          : <String, Object?>{};
      final items = map['items'];
      final events = <OpsAuditEvent>[
        if (items is List)
          for (final item in items)
            if (item is Map)
              OpsAuditEvent.fromJson(item.cast<String, Object?>()),
      ];
      return Page(
        items: events,
        total: map.integer('total') ?? events.length,
        limit: map.integer('limit') ?? limit,
        offset: map.integer('offset') ?? offset,
      );
    });
  }

  /// GET /customer/ops/documents/{id}
  /// (`customer.accounting.view`): one own document with its
  /// lines and server-computed totals, fetched fresh so the
  /// detail view never renders a stale list row.
  Future<Result<JsonMap>> documentDetail(String id) async {
    final result = await _api.getMap(
      '$_base/documents/${Uri.encodeComponent(id)}',
    );
    return result.map(_unwrapItem);
  }

  /// GET /customer/ops/documents/{id}/payments
  /// (`customer.accounting.view`): receipts/refunds recorded
  /// against the document, newest first server-side; every
  /// page is fetched so history is never truncated.
  Future<Result<Page<JsonMap>>> documentPayments(String id, {int limit = 100}) {
    return _allPages(
      limit: limit,
      fetch: (offset) async {
        final result = await _api.getRaw(
          '$_base/documents/${Uri.encodeComponent(id)}/payments',
          query: {'limit': limit, 'offset': offset},
        );
        return result.map(
          (raw) => _itemsPage(raw, limit: limit, offset: offset),
        );
      },
    );
  }

  /// DELETE /customer/ops/documents/{id}
  /// (`customer.accounting.manage`): only drafts delete; the
  /// server refuses anything else ("only draft documents can
  /// be deleted; void it instead") and that refusal is
  /// rendered verbatim by the caller.
  Future<Result<void>> deleteDocument(String id) =>
      _api.deleteVoid('$_base/documents/${Uri.encodeComponent(id)}');

  /// GET /customer/ops/marketing/calendar
  /// (`customer.marketing.view`): campaigns and scheduled
  /// content overlapping the [from]..[to] date range
  /// (`yyyy-mm-dd`), in server start order; every page is
  /// fetched so events are never truncated.
  Future<Result<Page<JsonMap>>> marketingCalendar({
    required String from,
    required String to,
    int limit = 100,
  }) {
    return _allPages(
      limit: limit,
      fetch: (offset) async {
        final result = await _api.getRaw(
          '$_base/marketing/calendar',
          query: {'from': from, 'to': to, 'limit': limit, 'offset': offset},
        );
        return result.map(
          (raw) => _itemsPage(raw, limit: limit, offset: offset),
        );
      },
    );
  }

  /// Follows `hasMore` until the server total is collected, so
  /// receipt history and calendar events are never silently
  /// truncated at the first page. Bounded to 100 pages; an
  /// empty page stops the walk instead of looping.
  Future<Result<Page<JsonMap>>> _allPages({
    required int limit,
    required Future<Result<Page<JsonMap>>> Function(int offset) fetch,
  }) async {
    final items = <JsonMap>[];
    var total = 0;
    for (var pageIndex = 0; pageIndex < 100; pageIndex++) {
      final result = await fetch(items.length);
      final page = result.valueOrNull;
      if (page == null) return Err(result.failureOrNull!);
      items.addAll(page.items);
      total = page.total;
      if (!page.hasMore || page.items.isEmpty) break;
    }
    return Ok(Page(items: items, total: total, limit: limit, offset: 0));
  }

  Page<JsonMap> _itemsPage(
    Object? raw, {
    required int limit,
    required int offset,
  }) {
    final map = raw is Map ? raw.cast<String, Object?>() : <String, Object?>{};
    final rawItems = map['items'];
    final items = <JsonMap>[
      if (rawItems is List)
        for (final item in rawItems)
          if (item is Map) item.cast<String, Object?>(),
    ];
    return Page(
      items: items,
      total: map.integer('total') ?? items.length,
      limit: map.integer('limit') ?? limit,
      offset: map.integer('offset') ?? offset,
    );
  }

  JsonMap _unwrapItem(JsonMap json) {
    final item = json['item'];
    if (item is Map) return item.cast<String, Object?>();
    return json;
  }
}
