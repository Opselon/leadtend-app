import 'package:leadtend_app/features/services/domain/entities/service.dart';

/// Client-side catalog search/filter over the real published catalog.
List<ServiceOffering> filterServices(
  List<ServiceOffering> services, {
  String query = '',
  String? group,
}) {
  final needle = query.trim().toLowerCase();
  return services
      .where((service) {
        if (group != null && group.isNotEmpty && service.group != group) {
          return false;
        }
        if (needle.isEmpty) return true;
        return service.name.toLowerCase().contains(needle) ||
            service.code.toLowerCase().contains(needle) ||
            (service.tagline ?? '').toLowerCase().contains(needle);
      })
      .toList(growable: false);
}

List<String> serviceGroups(List<ServiceOffering> services) {
  final groups = <String>{
    for (final service in services)
      if (service.group != null) service.group!,
  }.toList()..sort();
  return groups;
}

/// Catalog sort orders offered in the public catalog. `featured` keeps the
/// published order from the backend; price sorts use the effective price
/// and put unpriced entries last, never inventing a price.
enum ServiceSort { featured, nameAsc, priceAsc, priceDesc }

List<ServiceOffering> sortServices(
  List<ServiceOffering> services,
  ServiceSort sort,
) {
  final sorted = [...services];
  switch (sort) {
    case ServiceSort.featured:
      break;
    case ServiceSort.nameAsc:
      sorted.sort(
        (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
      );
    case ServiceSort.priceAsc:
      sorted.sort((a, b) => _priceKey(a).compareTo(_priceKey(b)));
    case ServiceSort.priceDesc:
      sorted.sort((a, b) => _priceKey(b).compareTo(_priceKey(a)));
  }
  return sorted;
}

int _priceKey(ServiceOffering service) =>
    service.effectivePriceUsd ?? service.basePriceUsd ?? 1 << 62;

/// Number of catalog entries per group, for filter-chip counts.
Map<String, int> serviceGroupCounts(List<ServiceOffering> services) {
  final counts = <String, int>{};
  for (final service in services) {
    final group = service.group;
    if (group != null) counts[group] = (counts[group] ?? 0) + 1;
  }
  return counts;
}
