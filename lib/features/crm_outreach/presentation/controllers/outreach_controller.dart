import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/crm_outreach/domain/entities/outreach.dart';

/// Providers are only watched after the outreach.view check, so a
/// session without the permission fetches nothing.
final class QueueStatusNotifier extends Notifier<String?> {
  @override
  String? build() => null;
  void set(String? status) => state = status;
}

final queueStatusProvider = NotifierProvider<QueueStatusNotifier, String?>(
  QueueStatusNotifier.new,
);

final class OutreachLimitNotifier extends Notifier<int> {
  @override
  int build() => 50;
  void loadMore() => state += 50;
}

final queueLimitProvider = NotifierProvider<OutreachLimitNotifier, int>(
  OutreachLimitNotifier.new,
);
final suppressionsLimitProvider = NotifierProvider<OutreachLimitNotifier, int>(
  OutreachLimitNotifier.new,
);

final outreachQueueProvider = FutureProvider<OutreachQueuePage>((ref) async {
  final status = ref.watch(queueStatusProvider);
  final limit = ref.watch(queueLimitProvider);
  final result = await ref
      .watch(outreachRepositoryProvider)
      .queue(status: status, limit: limit);
  return result.fold((page) => page, (failure) => throw failure);
});

final firstBatchProvider = FutureProvider<FirstBatch>((ref) async {
  final result = await ref.watch(outreachRepositoryProvider).firstBatch();
  return result.fold((batch) => batch, (failure) => throw failure);
});

final outreachSettingsProvider = FutureProvider<OutreachSettings>((ref) async {
  final result = await ref.watch(outreachRepositoryProvider).settings();
  return result.fold((settings) => settings, (failure) => throw failure);
});

final suppressionsProvider = FutureProvider<Page<Suppression>>((ref) async {
  final limit = ref.watch(suppressionsLimitProvider);
  final result = await ref
      .watch(outreachRepositoryProvider)
      .suppressions(limit: limit);
  return result.fold((page) => page, (failure) => throw failure);
});

Failure outreachFailure(Object error) => error is Failure
    ? error
    : const ServerFailure('Something went wrong. Please try again.');
