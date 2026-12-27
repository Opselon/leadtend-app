import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/support/domain/entities/support.dart';

abstract interface class SupportRepository {
  Future<Result<SupportChannels>> channels();
  Future<Result<({String version, List<LegalDocumentSummary> documents})>>
      legalDocuments();
  Future<Result<LegalDocument>> legalDocument(String key);
}
