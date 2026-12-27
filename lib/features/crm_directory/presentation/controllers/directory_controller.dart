import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/crm_directory/domain/entities/directory.dart';

/// Search query per directory segment. Providers below are only watched
/// by pages after the matching view permission check, so a session
/// without contacts.view/accounts.view fetches nothing.
final class SearchQuery extends Notifier<String> {
  @override
  String build() => '';
  void set(String value) => state = value;
}

final contactSearchProvider = NotifierProvider<SearchQuery, String>(
  SearchQuery.new,
);
final accountSearchProvider = NotifierProvider<SearchQuery, String>(
  SearchQuery.new,
);

final contactsProvider = FutureProvider<Page<DirectoryContact>>((ref) async {
  final search = ref.watch(contactSearchProvider);
  final result = await ref
      .watch(directoryRepositoryProvider)
      .contacts(search: search.isEmpty ? null : search);
  return result.fold((page) => page, (failure) => throw failure);
});

final accountsProvider = FutureProvider<Page<DirectoryAccount>>((ref) async {
  final search = ref.watch(accountSearchProvider);
  final result = await ref
      .watch(directoryRepositoryProvider)
      .accounts(search: search.isEmpty ? null : search);
  return result.fold((page) => page, (failure) => throw failure);
});

final contactDetailProvider = FutureProvider.family<DirectoryContact, String>((
  ref,
  id,
) async {
  final result = await ref.watch(directoryRepositoryProvider).contact(id);
  return result.fold((contact) => contact, (failure) => throw failure);
});

final accountDetailProvider = FutureProvider.family<DirectoryAccount, String>((
  ref,
  id,
) async {
  final result = await ref.watch(directoryRepositoryProvider).account(id);
  return result.fold((account) => account, (failure) => throw failure);
});

/// Contacts belonging to one account (real `account_id` filter).
final accountContactsProvider =
    FutureProvider.family<Page<DirectoryContact>, String>((
      ref,
      accountId,
    ) async {
      final result = await ref
          .watch(directoryRepositoryProvider)
          .contacts(accountId: accountId);
      return result.fold((page) => page, (failure) => throw failure);
    });

/// Contact points for one owner. Watched only when the session holds
/// `fields.lead.contact.view` (values are contact-field data).
final contactPointsProvider =
    FutureProvider.family<
      List<DirectoryContactPoint>,
      (DirectoryTarget, String)
    >((ref, key) async {
      final result = await ref
          .watch(directoryRepositoryProvider)
          .contactPoints(key.$1, key.$2);
      return result.fold((points) => points, (failure) => throw failure);
    });

/// Unwraps a thrown [Failure] from the providers above for ErrorState.
Failure asFailure(Object error) => error is Failure
    ? error
    : const ServerFailure('Something went wrong. Please try again.');
