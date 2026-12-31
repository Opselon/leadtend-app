import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/network/api_client.dart';

/// Remote datasource: the only place auth endpoint paths live.
final class AuthRemoteDataSource {
  const AuthRemoteDataSource(this._api);
  final ApiClient _api;

  Future<Result<JsonMap>> providers() => _api.getMap('/api/v1/auth/providers');

  Future<Result<JsonMap>> login(String identifier, String password) =>
      _api.postMap(
        '/api/v1/auth/login',
        body: {'identifier': identifier, 'password': password},
      );

  /// Second-factor completion: the challenge travels in the
  /// HttpOnly `mfa_challenge` cookie set by [login]; only the
  /// code is posted.
  Future<Result<JsonMap>> loginMfa(String code) =>
      _api.postMap('/api/v1/auth/login/mfa', body: {'code': code});

  /// Native Google sign-in start URL (backend ADR 0064): opened in
  /// the system browser — never an in-app webview, which Google
  /// OAuth forbids. `client=app` tells the backend to redirect back
  /// to the app deep link with a one-time code bound to this PKCE
  /// S256 [codeChallenge].
  Uri googleStartUri(String codeChallenge) => Uri.parse(_api.baseUrl)
      .resolve('/api/v1/auth/google/start')
      .replace(
        queryParameters: {'client': 'app', 'code_challenge': codeChallenge},
      );

  /// Exchanges the deep-link one-time [code] plus the PKCE
  /// [codeVerifier] for the same login response shape as [login];
  /// the session (or MFA challenge) cookie arrives via Set-Cookie
  /// and is captured by the API client exactly like password login.
  Future<Result<JsonMap>> exchangeGoogleCode({
    required String code,
    required String codeVerifier,
  }) => _api.postMap(
    '/api/v1/auth/google/exchange',
    body: {'code': code, 'code_verifier': codeVerifier},
  );

  Future<Result<JsonMap>> register(JsonMap body) =>
      _api.postMap('/api/v1/auth/register', body: body);

  Future<Result<JsonMap>> acceptInvitation(JsonMap body) =>
      _api.postMap('/api/v1/auth/invitations/accept', body: body);

  Future<Result<JsonMap>> me() => _api.getMap('/api/v1/auth/me');

  Future<Result<JsonMap>> myPermissions() =>
      _api.getMap('/api/v1/permissions/me');

  Future<Result<void>> logout() => _api.postVoid('/api/v1/auth/logout');

  Future<Result<void>> logoutAll() => _api.postVoid('/api/v1/auth/logout-all');

  Future<Result<JsonMap>> sessions() => _api.getMap('/api/v1/auth/sessions');

  Future<Result<void>> revokeSession(String id) =>
      _api.deleteVoid('/api/v1/auth/sessions/$id');

  Future<Result<void>> changePassword(JsonMap body) =>
      _api.postVoid('/api/v1/auth/password/change', body: body);

  Future<Result<void>> requestPasswordReset(String email) => _api.postVoid(
    '/api/v1/auth/password/reset-request',
    body: {'email': email},
  );

  Future<Result<void>> resetPassword(String token, String newPassword) =>
      _api.postVoid(
        '/api/v1/auth/password/reset',
        body: {'token': token, 'new_password': newPassword},
      );

  Future<Result<void>> verifyEmail(String token) =>
      _api.postVoid('/api/v1/auth/email/verify', body: {'token': token});

  Future<Result<void>> resendVerification(String email) =>
      _api.postVoid('/api/v1/auth/email/resend', body: {'email': email});

  Future<Result<JsonMap>> workspaces() => _api.getMap('/api/v1/workspaces');

  Future<Result<JsonMap>> createWorkspace(String name, String? slug) =>
      _api.postMap(
        '/api/v1/workspaces',
        body: {
          'name': name.trim(),
          if (slug != null && slug.trim().isNotEmpty) 'slug': slug.trim(),
        },
      );

  Future<Result<JsonMap>> switchWorkspace(String workspaceId) => _api.postMap(
    '/api/v1/auth/workspace',
    body: {'workspace_id': workspaceId},
  );

  Future<void> clearLocalSession() => _api.clearSession();
}
