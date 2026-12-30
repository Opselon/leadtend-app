import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/crm_completeness/data/datasources/crm_completeness_remote_datasource.dart';
import 'package:leadtend_app/features/crm_completeness/data/models/crm_completeness_models.dart';
import 'package:leadtend_app/features/crm_completeness/domain/entities/crm_completeness.dart';
import 'package:leadtend_app/features/crm_completeness/domain/repositories/crm_completeness_repository.dart';

final class CrmCompletenessRepositoryImpl implements CrmCompletenessRepository {
  const CrmCompletenessRepositoryImpl(this._remote);
  final CrmCompletenessRemoteDataSource _remote;

  @override
  Future<Result<List<CustomFieldDefinition>>> listDefinitions({
    String? entityType,
    bool includeArchived = false,
  }) async {
    final result = await _remote.listDefinitions(
      entityType: entityType,
      includeArchived: includeArchived,
    );
    return result.fold(
      (json) => Ok(CrmCompletenessModels.definitions(json)),
      Err.new,
    );
  }

  @override
  Future<Result<CustomFieldDefinition>> createDefinition(
    CreateCustomFieldInput input,
  ) async {
    final result = await _remote.createDefinition(
      CrmCompletenessModels.createBody(input),
    );
    return result.fold(
      (json) => Ok(CrmCompletenessModels.definitionRow(json)),
      Err.new,
    );
  }

  @override
  Future<Result<CustomFieldDefinition>> patchDefinition(
    String id,
    PatchCustomFieldInput input,
  ) async {
    final result = await _remote.patchDefinition(
      id,
      CrmCompletenessModels.patchBody(input),
    );
    return result.fold(
      (json) => Ok(CrmCompletenessModels.definitionRow(json)),
      Err.new,
    );
  }

  @override
  Future<Result<CustomFieldDefinition>> archiveDefinition(String id) async {
    final result = await _remote.archiveDefinition(id);
    return result.fold(
      (json) => Ok(CrmCompletenessModels.definitionRow(json)),
      Err.new,
    );
  }

  @override
  Future<Result<CustomFieldDefinition>> unarchiveDefinition(String id) async {
    final result = await _remote.unarchiveDefinition(id);
    return result.fold(
      (json) => Ok(CrmCompletenessModels.definitionRow(json)),
      Err.new,
    );
  }

  @override
  Future<Result<CustomFieldValues>> values(
    String entityType,
    String entityId,
  ) async {
    final result = await _remote.values(entityType, entityId);
    return result.fold(
      (json) => Ok(CrmCompletenessModels.values(json)),
      Err.new,
    );
  }

  @override
  Future<Result<CustomFieldValues>> putValues(
    String entityType,
    String entityId,
    Map<String, Object?> values,
  ) async {
    final result = await _remote.putValues(
      CrmCompletenessModels.putValuesBody(entityType, entityId, values),
    );
    return result.fold(
      (json) => Ok(CrmCompletenessModels.values(json)),
      Err.new,
    );
  }

  @override
  Future<Result<Page<CrmTimelineEntry>>> timeline(
    String entityType,
    String entityId, {
    List<String> kinds = const [],
    int limit = 50,
    int offset = 0,
  }) async {
    final result = await _remote.timeline(
      entityType,
      entityId,
      kinds: kinds,
      limit: limit,
      offset: offset,
    );
    return result.fold(
      (json) => Ok(CrmCompletenessModels.timelinePage(json)),
      Err.new,
    );
  }

  @override
  Future<Result<CrmExportFile>> export({
    required String entityType,
    required String format,
    bool includeCustomFields = true,
  }) async {
    final result = await _remote.export(
      CrmCompletenessModels.exportBody(
        entityType: entityType,
        format: format,
        includeCustomFields: includeCustomFields,
      ),
      format: format,
    );
    return result.fold(
      (response) => Ok(
        CrmCompletenessModels.exportFile(
          response,
          entityType: entityType,
          format: format,
        ),
      ),
      Err.new,
    );
  }

  @override
  Future<Result<Page<CrmExportRecord>>> exports({
    int limit = 50,
    int offset = 0,
  }) async {
    final result = await _remote.exports(limit: limit, offset: offset);
    return result.fold(
      (json) => Ok(CrmCompletenessModels.exportsPage(json)),
      Err.new,
    );
  }
}
