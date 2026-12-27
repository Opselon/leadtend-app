import 'package:leadtend_app/features/services/domain/entities/service.dart';

/// Client-side catalog search/filter over the real published catalog.
List<ServiceOffering> filterServices(
  List<ServiceOffering> services, {
  String query = '',
  String? group,
}) {
  final needle = query.trim().toLowerCase();
  return services.where((service) {
    if (group != null && group.isNotEmpty && service.group != group) {
      return false;
    }
    if (needle.isEmpty) return true;
    return service.name.toLowerCase().contains(needle) ||
        service.code.toLowerCase().contains(needle) ||
        (service.tagline ?? '').toLowerCase().contains(needle);
  }).toList(growable: false);
}

List<String> serviceGroups(List<ServiceOffering> services) {
  final groups = <String>{
    for (final service in services)
      if (service.group != null) service.group!,
  }.toList()
    ..sort();
  return groups;
}
