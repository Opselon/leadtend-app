import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/cache/domain/offline_cache.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/features/services/domain/entities/service.dart';

final catalogProvider =
    FutureProvider.autoDispose<Cached<Page<ServiceOffering>>>((ref) async {
      final result = await ref.watch(servicesRepositoryProvider).catalog();
      final page = result.valueOrNull;
      if (page == null) throw result.failureOrNull!;
      return page;
    });

final servicePlansProvider = FutureProvider.autoDispose
    .family<Cached<ServicePlans>, String>((ref, serviceCode) async {
      final result = await ref
          .watch(servicesRepositoryProvider)
          .plans(serviceCode);
      final plans = result.valueOrNull;
      if (plans == null) throw result.failureOrNull!;
      return plans;
    });
