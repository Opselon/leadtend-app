import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/core/cache/domain/offline_cache.dart';
import 'package:leadtend_app/features/dashboard/domain/entities/customer_dashboard.dart';

final customerDashboardProvider =
    FutureProvider.autoDispose<Cached<CustomerDashboard>>((ref) async {
      final result = await ref.watch(dashboardRepositoryProvider).dashboard();
      final dashboard = result.valueOrNull;
      if (dashboard == null) throw result.failureOrNull!;
      return dashboard;
    });
