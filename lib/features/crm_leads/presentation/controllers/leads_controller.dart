import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/features/crm_leads/domain/entities/lead.dart';

typedef LeadsQuery = ({String search, String? status});

final leadsProvider = FutureProvider.autoDispose.family<Page<Lead>, LeadsQuery>(
  (ref, query) async {
    final result = await ref.watch(leadsRepositoryProvider).list(
          search: query.search.isEmpty ? null : query.search,
          status: query.status,
        );
    final page = result.valueOrNull;
    if (page == null) throw result.failureOrNull!;
    return page;
  },
);

final leadDetailProvider =
    FutureProvider.autoDispose.family<Lead, String>((ref, id) async {
  final result = await ref.watch(leadsRepositoryProvider).get(id);
  final lead = result.valueOrNull;
  if (lead == null) throw result.failureOrNull!;
  return lead;
});

final leadActivitiesProvider =
    FutureProvider.autoDispose.family<List<JsonRecord>, String>(
  (ref, id) async {
    final result = await ref.watch(leadsRepositoryProvider).activities(id);
    final activities = result.valueOrNull;
    if (activities == null) throw result.failureOrNull!;
    return activities;
  },
);
