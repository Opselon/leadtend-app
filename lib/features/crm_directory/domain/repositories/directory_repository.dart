import 'package:leadtend_app/core/domain/bulk_edit.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/crm_directory/domain/entities/directory.dart';

/// Staff CRM directory port. Every call is permission-gated server-side
/// (contacts.*/accounts.* in the backend rbac_guard); the UI mirrors the
/// same keys and never fetches what the session cannot see. Staff PII
/// is never written to the offline cache.
abstract interface class DirectoryRepository {
  Future<Result<Page<DirectoryContact>>> contacts({
    String? search,
    String? accountId,
    int limit = 50,
    int offset = 0,
  });
  Future<Result<DirectoryContact>> contact(String id);
  Future<Result<DirectoryContact>> createContact(ContactDraft draft);
  Future<Result<DirectoryContact>> updateContact(String id, ContactDraft draft);
  Future<Result<void>> deleteContact(String id);

  Future<Result<Page<DirectoryAccount>>> accounts({
    String? search,
    int limit = 50,
    int offset = 0,
  });
  Future<Result<DirectoryAccount>> account(String id);
  Future<Result<DirectoryAccount>> createAccount(AccountDraft draft);
  Future<Result<DirectoryAccount>> updateAccount(String id, AccountDraft draft);
  Future<Result<void>> deleteAccount(String id);

  /// Relationship-filtered accounts (accounts.view), paginated.
  Future<Result<Page<DirectoryAccount>>> accountsByRelationship({
    required String relationshipType,
    int limit = 50,
    int offset = 0,
  });

  /// Sets relationship_type (accounts.update); returns the account
  /// exactly as the server reports it after the change.
  Future<Result<DirectoryAccount>> setAccountRelationship(
    String id,
    String relationshipType,
  );

  /// Sets the decision-maker flag/role (contacts.update); returns
  /// the contact exactly as the server reports it after the change.
  Future<Result<DirectoryContact>> setContactDecisionMaker(
    String id, {
    required bool isDecisionMaker,
    String? decisionRole,
  });

  Future<Result<List<DirectoryContactPoint>>> contactPoints(
    DirectoryTarget target,
    String ownerId,
  );
  Future<Result<DirectoryContactPoint>> createContactPoint(
    DirectoryTarget target,
    String ownerId,
    ContactPointDraft draft,
  );
  Future<Result<DirectoryContactPoint>> updateContactPoint(
    DirectoryTarget target,
    String ownerId,
    String pointId, {
    String? value,
    bool? isPrimary,
    bool? doNotContact,
  });
  Future<Result<void>> deleteContactPoint(
    DirectoryTarget target,
    String ownerId,
    String pointId,
  );

  /// `POST /accounts/bulk-update` (`accounts.bulk_update`, wave
  /// 67): one patch applied atomically after per-account
  /// validation. Omitted fields stay unchanged; with [dryRun]
  /// the server validates and previews only.
  Future<Result<BulkEditOutcome>> bulkUpdateAccounts(
    List<String> accountIds, {
    String? city,
    String? countryCode,
    String? industry,
    bool dryRun = false,
  });
}
