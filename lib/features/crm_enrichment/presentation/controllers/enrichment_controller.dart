import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/crm_enrichment/domain/entities/enrichment.dart';

/// Providers are only watched after the enrichment.view check, and
/// each tab watches only its own provider, so a session without the
/// permission fetches nothing and tabs fetch lazily.
final coverageProvider = FutureProvider<EnrichmentCoverage>((ref) async {
  final result = await ref.watch(enrichmentRepositoryProvider).coverage();
  return result.fold((coverage) => coverage, (failure) => throw failure);
});

final class EnrichmentLimitNotifier extends Notifier<int> {
  @override
  int build() => 50;
  void loadMore() => state += 50;
}

final decisionMakersLimitProvider =
    NotifierProvider<EnrichmentLimitNotifier, int>(EnrichmentLimitNotifier.new);
final edgesLimitProvider = NotifierProvider<EnrichmentLimitNotifier, int>(
  EnrichmentLimitNotifier.new,
);

final decisionMakersProvider = FutureProvider<Page<DecisionMaker>>((ref) async {
  final limit = ref.watch(decisionMakersLimitProvider);
  final result = await ref
      .watch(enrichmentRepositoryProvider)
      .decisionMakers(limit: limit);
  return result.fold((page) => page, (failure) => throw failure);
});

final class EdgeTypeNotifier extends Notifier<String?> {
  @override
  String? build() => null;
  void set(String? type) => state = type;
}

final edgeTypeProvider = NotifierProvider<EdgeTypeNotifier, String?>(
  EdgeTypeNotifier.new,
);

final edgesProvider = FutureProvider<Page<RelationshipEdge>>((ref) async {
  final type = ref.watch(edgeTypeProvider);
  final limit = ref.watch(edgesLimitProvider);
  final result = await ref
      .watch(enrichmentRepositoryProvider)
      .edges(type: type, limit: limit);
  return result.fold((page) => page, (failure) => throw failure);
});

/// Lead selected for the audit tab (decision-maker tap or manual
/// lead-id entry). Null = nothing selected, nothing fetched.
final class AuditLeadIdNotifier extends Notifier<String?> {
  @override
  String? build() => null;
  void set(String? leadId) => state = leadId;
}

final auditLeadIdProvider = NotifierProvider<AuditLeadIdNotifier, String?>(
  AuditLeadIdNotifier.new,
);

final leadAuditProvider = FutureProvider.family<LeadAudit, String>((
  ref,
  leadId,
) async {
  final result = await ref
      .watch(enrichmentRepositoryProvider)
      .leadAudit(leadId);
  return result.fold((audit) => audit, (failure) => throw failure);
});

/// Last run returned by create/refresh this session, shown with its
/// server-reported status and job counts. Never a progress guess.
final class LastRunNotifier extends Notifier<EnrichmentRun?> {
  @override
  EnrichmentRun? build() => null;
  void set(EnrichmentRun run) => state = run;
}

final lastRunProvider = NotifierProvider<LastRunNotifier, EnrichmentRun?>(
  LastRunNotifier.new,
);

/// Last edge-generation result this session, shown verbatim.
final class LastGenerateNotifier extends Notifier<GenerateEdgesResult?> {
  @override
  GenerateEdgesResult? build() => null;
  void set(GenerateEdgesResult result) => state = result;
}

final lastGenerateProvider =
    NotifierProvider<LastGenerateNotifier, GenerateEdgesResult?>(
      LastGenerateNotifier.new,
    );

Failure enrichmentFailure(Object error) => error is Failure
    ? error
    : const ServerFailure('Something went wrong. Please try again.');
