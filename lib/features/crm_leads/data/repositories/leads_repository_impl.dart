import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/crm_leads/data/datasources/leads_remote_datasource.dart';
import 'package:leadtend_app/features/crm_leads/data/models/lead_models.dart';
import 'package:leadtend_app/features/crm_leads/domain/entities/lead.dart';
import 'package:leadtend_app/features/crm_leads/domain/entities/lead_subresources.dart';
import 'package:leadtend_app/features/crm_leads/domain/repositories/leads_repository.dart';

final class LeadsRepositoryImpl implements LeadsRepository {
  const LeadsRepositoryImpl(this._remote);
  final LeadsRemoteDataSource _remote;

  @override
  Future<Result<Page<Lead>>> list({
    String? search,
    String? status,
    String? segment,
    String? country,
    int limit = 50,
    int offset = 0,
  }) async {
    final result = await _remote.list(
      search: search,
      status: status,
      segment: segment,
      country: country,
      limit: limit,
      offset: offset,
    );
    return result.fold((json) => Ok(LeadModels.page(json)), Err.new);
  }

  @override
  Future<Result<Lead>> get(String id) async {
    final result = await _remote.get(id);
    return result.fold((json) => Ok(LeadModels.lead(json)), Err.new);
  }

  @override
  Future<Result<Lead>> updateStatus(String id, String status) async {
    final result = await _remote.patch(id, {'status': status});
    return result.fold((json) => Ok(LeadModels.lead(json)), Err.new);
  }

  @override
  Future<Result<List<JsonRecord>>> activities(String id) async {
    final result = await _remote.activities(id);
    return result.fold(
      (json) => Ok(
        json.nestedList('items').map(JsonRecord.new).toList(growable: false),
      ),
      Err.new,
    );
  }

  @override
  Future<Result<void>> addActivity(
    String id,
    String kind,
    String body,
  ) async {
    final result = await _remote.addActivity(id, {
      'kind': kind,
      'body': body,
    });
    return result.fold((_) => const Ok(null), Err.new);
  }

  @override
  Future<Result<LeadBrief>> brief(String id) async {
    final result = await _remote.brief(id);
    return result.fold((json) => Ok(LeadModels.brief(json)), Err.new);
  }

  @override
  Future<Result<LeadIntelligence?>> intelligence(String id) async {
    final result = await _remote.intelligence(id);
    // 404 = no profile yet: an honest empty state, not an error.
    return result.fold(
      (json) => Ok<LeadIntelligence?>(LeadModels.intelligence(json)),
      (failure) => failure is NotFoundFailure
          ? const Ok<LeadIntelligence?>(null)
          : Err<LeadIntelligence?>(failure),
    );
  }

  @override
  Future<Result<List<MessageDraft>>> drafts(String id) async {
    final result = await _remote.drafts(id);
    return result.fold((json) => Ok(LeadModels.drafts(json)), Err.new);
  }

  @override
  Future<Result<List<ProposalDraft>>> proposals(String id) async {
    final result = await _remote.proposals(id);
    return result.fold((json) => Ok(LeadModels.proposals(json)), Err.new);
  }

  @override
  Future<Result<NegotiationState?>> negotiation(String id) async {
    final result = await _remote.negotiation(id);
    // 404 = negotiation not started (implicit not_started on the server).
    return result.fold(
      (json) => Ok<NegotiationState?>(LeadModels.negotiation(json)),
      (failure) => failure is NotFoundFailure
          ? const Ok<NegotiationState?>(null)
          : Err<NegotiationState?>(failure),
    );
  }

  @override
  Future<Result<List<NegotiationHistoryEntry>>> negotiationHistory(
    String id,
  ) async {
    final result = await _remote.negotiationHistory(id);
    return result.fold(
      (json) => Ok(LeadModels.negotiationHistory(json)),
      Err.new,
    );
  }

  @override
  Future<Result<List<NegotiationEvent>>> negotiationEvents(String id) async {
    final result = await _remote.negotiationEvents(id);
    return result.fold(
      (json) => Ok(LeadModels.negotiationEvents(json)),
      Err.new,
    );
  }

  @override
  Future<Result<List<LeadTag>>> tags(String id) async {
    final result = await _remote.tags(id);
    return result.fold((json) => Ok(LeadModels.tags(json)), Err.new);
  }

  @override
  Future<Result<List<CompetitorLink>>> competitors(String id) async {
    final result = await _remote.competitors(id);
    return result.fold((json) => Ok(LeadModels.competitors(json)), Err.new);
  }

  @override
  Future<Result<ServiceMatches>> serviceMatches(String id) async {
    final result = await _remote.serviceMatches(id);
    return result.fold(
      (json) => Ok(LeadModels.serviceMatches(json)),
      Err.new,
    );
  }

  @override
  Future<Result<List<AnalysisPoint>>> analysisPoints(String id) async {
    final result = await _remote.analysisPoints(id);
    return result.fold(
      (json) => Ok(LeadModels.analysisPoints(json)),
      Err.new,
    );
  }

  @override
  Future<Result<List<AnalysisJob>>> analysisJobs(String id) async {
    final result = await _remote.analysisJobs(id);
    return result.fold((json) => Ok(LeadModels.analysisJobs(json)), Err.new);
  }
}
