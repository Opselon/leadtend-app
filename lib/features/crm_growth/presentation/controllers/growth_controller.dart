import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/crm_growth/domain/entities/growth.dart';

/// Providers are only watched by pages after the matching view
/// permission check, so a session without the permission fetches
/// nothing. Failures surface immediately (no silent retry storm).
final class SubmissionFilter {
  const SubmissionFilter({this.status, this.search = ''});
  final String? status;
  final String search;

  SubmissionFilter copyWith({
    String? status,
    bool clearStatus = false,
    String? search,
  }) => SubmissionFilter(
    status: clearStatus ? null : (status ?? this.status),
    search: search ?? this.search,
  );
}

final class SubmissionFilterNotifier extends Notifier<SubmissionFilter> {
  @override
  SubmissionFilter build() => const SubmissionFilter();
  void setStatus(String? status) =>
      state = state.copyWith(status: status, clearStatus: status == null);
  void setSearch(String search) => state = state.copyWith(search: search);
}

final submissionFilterProvider =
    NotifierProvider<SubmissionFilterNotifier, SubmissionFilter>(
      SubmissionFilterNotifier.new,
    );

/// Page size grows by 50 per "Load more" (review PR #56: lists must
/// expose entries beyond the first page).
final class PageLimitNotifier extends Notifier<int> {
  @override
  int build() => 50;
  void loadMore() => state += 50;
}

final submissionsLimitProvider = NotifierProvider<PageLimitNotifier, int>(
  PageLimitNotifier.new,
);
final segmentsLimitProvider = NotifierProvider<PageLimitNotifier, int>(
  PageLimitNotifier.new,
);

final submissionsProvider = FutureProvider<Page<ContactSubmission>>((
  ref,
) async {
  final filter = ref.watch(submissionFilterProvider);
  final limit = ref.watch(submissionsLimitProvider);
  final result = await ref
      .watch(growthRepositoryProvider)
      .submissions(
        status: filter.status,
        search: filter.search.isEmpty ? null : filter.search,
        limit: limit,
      );
  return result.fold((page) => page, (failure) => throw failure);
});

final submissionDetailProvider =
    FutureProvider.family<ContactSubmission, String>((ref, id) async {
      final result = await ref.watch(growthRepositoryProvider).submission(id);
      return result.fold((item) => item, (failure) => throw failure);
    });

final segmentsProvider = FutureProvider<Page<SavedSegment>>((ref) async {
  final limit = ref.watch(segmentsLimitProvider);
  final result = await ref
      .watch(growthRepositoryProvider)
      .segments(limit: limit);
  return result.fold((page) => page, (failure) => throw failure);
});

final segmentDetailProvider = FutureProvider.family<SavedSegment, String>((
  ref,
  id,
) async {
  final result = await ref.watch(growthRepositoryProvider).segment(id);
  return result.fold((item) => item, (failure) => throw failure);
});

final class SenderChannelNotifier extends Notifier<String?> {
  @override
  String? build() => null;
  void set(String? channel) => state = channel;
}

final senderChannelProvider = NotifierProvider<SenderChannelNotifier, String?>(
  SenderChannelNotifier.new,
);

final senderProfilesProvider = FutureProvider<List<SenderProfile>>((ref) async {
  final channel = ref.watch(senderChannelProvider);
  final result = await ref
      .watch(growthRepositoryProvider)
      .senderProfiles(channel: channel);
  return result.fold((items) => items, (failure) => throw failure);
});

/// Unwraps a thrown [Failure] from the providers above for ErrorState.
Failure growthFailure(Object error) => error is Failure
    ? error
    : const ServerFailure('Something went wrong. Please try again.');
