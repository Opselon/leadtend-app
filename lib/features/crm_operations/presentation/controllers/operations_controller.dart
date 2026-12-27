import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/features/bookings/domain/entities/booking.dart';
import 'package:leadtend_app/features/crm_operations/domain/entities/operations.dart';

final approvalQueueProvider =
    FutureProvider.autoDispose<Page<ApprovalItem>>((ref) async {
  final result = await ref.watch(operationsRepositoryProvider).approvalQueue();
  final page = result.valueOrNull;
  if (page == null) throw result.failureOrNull!;
  return page;
});

final tasksProvider = FutureProvider.autoDispose<Page<CrmTask>>((ref) async {
  final result = await ref.watch(operationsRepositoryProvider).tasks();
  final page = result.valueOrNull;
  if (page == null) throw result.failureOrNull!;
  return page;
});

final teamProvider = FutureProvider.autoDispose<List<JsonRecord>>((ref) async {
  final result = await ref.watch(operationsRepositoryProvider).team();
  final team = result.valueOrNull;
  if (team == null) throw result.failureOrNull!;
  return team;
});

final auditLogsProvider =
    FutureProvider.autoDispose<Page<JsonRecord>>((ref) async {
  final result = await ref.watch(operationsRepositoryProvider).auditLogs();
  final page = result.valueOrNull;
  if (page == null) throw result.failureOrNull!;
  return page;
});

final aiEngineStatusProvider = FutureProvider.autoDispose<JsonMap>((ref) async {
  final result = await ref.watch(operationsRepositoryProvider).aiEngineStatus();
  final status = result.valueOrNull;
  if (status == null) throw result.failureOrNull!;
  return status;
});

final adminBookingsProvider =
    FutureProvider.autoDispose<Page<Booking>>((ref) async {
  final result = await ref.watch(operationsRepositoryProvider).adminBookings();
  final page = result.valueOrNull;
  if (page == null) throw result.failureOrNull!;
  return page;
});

final adminInvoicesProvider =
    FutureProvider.autoDispose<Page<JsonRecord>>((ref) async {
  final result = await ref.watch(operationsRepositoryProvider).adminInvoices();
  final page = result.valueOrNull;
  if (page == null) throw result.failureOrNull!;
  return page;
});

final pricingAdminProvider =
    FutureProvider.autoDispose<Page<JsonRecord>>((ref) async {
  final result = await ref.watch(operationsRepositoryProvider).pricingAdmin();
  final page = result.valueOrNull;
  if (page == null) throw result.failureOrNull!;
  return page;
});
