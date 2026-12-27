import 'package:leadtend_app/core/cache/domain/offline_cache.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/services/domain/entities/service.dart';

abstract interface class ServicesRepository {
  /// Public catalog; may be served stale from the offline cache
  /// (labelled via [Cached.isStale]) when the network fails.
  Future<Result<Cached<Page<ServiceOffering>>>> catalog({
    int limit = 200,
    int offset = 0,
  });
  Future<Result<Cached<ServicePlans>>> plans(String serviceCode);
}
