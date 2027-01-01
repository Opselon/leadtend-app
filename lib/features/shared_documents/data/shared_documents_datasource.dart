// Remote datasource for the public shared-document reads.
//
// Why: one thin adapter over ApiClient for the three public GETs,
// mirroring the guest-booking token pattern: the token is
// percent-encoded into the path, responses are never cached
// (server sends no-store), and refusals surface verbatim.
//
// Depends on: core ApiClient and the domain port/entities. No
// session or permission key is involved; the token is the
// credential and lives only for the duration of the call.
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/network/api_client.dart';
import 'package:leadtend_app/features/shared_documents/domain/shared_documents.dart';
import 'package:leadtend_app/features/shared_documents/domain/shared_documents_repository.dart';

final class SharedDocumentsDataSource implements SharedDocumentsRepository {
  const SharedDocumentsDataSource(this._api);
  final ApiClient _api;

  @override
  Future<Result<PublicCheckoutConfig>> checkoutConfig() async {
    final result = await _api.getMap('/api/v1/public/checkout/config');
    return result.fold((json) => Ok(PublicCheckoutConfig(json)), Err.new);
  }

  @override
  Future<Result<PublicInvoice>> publicInvoice(String token) async {
    final result = await _api.getMap(
      '/api/v1/public/invoices/${Uri.encodeComponent(token)}',
    );
    return result.fold((json) => Ok(PublicInvoice(json)), Err.new);
  }

  @override
  Future<Result<PublicAnalysisReport>> publicAnalysis(String token) async {
    final result = await _api.getMap(
      '/api/v1/public/analysis/${Uri.encodeComponent(token)}',
    );
    return result.fold((json) => Ok(PublicAnalysisReport(json)), Err.new);
  }
}
