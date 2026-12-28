import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/crm_email_domain_checks/data/datasources/email_domain_checks_remote_datasource.dart';
import 'package:leadtend_app/features/crm_email_domain_checks/data/models/email_domain_check_models.dart';
import 'package:leadtend_app/features/crm_email_domain_checks/domain/entities/email_domain_check.dart';
import 'package:leadtend_app/features/crm_email_domain_checks/domain/repositories/email_domain_checks_repository.dart';

final class EmailDomainChecksRepositoryImpl
    implements EmailDomainChecksRepository {
  const EmailDomainChecksRepositoryImpl(this._remote);
  final EmailDomainChecksRemoteDataSource _remote;

  @override
  Future<Result<EmailDomainCheckList>> list() async {
    final result = await _remote.list();
    return result.fold(
      (json) => Ok(EmailDomainCheckModels.list(json)),
      Err.new,
    );
  }

  @override
  Future<Result<EmailDomainCheck>> record(EmailDomainCheckInput input) async {
    final result = await _remote.record(EmailDomainCheckModels.body(input));
    return result.fold(
      (json) => Ok(EmailDomainCheckModels.recorded(json)),
      Err.new,
    );
  }

  @override
  Future<Result<void>> delete(String id) => _remote.delete(id);
}
