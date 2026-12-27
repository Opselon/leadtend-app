import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/features/support/domain/entities/support.dart';

abstract final class SupportModels {
  static SupportChannels channels(JsonMap json) => SupportChannels(json);

  static ({String version, List<LegalDocumentSummary> documents})
  legalDocuments(JsonMap json) => (
    version: json.str('version') ?? '',
    documents: json
        .nestedList('documents')
        .map(LegalDocumentSummary.new)
        .toList(growable: false),
  );

  static ContactSubmissionReceipt contactReceipt(JsonMap json) =>
      ContactSubmissionReceipt(json);

  static LegalDocument legalDocument(JsonMap json) => LegalDocument(json);
}
