import 'package:leadtend_app/core/cache/domain/offline_cache.dart';
import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/services/data/datasources/services_remote_datasource.dart';
import 'package:leadtend_app/features/services/data/models/service_models.dart';
import 'package:leadtend_app/features/services/domain/entities/service.dart';
import 'package:leadtend_app/features/services/domain/repositories/services_repository.dart';

/// Public catalog/pricing is published, non-sensitive data, so it is
/// cached in the guest scope and served stale (labelled) offline.
final class ServicesRepositoryImpl implements ServicesRepository {
  const ServicesRepositoryImpl(this._remote, {this._cache});
  final ServicesRemoteDataSource _remote;
  final OfflineCache? _cache;

  @override
  Future<Result<Cached<Page<ServiceOffering>>>> catalog({
    int limit = 200,
    int offset = 0,
  }) {
    return readThroughCache(
      cache: _cache,
      scope: const CacheScope.guest(),
      key: 'services.catalog.$limit.$offset',
      maxAge: CacheTtl.publicCatalog,
      fetch: () => _remote.catalog(limit, offset),
      decode: ServiceModels.page,
    );
  }

  @override
  Future<Result<Cached<ServicePlans>>> plans(String serviceCode) {
    return readThroughCache(
      cache: _cache,
      scope: const CacheScope.guest(),
      key: 'services.plans.$serviceCode',
      maxAge: CacheTtl.publicCatalog,
      fetch: () => _remote.plans(serviceCode),
      decode: ServiceModels.plans,
    );
  }
}
