// Port for the public shared-document reads.
//
// Why: presentation depends on this interface, never on the
// network directly, so widget tests fake the three reads without
// a server and the token handling stays in one place.
//
// Depends on: shared_documents entities and core Result/Failure.
// All three operations are public on the backend (rate-limited,
// outside the session/RBAC router — no permission key, no
// step-up); the invoice/analysis token is the credential and is
// never persisted, cached or logged by implementations.
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/shared_documents/domain/shared_documents.dart';

abstract interface class SharedDocumentsRepository {
  /// `GET /api/v1/public/checkout/config`.
  Future<Result<PublicCheckoutConfig>> checkoutConfig();

  /// `GET /api/v1/public/invoices/{token}` (64-hex share token).
  Future<Result<PublicInvoice>> publicInvoice(String token);

  /// `GET /api/v1/public/analysis/{token}` (64-hex share token).
  Future<Result<PublicAnalysisReport>> publicAnalysis(String token);
}
