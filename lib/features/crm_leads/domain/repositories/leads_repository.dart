import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/crm_leads/domain/entities/lead.dart';
import 'package:leadtend_app/features/crm_leads/domain/entities/lead_subresources.dart';

abstract interface class LeadsRepository {
  Future<Result<Page<Lead>>> list({
    String? search,
    String? status,
    String? segment,
    String? country,
    int limit = 50,
    int offset = 0,
  });
  Future<Result<Lead>> get(String id);
  Future<Result<Lead>> updateStatus(String id, String status);
  Future<Result<List<JsonRecord>>> activities(String id);
  Future<Result<void>> addActivity(String id, String kind, String body);

  // Lead subresource read views (staff only, each permission-gated
  // server-side; the UI only requests what the session may see).
  Future<Result<LeadBrief>> brief(String id);

  /// Null when the lead has no intelligence profile yet (server 404).
  Future<Result<LeadIntelligence?>> intelligence(String id);
  Future<Result<List<MessageDraft>>> drafts(String id);
  Future<Result<List<ProposalDraft>>> proposals(String id);

  /// Null when negotiation has not started for the lead (server 404).
  Future<Result<NegotiationState?>> negotiation(String id);
  Future<Result<List<NegotiationHistoryEntry>>> negotiationHistory(String id);
  Future<Result<List<NegotiationEvent>>> negotiationEvents(String id);
  Future<Result<List<LeadTag>>> tags(String id);
  Future<Result<List<CompetitorLink>>> competitors(String id);
  Future<Result<ServiceMatches>> serviceMatches(String id);
  Future<Result<List<AnalysisPoint>>> analysisPoints(String id);
  Future<Result<List<AnalysisJob>>> analysisJobs(String id);
}
