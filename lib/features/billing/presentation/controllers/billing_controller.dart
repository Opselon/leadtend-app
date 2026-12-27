import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/cache/domain/offline_cache.dart';
import 'package:leadtend_app/features/billing/domain/entities/billing.dart';

final billingProvider = FutureProvider.autoDispose<Cached<Billing>>((
  ref,
) async {
  final result = await ref.watch(billingRepositoryProvider).billing();
  final billing = result.valueOrNull;
  if (billing == null) throw result.failureOrNull!;
  return billing;
});
