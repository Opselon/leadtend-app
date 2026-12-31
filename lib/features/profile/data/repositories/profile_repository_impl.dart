import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/profile/data/datasources/profile_remote_datasource.dart';
import 'package:leadtend_app/features/profile/data/models/profile_models.dart';
import 'package:leadtend_app/features/profile/domain/entities/account_security.dart';
import 'package:leadtend_app/features/profile/domain/entities/api_keys.dart';
import 'package:leadtend_app/features/profile/domain/entities/data_rights.dart';
import 'package:leadtend_app/features/profile/domain/entities/developer_insights.dart';
import 'package:leadtend_app/features/profile/domain/entities/mfa.dart';
import 'package:leadtend_app/features/profile/domain/entities/profile.dart';
import 'package:leadtend_app/features/profile/domain/entities/webhooks.dart';
import 'package:leadtend_app/features/profile/domain/repositories/profile_repository.dart';

final class ProfileRepositoryImpl implements ProfileRepository {
  const ProfileRepositoryImpl(this._remote);
  final ProfileRemoteDataSource _remote;

  @override
  Future<Result<CustomerProfile>> profile() async {
    final result = await _remote.profile();
    return result.fold((json) => Ok(ProfileModels.profile(json)), Err.new);
  }

  @override
  Future<Result<CustomerProfile>> update(ProfileInput input) async {
    final result = await _remote.update(input.toJson());
    return result.fold((json) => Ok(ProfileModels.profile(json)), Err.new);
  }

  @override
  Future<Result<IdentityList>> identities() async {
    final result = await _remote.identities();
    return result.fold(
      (json) => Ok(AccountSecurityModels.identities(json)),
      Err.new,
    );
  }

  @override
  Future<Result<void>> unlinkIdentity(String provider) =>
      _remote.unlinkIdentity(provider);

  @override
  Future<Result<ConsentStatus>> consent() async {
    final result = await _remote.consent();
    return result.fold(
      (json) => Ok(AccountSecurityModels.consent(json)),
      Err.new,
    );
  }

  @override
  Future<Result<ConsentStatus>> recordConsent() async {
    final result = await _remote.recordConsent(const {
      'accept_terms': true,
      'accept_privacy': true,
      'accept_license': true,
      'accept_marketing': false,
      'source': 'account_settings',
    });
    return result.fold(
      (json) => Ok(AccountSecurityModels.consent(json)),
      Err.new,
    );
  }

  @override
  Future<Result<ConsentStatus>> recordMarketingConsent(bool granted) async {
    final result = await _remote.recordMarketingConsent(granted);
    return result.fold(
      (json) => Ok(AccountSecurityModels.consent(json)),
      Err.new,
    );
  }

  @override
  Future<Result<DataRightsStatus>> dataRightsStatus() async {
    final result = await _remote.dataRightsStatus();
    return result.fold((json) => Ok(DataRightsModels.status(json)), Err.new);
  }

  @override
  Future<Result<List<int>>> exportData(String scope, String format) =>
      _remote.exportData(scope, format);

  @override
  Future<Result<ErasureRequest>> createErasureRequest(
    String kind,
    String confirmation,
    String? reason,
  ) async {
    final result = await _remote.createErasureRequest({
      'kind': kind,
      'confirmation': confirmation,
      if (reason != null && reason.isNotEmpty) 'reason': reason,
    });
    return result.fold((json) => Ok(DataRightsModels.request(json)), Err.new);
  }

  @override
  Future<Result<ErasureRequest>> cancelErasureRequest(String id) async {
    final result = await _remote.cancelErasureRequest(id);
    return result.fold((json) => Ok(DataRightsModels.request(json)), Err.new);
  }

  @override
  Future<Result<ErasureRequest>> executeErasureRequest(String id) async {
    final result = await _remote.executeErasureRequest(id);
    return result.fold((json) => Ok(DataRightsModels.request(json)), Err.new);
  }

  @override
  Future<Result<ApiKeyList>> apiKeys() async {
    final result = await _remote.apiKeys();
    return result.fold((json) => Ok(ApiKeyModels.list(json)), Err.new);
  }

  @override
  Future<Result<DeveloperDocs>> developerDocs() async {
    final result = await _remote.developerDocs();
    return result.fold(
      (json) => Ok(DeveloperInsightsModels.docs(json)),
      Err.new,
    );
  }

  @override
  Future<Result<DeveloperUsage>> developerUsage({int days = 30}) async {
    final result = await _remote.developerUsage(days: days);
    return result.fold(
      (json) => Ok(DeveloperInsightsModels.usage(json)),
      Err.new,
    );
  }

  @override
  Future<Result<ApiKeySecret>> createApiKey(CreateApiKeyInput input) async {
    final result = await _remote.createApiKey({
      'name': input.name,
      'scopes': input.scopes,
      'expires_in_days': input.expiresInDays,
      'rate_limit_per_minute': input.rateLimitPerMinute,
    });
    return result.fold((json) => Ok(ApiKeyModels.secret(json)), Err.new);
  }

  @override
  Future<Result<ApiKeySecret>> rotateApiKey(String id, int graceHours) async {
    final result = await _remote.rotateApiKey(id, {'grace_hours': graceHours});
    return result.fold((json) => Ok(ApiKeyModels.secret(json)), Err.new);
  }

  @override
  Future<Result<ApiKeyInfo>> revokeApiKey(String id) async {
    final result = await _remote.revokeApiKey(id);
    return result.fold((json) => Ok(ApiKeyModels.key(json)), Err.new);
  }

  @override
  Future<Result<void>> deleteApiKey(String id) => _remote.deleteApiKey(id);

  @override
  Future<Result<WebhookEndpointList>> webhookEndpoints() async {
    final result = await _remote.webhookEndpoints();
    return result.fold((json) => Ok(WebhookModels.list(json)), Err.new);
  }

  @override
  Future<Result<WebhookEndpointSecret>> createWebhookEndpoint(
    CreateWebhookInput input,
  ) async {
    final result = await _remote.createWebhookEndpoint({
      'name': input.name,
      'url': input.url,
      'event_types': input.eventTypes,
    });
    return result.fold((json) => Ok(WebhookModels.secret(json)), Err.new);
  }

  @override
  Future<Result<WebhookEndpoint>> updateWebhookEndpoint(
    String id,
    UpdateWebhookInput input,
  ) async {
    final result = await _remote.updateWebhookEndpoint(id, {
      if (input.name != null) 'name': input.name,
      if (input.url != null) 'url': input.url,
      if (input.eventTypes != null) 'event_types': input.eventTypes,
      if (input.enabled != null) 'enabled': input.enabled,
    });
    return result.fold((json) => Ok(WebhookModels.endpoint(json)), Err.new);
  }

  @override
  Future<Result<void>> deleteWebhookEndpoint(String id) =>
      _remote.deleteWebhookEndpoint(id);

  @override
  Future<Result<WebhookEndpointSecret>> rotateWebhookSecret(
    String id,
    int graceHours,
  ) async {
    final result = await _remote.rotateWebhookSecret(id, {
      'grace_hours': graceHours,
    });
    return result.fold((json) => Ok(WebhookModels.secret(json)), Err.new);
  }

  @override
  Future<Result<WebhookQueued>> testWebhookEndpoint(String id) async {
    final result = await _remote.testWebhookEndpoint(id);
    return result.fold((json) => Ok(WebhookModels.queued(json)), Err.new);
  }

  @override
  Future<Result<WebhookDeliveryList>> webhookDeliveries(
    String endpointId, {
    String? status,
    int offset = 0,
  }) async {
    final result = await _remote.webhookDeliveries(
      endpointId,
      status: status,
      offset: offset,
    );
    return result.fold((json) => Ok(WebhookModels.deliveries(json)), Err.new);
  }

  @override
  Future<Result<WebhookQueued>> replayWebhookDelivery(
    String endpointId,
    String deliveryId,
  ) async {
    final result = await _remote.replayWebhookDelivery(endpointId, deliveryId);
    return result.fold((json) => Ok(WebhookModels.queued(json)), Err.new);
  }

  @override
  Future<Result<MfaStatus>> mfaStatus() async {
    final result = await _remote.mfaStatus();
    return result.fold((json) => Ok(MfaModels.status(json)), Err.new);
  }

  @override
  Future<Result<MfaEnrollment>> mfaEnroll() async {
    final result = await _remote.mfaEnroll();
    return result.fold((json) => Ok(MfaModels.enrollment(json)), Err.new);
  }

  @override
  Future<Result<List<String>>> mfaEnrollVerify(String code) async {
    final result = await _remote.mfaEnrollVerify(code.trim());
    return result.fold((json) => Ok(MfaModels.recoveryCodes(json)), Err.new);
  }

  @override
  Future<Result<void>> mfaDisable({String? password, String? code}) =>
      _remote.mfaDisable({
        if (password != null && password.isNotEmpty) 'password': password,
        if (code != null && code.trim().isNotEmpty) 'code': code.trim(),
      });

  @override
  Future<Result<List<String>>> mfaRegenerateRecoveryCodes({
    String? password,
    String? code,
  }) async {
    final result = await _remote.mfaRecoveryCodes({
      if (password != null && password.isNotEmpty) 'password': password,
      if (code != null && code.trim().isNotEmpty) 'code': code.trim(),
    });
    return result.fold((json) => Ok(MfaModels.recoveryCodes(json)), Err.new);
  }

  @override
  Future<Result<void>> stepUp({String? password, String? code}) async {
    final result = await _remote.stepUp({
      if (password != null && password.isNotEmpty) 'password': password,
      if (code != null && code.isNotEmpty) 'code': code,
    });
    return result.fold((_) => const Ok(null), Err.new);
  }
}
