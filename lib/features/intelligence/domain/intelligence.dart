import 'dart:convert';

/// Pure BI / market logic. No invented data: every number here is
/// either a server payload value or a user-entered estimate that the
/// UI labels as an estimate with its methodology.

/// One saved dashboard-builder view. Stored on this device only
/// until a backend saved-views contract exists (issue #58); the UI
/// says so and never claims sharing.
final class SavedView {
  const SavedView({
    required this.name,
    required this.dimension,
    required this.chart,
    required this.descending,
    required this.minCount,
    required this.showShare,
  });

  final String name;
  final String dimension;
  final String chart;
  final bool descending;
  final int minCount;
  final bool showShare;

  Map<String, Object?> toJson() => {
    'name': name,
    'dimension': dimension,
    'chart': chart,
    'descending': descending,
    'minCount': minCount,
    'showShare': showShare,
  };

  static SavedView? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final name = raw['name'];
    final dimension = raw['dimension'];
    if (name is! String || name.isEmpty) return null;
    if (dimension is! String || dimension.isEmpty) return null;
    return SavedView(
      name: name,
      dimension: dimension,
      chart: raw['chart'] is String ? raw['chart'] as String : 'bars',
      descending: raw['descending'] != false,
      minCount: raw['minCount'] is num ? (raw['minCount'] as num).toInt() : 0,
      showShare: raw['showShare'] == true,
    );
  }

  static String encodeList(List<SavedView> views) =>
      jsonEncode([for (final view in views) view.toJson()]);

  static List<SavedView> decodeList(String? raw) {
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return [for (final item in decoded) ?SavedView.fromJson(item)];
    } on FormatException {
      return const [];
    }
  }
}

/// Filter + sort funnel rows for the builder. Pure and total.
List<({String label, String raw, int count})> shapeRows(
  List<({String label, String raw, int count})> rows, {
  required bool descending,
  required int minCount,
}) {
  final filtered = [
    for (final row in rows)
      if (row.count >= minCount) row,
  ];
  filtered.sort(
    (a, b) =>
        descending ? b.count.compareTo(a.count) : a.count.compareTo(b.count),
  );
  return filtered;
}

/// CSV export of exactly the rows on screen (real server values).
String rowsToCsv(List<({String label, String raw, int count})> rows) {
  final total = rows.fold<int>(0, (sum, row) => sum + row.count);
  final buffer = StringBuffer('label,count,share_pct\n');
  for (final row in rows) {
    // Neutralize spreadsheet formula injection: labels can come from
    // workspace/imported data (segment, country dimensions).
    var label = row.label;
    final trimmed = label.trimLeft();
    if (trimmed.startsWith(RegExp(r'[=+\-@\t\r]'))) {
      label = "'$label";
    }
    label = label.replaceAll('"', '""');
    final share = total == 0
        ? '0.0'
        : (row.count * 100 / total).toStringAsFixed(1);
    buffer.writeln('"$label",${row.count},$share');
  }
  return buffer.toString();
}

/// TAM/SAM/SOM from user-entered inputs only. Returns null when any
/// input is invalid; the UI shows validation instead of a number.
({double tam, double sam, double som})? marketSize({
  required double accounts,
  required double annualValue,
  required double serviceablePct,
  required double obtainablePct,
}) {
  final inputs = [accounts, annualValue, serviceablePct, obtainablePct];
  if (inputs.any((value) => !value.isFinite)) return null;
  if (accounts <= 0 || annualValue <= 0) return null;
  if (serviceablePct <= 0 || serviceablePct > 100) return null;
  if (obtainablePct <= 0 || obtainablePct > 100) return null;
  final tam = accounts * annualValue;
  final sam = tam * serviceablePct / 100;
  final som = sam * obtainablePct / 100;
  if (!tam.isFinite || !sam.isFinite || !som.isFinite) return null;
  return (tam: tam, sam: sam, som: som);
}

/// One saved market search, structured so it can be reopened.
final class SavedSearch {
  const SavedSearch({required this.industry, required this.geo});
  final String industry;
  final String geo;
  String get label =>
      [industry, geo].where((part) => part.isNotEmpty).join(' · ');
  Map<String, Object?> toJson() => {'industry': industry, 'geo': geo};
  static SavedSearch? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final industry = raw['industry'];
    final geo = raw['geo'];
    if (industry is! String || geo is! String) return null;
    if (industry.isEmpty && geo.isEmpty) return null;
    return SavedSearch(industry: industry, geo: geo);
  }

  static String encodeList(List<SavedSearch> searches) =>
      jsonEncode([for (final search in searches) search.toJson()]);
  static List<SavedSearch> decodeList(String? raw) {
    if (raw == null || raw.isEmpty) return const [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return [for (final item in decoded) ?SavedSearch.fromJson(item)];
    } on FormatException {
      return const [];
    }
  }
}
