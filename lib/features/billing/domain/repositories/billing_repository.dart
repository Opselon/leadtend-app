import 'package:leadtend_app/core/cache/domain/offline_cache.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/billing/domain/entities/billing.dart';

abstract interface class BillingRepository {
  /// Own billing; may be served stale from the per-account offline
  /// cache (labelled, portal URL never cached) on network failure.
  Future<Result<Cached<Billing>>> billing();
}
