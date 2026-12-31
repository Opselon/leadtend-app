import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:leadtend_app/app/di.dart';
import 'package:leadtend_app/features/profile/domain/entities/account_security.dart';
import 'package:leadtend_app/features/profile/domain/entities/api_keys.dart';
import 'package:leadtend_app/features/profile/domain/entities/data_rights.dart';
import 'package:leadtend_app/features/profile/domain/entities/developer_insights.dart';
import 'package:leadtend_app/features/profile/domain/entities/mfa.dart';
import 'package:leadtend_app/features/profile/domain/entities/profile.dart';
import 'package:leadtend_app/features/profile/domain/entities/webhooks.dart';

final profileProvider = FutureProvider.autoDispose<CustomerProfile>((
  ref,
) async {
  final result = await ref.watch(profileRepositoryProvider).profile();
  final profile = result.valueOrNull;
  if (profile == null) throw result.failureOrNull!;
  return profile;
});

final identitiesProvider = FutureProvider.autoDispose<IdentityList>((
  ref,
) async {
  final result = await ref.watch(profileRepositoryProvider).identities();
  final value = result.valueOrNull;
  if (value == null) throw result.failureOrNull!;
  return value;
});

final consentProvider = FutureProvider.autoDispose<ConsentStatus>((ref) async {
  final result = await ref.watch(profileRepositoryProvider).consent();
  final value = result.valueOrNull;
  if (value == null) throw result.failureOrNull!;
  return value;
});

final dataRightsStatusProvider = FutureProvider.autoDispose<DataRightsStatus>((
  ref,
) async {
  final result = await ref.watch(profileRepositoryProvider).dataRightsStatus();
  final value = result.valueOrNull;
  if (value == null) throw result.failureOrNull!;
  return value;
});

/// Workspace API keys (metadata only). Watched only when the
/// session holds `developer.view`; nothing is fetched without it.
final apiKeysProvider = FutureProvider.autoDispose<ApiKeyList>((ref) async {
  final result = await ref.watch(profileRepositoryProvider).apiKeys();
  final value = result.valueOrNull;
  if (value == null) throw result.failureOrNull!;
  return value;
});

/// Server-generated developer documentation. Watched only when
/// the session holds `developer.view`; nothing is fetched
/// without it. Live-only, never cached.
final developerDocsProvider = FutureProvider.autoDispose<DeveloperDocs>((
  ref,
) async {
  final result = await ref.watch(profileRepositoryProvider).developerDocs();
  final value = result.valueOrNull;
  if (value == null) throw result.failureOrNull!;
  return value;
});

/// Per-key usage metering keyed by window days (1..90). Watched
/// only with `developer.view`; live-only, never cached.
final developerUsageProvider = FutureProvider.autoDispose
    .family<DeveloperUsage, int>((ref, days) async {
      final result = await ref
          .watch(profileRepositoryProvider)
          .developerUsage(days: days);
      final value = result.valueOrNull;
      if (value == null) throw result.failureOrNull!;
      return value;
    });

/// Caller's two-factor state. Authenticated-only server-side
/// (own account), so it is fetched for every signed-in session.
final mfaStatusProvider = FutureProvider.autoDispose<MfaStatus>((ref) async {
  final result = await ref.watch(profileRepositoryProvider).mfaStatus();
  final value = result.valueOrNull;
  if (value == null) throw result.failureOrNull!;
  return value;
});

/// Workspace webhook endpoints. Watched only when the session
/// holds `developer.view`; nothing is fetched without it.
final webhookEndpointsProvider =
    FutureProvider.autoDispose<WebhookEndpointList>((ref) async {
      final result = await ref
          .watch(profileRepositoryProvider)
          .webhookEndpoints();
      final value = result.valueOrNull;
      if (value == null) throw result.failureOrNull!;
      return value;
    });

/// Delivery log for one endpoint, optionally status-filtered.
/// Key is `(endpointId, status)` with status null for all.
final webhookDeliveriesProvider = FutureProvider.autoDispose
    .family<WebhookDeliveryList, (String, String?)>((ref, key) async {
      final result = await ref
          .watch(profileRepositoryProvider)
          .webhookDeliveries(key.$1, status: key.$2);
      final value = result.valueOrNull;
      if (value == null) throw result.failureOrNull!;
      return value;
    });
