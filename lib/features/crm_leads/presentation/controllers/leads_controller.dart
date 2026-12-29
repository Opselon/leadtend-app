import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show FutureProviderFamily;
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/crm_leads/domain/entities/lead.dart';
import 'package:leadtend_app/features/crm_leads/domain/entities/lead_subresources.dart';
import 'package:leadtend_app/features/crm_leads/domain/repositories/leads_repository.dart';

typedef LeadsQuery = ({String search, String? status});

final leadsProvider = FutureProvider.autoDispose.family<Page<Lead>, LeadsQuery>(
  (ref, query) async {
    final result = await ref
        .watch(leadsRepositoryProvider)
        .list(
          search: query.search.isEmpty ? null : query.search,
          status: query.status,
        );
    final page = result.valueOrNull;
    if (page == null) throw result.failureOrNull!;
    return page;
  },
);

final leadDetailProvider = FutureProvider.autoDispose.family<Lead, String>((
  ref,
  id,
) async {
  final result = await ref.watch(leadsRepositoryProvider).get(id);
  final lead = result.valueOrNull;
  if (lead == null) throw result.failureOrNull!;
  return lead;
});

final leadActivitiesProvider = FutureProvider.autoDispose
    .family<List<JsonRecord>, String>((ref, id) async {
      final result = await ref.watch(leadsRepositoryProvider).activities(id);
      final activities = result.valueOrNull;
      if (activities == null) throw result.failureOrNull!;
      return activities;
    });

/// Subresource read providers. Each is only watched by a section the
/// session is permitted to see, so no request fires without permission.
FutureProviderFamily<T, String> _subresource<T>(
  Future<Result<T>> Function(LeadsRepository repo, String id) load,
) => FutureProvider.autoDispose.family<T, String>((ref, id) async {
  final result = await load(ref.watch(leadsRepositoryProvider), id);
  final value = result.valueOrNull;
  if (value == null && result.failureOrNull != null) {
    throw result.failureOrNull!;
  }
  return value as T;
});

final leadBriefProvider = _subresource<LeadBrief>((repo, id) => repo.brief(id));
final leadIntelligenceProvider = _subresource<LeadIntelligence?>(
  (repo, id) => repo.intelligence(id),
);
final leadDraftsProvider = _subresource<List<MessageDraft>>(
  (repo, id) => repo.drafts(id),
);
final leadProposalsProvider = _subresource<List<ProposalDraft>>(
  (repo, id) => repo.proposals(id),
);
final leadNegotiationProvider = _subresource<NegotiationState?>(
  (repo, id) => repo.negotiation(id),
);
final leadNegotiationHistoryProvider =
    _subresource<List<NegotiationHistoryEntry>>(
      (repo, id) => repo.negotiationHistory(id),
    );
final leadNegotiationEventsProvider = _subresource<List<NegotiationEvent>>(
  (repo, id) => repo.negotiationEvents(id),
);
final leadTagsProvider = _subresource<List<LeadTag>>(
  (repo, id) => repo.tags(id),
);
final leadCompetitorsProvider = _subresource<List<CompetitorLink>>(
  (repo, id) => repo.competitors(id),
);
final leadServiceMatchesProvider = _subresource<ServiceMatches>(
  (repo, id) => repo.serviceMatches(id),
);
final leadAnalysisPointsProvider = _subresource<List<AnalysisPoint>>(
  (repo, id) => repo.analysisPoints(id),
);
final leadAnalysisJobsProvider = _subresource<List<AnalysisJob>>(
  (repo, id) => repo.analysisJobs(id),
);

// Lead intelligence & sharing (wave 44). Context export is NOT a
// provider: it is fetched only when staff tap "Load" (heavy payload).
final leadNextBestActionProvider = _subresource<NextBestAction>(
  (repo, id) => repo.nextBestAction(id),
);
final leadShareableAnalysisProvider = _subresource<ShareableAnalysisLink?>(
  (repo, id) => repo.shareableAnalysis(id),
);
final leadAnalysisCoverageProvider = _subresource<LeadAnalysisCoverage?>(
  (repo, id) => repo.analysisCoverage(id),
);
final leadNegotiationSessionProvider = _subresource<NegotiationSession?>(
  (repo, id) => repo.negotiationSession(id),
);

// Lead detail depth (wave 48). Each provider is watched only by a
// section holding the exact view permission, so no request fires
// without it (write-only sessions fetch nothing).
final leadContactPointsProvider = _subresource<List<LeadContactPoint>>(
  (repo, id) => repo.leadContactPoints(id),
);
final leadMediaProvider = _subresource<List<LeadMediaReference>>(
  (repo, id) => repo.leadMedia(id),
);
final leadProvenanceProvider = _subresource<List<LeadProvenanceEntry>>(
  (repo, id) => repo.leadProvenance(id),
);

/// Invalidates every subresource provider for pull-to-refresh.
void invalidateLeadSubresources(WidgetRef ref, String leadId) {
  ref.invalidate(leadBriefProvider(leadId));
  ref.invalidate(leadIntelligenceProvider(leadId));
  ref.invalidate(leadDraftsProvider(leadId));
  ref.invalidate(leadProposalsProvider(leadId));
  ref.invalidate(leadNegotiationProvider(leadId));
  ref.invalidate(leadNegotiationHistoryProvider(leadId));
  ref.invalidate(leadNegotiationEventsProvider(leadId));
  ref.invalidate(leadTagsProvider(leadId));
  ref.invalidate(leadCompetitorsProvider(leadId));
  ref.invalidate(leadServiceMatchesProvider(leadId));
  ref.invalidate(leadAnalysisPointsProvider(leadId));
  ref.invalidate(leadAnalysisJobsProvider(leadId));
  ref.invalidate(leadNextBestActionProvider(leadId));
  ref.invalidate(leadShareableAnalysisProvider(leadId));
  ref.invalidate(leadAnalysisCoverageProvider(leadId));
  ref.invalidate(leadNegotiationSessionProvider(leadId));
  ref.invalidate(leadContactPointsProvider(leadId));
  ref.invalidate(leadMediaProvider(leadId));
  ref.invalidate(leadProvenanceProvider(leadId));
}

/// Workspace tag catalog — watched only by the assign-tag dialog, so
/// no request fires until a permitted user opens it.
final allTagsProvider = FutureProvider.autoDispose<List<LeadTag>>((ref) async {
  final result = await ref.watch(leadsRepositoryProvider).allTags();
  final value = result.valueOrNull;
  if (value == null) throw result.failureOrNull!;
  return value;
});

/// Competitor suggestions — watched only by the link dialog.
final competitorSuggestionsProvider = _subresource<List<CompetitorSuggestion>>(
  (repo, id) => repo.competitorSuggestions(id),
);
