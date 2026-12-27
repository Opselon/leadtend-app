import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/support/data/datasources/support_remote_datasource.dart';
import 'package:leadtend_app/features/support/data/models/support_models.dart';
import 'package:leadtend_app/features/support/domain/entities/support.dart';
import 'package:leadtend_app/features/support/domain/repositories/support_repository.dart';

final class SupportRepositoryImpl implements SupportRepository {
  const SupportRepositoryImpl(this._remote);
  final SupportRemoteDataSource _remote;

  @override
  Future<Result<SupportChannels>> channels() async {
    final result = await _remote.channels();
    return result.fold((json) => Ok(SupportModels.channels(json)), Err.new);
  }

  @override
  Future<Result<({String version, List<LegalDocumentSummary> documents})>>
      legalDocuments() async {
    final result = await _remote.legalDocuments();
    return result.fold(
      (json) => Ok(SupportModels.legalDocuments(json)),
      Err.new,
    );
  }

  @override
  Future<Result<LegalDocument>> legalDocument(String key) async {
    final result = await _remote.legalDocument(key);
    return result.fold(
      (json) => Ok(SupportModels.legalDocument(json)),
      Err.new,
    );
  }
}
