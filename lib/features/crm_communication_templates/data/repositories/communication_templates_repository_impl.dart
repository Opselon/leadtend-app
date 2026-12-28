import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/crm_communication_templates/data/datasources/communication_templates_remote_datasource.dart';
import 'package:leadtend_app/features/crm_communication_templates/data/models/communication_template_models.dart';
import 'package:leadtend_app/features/crm_communication_templates/domain/entities/communication_template.dart';
import 'package:leadtend_app/features/crm_communication_templates/domain/repositories/communication_templates_repository.dart';

final class CommunicationTemplatesRepositoryImpl
    implements CommunicationTemplatesRepository {
  const CommunicationTemplatesRepositoryImpl(this._remote);
  final CommunicationTemplatesRemoteDataSource _remote;

  @override
  Future<Result<CommunicationTemplatePage>> list({
    String? channel,
    int limit = 50,
    int offset = 0,
  }) async {
    final result = await _remote.list(
      channel: channel,
      limit: limit,
      offset: offset,
    );
    return result.fold(
      (json) => Ok(CommunicationTemplateModels.page(json)),
      Err.new,
    );
  }

  @override
  Future<Result<CommunicationTemplate>> create(
    CommunicationTemplateInput input,
  ) async {
    final result = await _remote.create(
      CommunicationTemplateModels.body(input),
    );
    return result.fold(
      (json) => Ok(CommunicationTemplateModels.dataTemplate(json)),
      Err.new,
    );
  }
}
