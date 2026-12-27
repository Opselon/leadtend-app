import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/cache/domain/offline_cache.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/features/orders/domain/entities/order.dart';

final ordersProvider = FutureProvider.autoDispose<Cached<Page<Order>>>((
  ref,
) async {
  final result = await ref.watch(ordersRepositoryProvider).list(limit: 200);
  final page = result.valueOrNull;
  if (page == null) throw result.failureOrNull!;
  return page;
});

final orderDetailProvider = FutureProvider.autoDispose.family<Order, String>((
  ref,
  id,
) async {
  final result = await ref.watch(ordersRepositoryProvider).get(id);
  final order = result.valueOrNull;
  if (order == null) throw result.failureOrNull!;
  return order;
});
