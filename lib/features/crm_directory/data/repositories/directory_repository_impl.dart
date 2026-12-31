import 'package:leadtend_app/core/domain/bulk_edit.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/crm_directory/data/datasources/directory_remote_datasource.dart';
import 'package:leadtend_app/features/crm_directory/data/models/directory_models.dart';
import 'package:leadtend_app/features/crm_directory/domain/entities/directory.dart';
import 'package:leadtend_app/features/crm_directory/domain/repositories/directory_repository.dart';

/// Live-only: staff directory data is PII and is never cached offline.
final class DirectoryRepositoryImpl implements DirectoryRepository {
  const DirectoryRepositoryImpl(this._remote);
  final DirectoryRemoteDataSource _remote;

  @override
  Future<Result<Page<DirectoryContact>>> contacts({
    String? search,
    String? accountId,
    int limit = 50,
    int offset = 0,
  }) async {
    final result = await _remote.contacts(
      search: search,
      accountId: accountId,
      limit: limit,
      offset: offset,
    );
    return result.fold(
      (json) => Ok(DirectoryModels.contactPage(json)),
      Err.new,
    );
  }

  @override
  Future<Result<DirectoryContact>> contact(String id) async {
    final result = await _remote.contact(id);
    return result.fold((json) => Ok(DirectoryModels.contact(json)), Err.new);
  }

  @override
  Future<Result<DirectoryContact>> createContact(ContactDraft draft) async {
    final result = await _remote.createContact(
      DirectoryModels.contactBody(draft),
    );
    return result.fold((json) => Ok(DirectoryModels.contact(json)), Err.new);
  }

  @override
  Future<Result<DirectoryContact>> updateContact(
    String id,
    ContactDraft draft,
  ) async {
    final result = await _remote.updateContact(
      id,
      DirectoryModels.contactBody(draft),
    );
    return result.fold((json) => Ok(DirectoryModels.contact(json)), Err.new);
  }

  @override
  Future<Result<void>> deleteContact(String id) => _remote.deleteContact(id);

  @override
  Future<Result<Page<DirectoryAccount>>> accounts({
    String? search,
    int limit = 50,
    int offset = 0,
  }) async {
    final result = await _remote.accounts(
      search: search,
      limit: limit,
      offset: offset,
    );
    return result.fold(
      (json) => Ok(DirectoryModels.accountPage(json)),
      Err.new,
    );
  }

  @override
  Future<Result<DirectoryAccount>> account(String id) async {
    final result = await _remote.account(id);
    return result.fold((json) => Ok(DirectoryModels.account(json)), Err.new);
  }

  @override
  Future<Result<DirectoryAccount>> createAccount(AccountDraft draft) async {
    final result = await _remote.createAccount(
      DirectoryModels.accountBody(draft),
    );
    return result.fold((json) => Ok(DirectoryModels.account(json)), Err.new);
  }

  @override
  Future<Result<DirectoryAccount>> updateAccount(
    String id,
    AccountDraft draft,
  ) async {
    final result = await _remote.updateAccount(
      id,
      DirectoryModels.accountBody(draft),
    );
    return result.fold((json) => Ok(DirectoryModels.account(json)), Err.new);
  }

  @override
  Future<Result<void>> deleteAccount(String id) => _remote.deleteAccount(id);

  @override
  Future<Result<Page<DirectoryAccount>>> accountsByRelationship({
    required String relationshipType,
    int limit = 50,
    int offset = 0,
  }) async {
    final result = await _remote.accountsByRelationship(
      relationshipType: relationshipType,
      limit: limit,
      offset: offset,
    );
    // data envelope has no limit/offset echo; report the page asked.
    return result.fold(
      (json) => Ok(
        Page(
          items: json.nestedList('items').map(DirectoryModels.account).toList(),
          total: json.integer('total') ?? 0,
          limit: limit,
          offset: offset,
        ),
      ),
      Err.new,
    );
  }

  @override
  Future<Result<DirectoryAccount>> setAccountRelationship(
    String id,
    String relationshipType,
  ) async {
    final result = await _remote.patchAccountRelationship(
      id,
      DirectoryModels.relationshipBody(relationshipType),
    );
    return result.fold((json) => Ok(DirectoryModels.account(json)), Err.new);
  }

  @override
  Future<Result<DirectoryContact>> setContactDecisionMaker(
    String id, {
    required bool isDecisionMaker,
    String? decisionRole,
  }) async {
    final result = await _remote.patchContactDecisionMaker(
      id,
      DirectoryModels.decisionMakerBody(
        isDecisionMaker: isDecisionMaker,
        decisionRole: decisionRole,
      ),
    );
    // object-response envelope envelope: the row lives under `data`.
    return result.fold(
      (json) => Ok(DirectoryModels.contact(json.nested('data'))),
      Err.new,
    );
  }

  @override
  Future<Result<List<DirectoryContactPoint>>> contactPoints(
    DirectoryTarget target,
    String ownerId,
  ) async {
    final result = await _remote.contactPoints(target, ownerId);
    return result.fold((json) => Ok(DirectoryModels.pointList(json)), Err.new);
  }

  @override
  Future<Result<DirectoryContactPoint>> createContactPoint(
    DirectoryTarget target,
    String ownerId,
    ContactPointDraft draft,
  ) async {
    final result = await _remote.createContactPoint(
      target,
      ownerId,
      DirectoryModels.pointBody(draft),
    );
    return result.fold((json) => Ok(DirectoryModels.point(json)), Err.new);
  }

  @override
  Future<Result<DirectoryContactPoint>> updateContactPoint(
    DirectoryTarget target,
    String ownerId,
    String pointId, {
    String? value,
    bool? isPrimary,
    bool? doNotContact,
  }) async {
    final result = await _remote.updateContactPoint(target, ownerId, pointId, {
      if (value != null) 'value': value.trim(),
      'is_primary': ?isPrimary,
      'do_not_contact': ?doNotContact,
    });
    return result.fold((json) => Ok(DirectoryModels.point(json)), Err.new);
  }

  @override
  Future<Result<void>> deleteContactPoint(
    DirectoryTarget target,
    String ownerId,
    String pointId,
  ) => _remote.deleteContactPoint(target, ownerId, pointId);

  @override
  Future<Result<BulkEditOutcome>> bulkUpdateAccounts(
    List<String> accountIds, {
    String? city,
    String? countryCode,
    String? industry,
    bool dryRun = false,
  }) async {
    String? clean(String? value) {
      final trimmed = value?.trim();
      return trimmed == null || trimmed.isEmpty ? null : trimmed;
    }

    final result = await _remote.bulkUpdateAccounts({
      'account_ids': accountIds,
      'city': ?clean(city),
      'country_code': ?clean(countryCode),
      'industry': ?clean(industry),
      'dry_run': dryRun,
    });
    return result.fold((json) => Ok(BulkEditOutcome(json)), Err.new);
  }
}
