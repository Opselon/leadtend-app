import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/crm_email_templates/data/datasources/email_templates_remote_datasource.dart';
import 'package:leadtend_app/features/crm_email_templates/data/models/email_template_models.dart';
import 'package:leadtend_app/features/crm_email_templates/domain/entities/email_template.dart';
import 'package:leadtend_app/features/crm_email_templates/domain/repositories/email_templates_repository.dart';

final class EmailTemplatesRepositoryImpl implements EmailTemplatesRepository {
  const EmailTemplatesRepositoryImpl(this._remote);
  final EmailTemplatesRemoteDataSource _remote;

  @override
  Future<Result<List<EmailTemplate>>> list() async {
    final result = await _remote.list();
    return result.fold((json) => Ok(EmailTemplateModels.list(json)), Err.new);
  }

  @override
  Future<Result<EmailTemplate>> create(EmailTemplateInput input) async {
    final result = await _remote.create(EmailTemplateModels.body(input));
    return result.fold(
      (json) => Ok(EmailTemplateModels.template(json)),
      Err.new,
    );
  }

  @override
  Future<Result<EmailTemplate>> update(
    String id,
    EmailTemplateInput input,
  ) async {
    final result = await _remote.update(id, EmailTemplateModels.body(input));
    return result.fold(
      (json) => Ok(EmailTemplateModels.template(json)),
      Err.new,
    );
  }

  @override
  Future<Result<void>> delete(String id) => _remote.delete(id);
}
