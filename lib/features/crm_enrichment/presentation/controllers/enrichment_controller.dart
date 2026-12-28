import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/auth/auth.dart';
import 'package:leadtend_app/features/crm_enrichment/domain/entities/enrichment.dart';

/// Providers are only watched after the enrichment.view check, and
/// each tab watches only its own provider, so a session without the
/// permission fetches nothing and tabs fetch lazily.
///
/// Every provider is keyed to the active workspace: switching
/// workspace or account rebuilds them, so one tenant's enrichment
/// data can never render under another. Data providers are also
/// autoDispose, so leaving the page drops staff data entirely.
String? _workspaceId(Ref ref) =>
    ref.watch(sessionProvider.select((s) => s?.workspace.id));

final coverageProvider = FutureProvider.autoDispose<EnrichmentCoverage>((
  ref,
) async {
  _workspaceId(ref);
  final result = await ref.watch(enrichmentRepositoryProvider).coverage();
  return result.fold((coverage) => coverage, (failure) => throw failure);
});

final class EnrichmentLimitNotifier extends Notifier<int> {
  @override
  int build() {
    _workspaceId(ref);
    return 50;
  }

  void loadMore() => state += 50;
}

final decisionMakersLimitProvider =
    NotifierProvider<EnrichmentLimitNotifier, int>(EnrichmentLimitNotifier.new);
final edgesLimitProvider = NotifierProvider<EnrichmentLimitNotifier, int>(
  EnrichmentLimitNotifier.new,
);

final decisionMakersProvider = FutureProvider.autoDispose<Page<DecisionMaker>>((
  ref,
) async {
  _workspaceId(ref);
  final limit = ref.watch(decisionMakersLimitProvider);
  final result = await ref
      .watch(enrichmentRepositoryProvider)
      .decisionMakers(limit: limit);
  return result.fold((page) => page, (failure) => throw failure);
});

final class EdgeTypeNotifier extends Notifier<String?> {
  @override
  String? build() {
    _workspaceId(ref);
    return null;
  }

  void set(String? type) => state = type;
}

final edgeTypeProvider = NotifierProvider<EdgeTypeNotifier, String?>(
  EdgeTypeNotifier.new,
);

final edgesProvider = FutureProvider.autoDispose<Page<RelationshipEdge>>((
  ref,
) async {
  _workspaceId(ref);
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
  String? build() {
    _workspaceId(ref);
    return null;
  }

  void set(String? leadId) => state = leadId;
}

final auditLeadIdProvider = NotifierProvider<AuditLeadIdNotifier, String?>(
  AuditLeadIdNotifier.new,
);

final leadAuditProvider = FutureProvider.autoDispose.family<LeadAudit, String>((
  ref,
  leadId,
) async {
  _workspaceId(ref);
  final result = await ref
      .watch(enrichmentRepositoryProvider)
      .leadAudit(leadId);
  return result.fold((audit) => audit, (failure) => throw failure);
});

/// Last run returned by create/refresh this session, shown with its
/// server-reported status and job counts. Never a progress guess.
final class LastRunNotifier extends Notifier<EnrichmentRun?> {
  @override
  EnrichmentRun? build() {
    _workspaceId(ref);
    return null;
  }

  void set(EnrichmentRun run) => state = run;
}

final lastRunProvider = NotifierProvider<LastRunNotifier, EnrichmentRun?>(
  LastRunNotifier.new,
);

/// Last edge-generation result this session, shown verbatim.
final class LastGenerateNotifier extends Notifier<GenerateEdgesResult?> {
  @override
  GenerateEdgesResult? build() {
    _workspaceId(ref);
    return null;
  }

  void set(GenerateEdgesResult result) => state = result;
}

final lastGenerateProvider =
    NotifierProvider<LastGenerateNotifier, GenerateEdgesResult?>(
      LastGenerateNotifier.new,
    );

Failure enrichmentFailure(Object error) => error is Failure
    ? error
    : const ServerFailure('Something went wrong. Please try again.');
