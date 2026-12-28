import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/crm_prospecting/data/datasources/prospecting_remote_datasource.dart';
import 'package:leadtend_app/features/crm_prospecting/data/models/prospecting_models.dart';
import 'package:leadtend_app/features/crm_prospecting/domain/entities/prospecting.dart';
import 'package:leadtend_app/features/crm_prospecting/domain/repositories/prospecting_repository.dart';

final class ProspectingRepositoryImpl implements ProspectingRepository {
  const ProspectingRepositoryImpl(this._remote);
  final ProspectingRemoteDataSource _remote;

  @override
  Future<Result<ProviderStatus>> providerStatus() async {
    final result = await _remote.providerStatus();
    return result.fold(
      (json) => Ok(ProspectingModels.providerStatus(json)),
      Err.new,
    );
  }

  @override
  Future<Result<ProspectingSearchPage>> search(
    ProspectingSearchInput input,
  ) async {
    final result = await _remote.search(ProspectingModels.searchBody(input));
    return result.fold(
      (json) => Ok(ProspectingModels.searchPage(json)),
      Err.new,
    );
  }

  @override
  Future<Result<PlaceSummary>> placeDetails(String placeId) async {
    final result = await _remote.placeDetails(placeId);
    return result.fold((json) => Ok(ProspectingModels.place(json)), Err.new);
  }

  @override
  Future<Result<SavedProspectLead>> save(
    PlaceSummary place, {
    required String provider,
    String? segment,
    String? notes,
  }) async {
    final result = await _remote.save(
      ProspectingModels.saveBody(
        place,
        provider: provider,
        segment: segment,
        notes: notes,
      ),
    );
    return result.fold(
      (json) => Ok(ProspectingModels.savedLead(json)),
      Err.new,
    );
  }

  @override
  Future<Result<List<SearchHistoryEntry>>> history({int limit = 50}) async {
    final result = await _remote.history(limit: limit);
    return result.fold((json) => Ok(ProspectingModels.history(json)), Err.new);
  }
}
