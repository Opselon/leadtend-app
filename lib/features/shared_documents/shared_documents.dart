// Public API of the shared_documents feature: open the private
// invoice/analysis links LeadTend emails, and read the published
// checkout provider state — all without an account.
//
// Why a separate feature: these are public token documents, not
// the signed-in customer's billing or the staff CRM; no existing
// feature owns them without mixing trust boundaries.
//
// Depends on: GET /api/v1/public/checkout/config,
// /api/v1/public/invoices/{token}, /api/v1/public/analysis/{token}
// (public, rate-limited, no permission key; token is the
// credential, memory-only).
export 'domain/shared_documents.dart';
export 'domain/shared_documents_repository.dart';
export 'presentation/pages/shared_link_page.dart';
export 'presentation/widgets/checkout_providers_card.dart';
