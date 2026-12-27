import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/features/support/domain/entities/support.dart';

final supportChannelsProvider = FutureProvider.autoDispose<SupportChannels>((
  ref,
) async {
  final result = await ref.watch(supportRepositoryProvider).channels();
  final channels = result.valueOrNull;
  if (channels == null) throw result.failureOrNull!;
  return channels;
});

final legalDocumentsProvider =
    FutureProvider.autoDispose<
      ({String version, List<LegalDocumentSummary> documents})
    >((ref) async {
      final result = await ref
          .watch(supportRepositoryProvider)
          .legalDocuments();
      final documents = result.valueOrNull;
      if (documents == null) throw result.failureOrNull!;
      return documents;
    });

final legalDocumentProvider = FutureProvider.autoDispose
    .family<LegalDocument, String>((ref, key) async {
      final result = await ref
          .watch(supportRepositoryProvider)
          .legalDocument(key);
      final document = result.valueOrNull;
      if (document == null) throw result.failureOrNull!;
      return document;
    });
