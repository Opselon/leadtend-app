/// Pure-Dart helpers for the backend's documented JSON-object records
/// (orders, invoices, payments, ...). Typed accessors, never invented data:
/// a missing field stays null and the UI shows an honest empty state.
typedef JsonMap = Map<String, Object?>;

JsonMap asJsonMap(Object? value) {
  if (value is Map) {
    return value.map((k, v) => MapEntry(k.toString(), v));
  }
  return const {};
}

List<JsonMap> asJsonMapList(Object? value) {
  if (value is List) return value.map(asJsonMap).toList(growable: false);
  return const [];
}

extension JsonMapX on JsonMap {
  String? str(String key) {
    final v = this[key];
    return v is String && v.isNotEmpty ? v : null;
  }

  bool? boolean(String key) => this[key] is bool ? this[key] as bool : null;

  int? integer(String key) {
    final v = this[key];
    if (v is int) return v;
    if (v is num) return v.toInt();
    if (v is String) return int.tryParse(v);
    return null;
  }

  double? decimal(String key) {
    final v = this[key];
    if (v is num) return v.toDouble();
    if (v is String) return double.tryParse(v);
    return null;
  }

  DateTime? date(String key) {
    final v = str(key);
    return v == null ? null : DateTime.tryParse(v)?.toLocal();
  }

  JsonMap nested(String key) => asJsonMap(this[key]);
  List<JsonMap> nestedList(String key) => asJsonMapList(this[key]);

  List<String> stringList(String key) {
    final v = this[key];
    if (v is List) {
      return v.whereType<String>().toList(growable: false);
    }
    return const [];
  }
}

/// One backend record with typed convenience accessors over its raw fields.
final class JsonRecord {
  const JsonRecord(this.fields);
  final JsonMap fields;

  String get id => fields.str('id') ?? '';
  String? get status => fields.str('status');
  DateTime? get createdAt => fields.date('created_at');
  DateTime? get updatedAt => fields.date('updated_at');

  @override
  bool operator ==(Object other) =>
      other is JsonRecord && other.id == id && id.isNotEmpty;

  @override
  int get hashCode => id.hashCode;
}

/// Paginated list envelope `{items,total,limit,offset}`.
final class Page<T> {
  const Page({
    required this.items,
    required this.total,
    required this.limit,
    required this.offset,
  });
  final List<T> items;
  final int total;
  final int limit;
  final int offset;
  bool get hasMore => offset + items.length < total;
}
