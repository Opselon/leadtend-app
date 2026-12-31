import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/features/auth/data/datasources/auth_remote_datasource.dart';
import 'package:leadtend_app/features/auth/data/datasources/google_pkce.dart';
import 'package:leadtend_app/features/auth/data/datasources/pending_google_sign_in_store.dart';
import 'package:leadtend_app/features/auth/data/models/auth_models.dart';
import 'package:leadtend_app/features/auth/domain/entities/google_sign_in.dart';
import 'package:leadtend_app/features/auth/domain/entities/session.dart';
import 'package:leadtend_app/features/auth/domain/repositories/auth_repository.dart';

final class AuthRepositoryImpl implements AuthRepository {
  AuthRepositoryImpl(
    this._remote, {
    PendingGoogleSignInStore? pendingGoogleStore,
    PkcePair Function()? pkceGenerator,
  }) : _pendingGoogle = pendingGoogleStore ?? PendingGoogleSignInStore(),
       _pkceGenerator = pkceGenerator ?? generatePkcePair;
  final AuthRemoteDataSource _remote;
  final PendingGoogleSignInStore _pendingGoogle;
  final PkcePair Function() _pkceGenerator;

  Future<Result<Session>> _sessionFrom(Result<JsonMap> auth) async {
    final authJson = auth.valueOrNull;
    if (authJson == null) return Err(auth.failureOrNull!);
    final permissions = await _remote.myPermissions();
    // Permissions are required for gating; if that call fails we still
    // return the session with no capabilities (UI shows the safe subset)
    // rather than pretending the user is signed out.
    return Ok(
      AuthModels.session(authJson, permissions.valueOrNull ?? const {}),
    );
  }

  @override
  Future<Result<AuthProviders>> providers() async {
    final result = await _remote.providers();
    return result.fold((json) => Ok(AuthModels.providers(json)), Err.new);
  }

  /// Shared first-factor mapping: password login and the Google
  /// code exchange return the same shape.
  Future<Result<LoginOutcome>> _loginOutcome(Result<JsonMap> result) async {
    final json = result.valueOrNull;
    if (json == null) return Err(result.failureOrNull!);
    if (json.boolean('mfa_required') ?? false) {
      // No session yet: the challenge cookie is already stored by
      // the API client; identity fields are absent by design.
      return const Ok(LoginMfaRequired());
    }
    final session = await _sessionFrom(Ok(json));
    return session.fold((s) => Ok(LoginSignedIn(s)), Err.new);
  }

  @override
  Future<Result<LoginOutcome>> login(
    String identifier,
    String password,
  ) async => _loginOutcome(await _remote.login(identifier, password));

  @override
  Future<Result<Session>> completeMfaLogin(String code) async =>
      _sessionFrom(await _remote.loginMfa(code.trim()));

  @override
  Future<Result<Uri>> beginGoogleSignIn() async {
    final pair = _pkceGenerator();
    try {
      await _pendingGoogle.save(pair.verifier);
    } on Object {
      // Without the persisted verifier the deep-link code could
      // never be exchanged; fail before opening the browser.
      return const Err(
        UnknownFailure(
          'Could not start Google sign-in on this device. '
          'Please sign in with your email and password.',
        ),
      );
    }
    return Ok(_remote.googleStartUri(pair.challenge));
  }

  @override
  Future<Result<LoginOutcome>> exchangeGoogleCode(String code) async {
    final verifier = await _pendingGoogle.read();
    if (verifier == null) {
      // No flow started by this app: never exchange (spoof/stale).
      return const Err(ValidationFailure(googleSignInUnverifiedMessage));
    }
    // Single attempt: the code is single-use, so the verifier is
    // cleared whatever the exchange outcome is.
    await _pendingGoogle.clear();
    return _loginOutcome(
      await _remote.exchangeGoogleCode(
        code: code.trim(),
        codeVerifier: verifier,
      ),
    );
  }

  @override
  Future<bool> hasPendingGoogleSignIn() async =>
      await _pendingGoogle.read() != null;

  @override
  Future<void> discardPendingGoogleSignIn() => _pendingGoogle.clear();

  @override
  Future<Result<RegisterOutcome>> register({
    required String email,
    required String password,
    required String displayName,
    String? workspaceName,
    required bool acceptTerms,
    required bool acceptPrivacy,
    required bool acceptLicense,
    required bool acceptMarketing,
  }) async {
    final result = await _remote.register({
      'email': email.trim(),
      'password': password,
      'display_name': displayName.trim(),
      if (workspaceName != null && workspaceName.trim().isNotEmpty)
        'workspace_name': workspaceName.trim(),
      'accept_terms': acceptTerms,
      'accept_privacy': acceptPrivacy,
      'accept_license': acceptLicense,
      'accept_marketing': acceptMarketing,
    });
    final json = result.valueOrNull;
    if (json == null) return Err(result.failureOrNull!);
    final verificationRequired = json.boolean('verification_required') ?? false;
    Session? session;
    if (!verificationRequired) {
      session = (await _sessionFrom(Ok(json))).valueOrNull;
    }
    return Ok(
      RegisterOutcome(
        verificationRequired: verificationRequired,
        emailDelivery: json.str('email_delivery') ?? 'unknown',
        session: session,
      ),
    );
  }

  @override
  Future<Result<Session>> acceptInvitation({
    required String token,
    String? displayName,
    String? password,
    required bool acceptTerms,
    required bool acceptPrivacy,
    required bool acceptLicense,
    required bool acceptMarketing,
  }) async => _sessionFrom(
    await _remote.acceptInvitation({
      'token': token.trim(),
      if (displayName != null && displayName.trim().isNotEmpty)
        'display_name': displayName.trim(),
      if (password != null && password.isNotEmpty) 'password': password,
      'accept_terms': acceptTerms,
      'accept_privacy': acceptPrivacy,
      'accept_license': acceptLicense,
      'accept_marketing': acceptMarketing,
    }),
  );

  @override
  Future<Result<Session>> currentSession() async =>
      _sessionFrom(await _remote.me());

  @override
  Future<Result<void>> logout() async {
    final result = await _remote.logout();
    await _remote.clearLocalSession();
    return result;
  }

  @override
  Future<Result<void>> logoutAll() async {
    final result = await _remote.logoutAll();
    await _remote.clearLocalSession();
    return result;
  }

  @override
  Future<Result<List<UserSessionInfo>>> sessions() async {
    final result = await _remote.sessions();
    return result.fold(
      (json) => Ok(
        json
            .nestedList('sessions')
            .map(AuthModels.sessionInfo)
            .toList(growable: false),
      ),
      Err.new,
    );
  }

  @override
  Future<Result<void>> revokeSession(String id) => _remote.revokeSession(id);

  @override
  Future<Result<void>> changePassword({
    String? currentPassword,
    required String newPassword,
  }) => _remote.changePassword({
    if (currentPassword != null && currentPassword.isNotEmpty)
      'current_password': currentPassword,
    'new_password': newPassword,
  });

  @override
  Future<Result<void>> requestPasswordReset(String email) =>
      _remote.requestPasswordReset(email.trim());

  @override
  Future<Result<void>> resetPassword(String token, String newPassword) =>
      _remote.resetPassword(token.trim(), newPassword);

  @override
  Future<Result<void>> verifyEmail(String token) =>
      _remote.verifyEmail(token.trim());

  @override
  Future<Result<void>> resendVerification(String email) =>
      _remote.resendVerification(email.trim());

  @override
  Future<Result<List<Workspace>>> workspaces() async {
    final result = await _remote.workspaces();
    return result.fold(
      (json) => Ok(
        json
            .nestedList('workspaces')
            .map((entry) {
              // Membership DTO wraps the workspace; tolerate both shapes.
              final nested = entry.nested('workspace');
              return AuthModels.workspace(nested.isEmpty ? entry : nested);
            })
            .where((w) => w.id.isNotEmpty)
            .toList(growable: false),
      ),
      Err.new,
    );
  }

  @override
  Future<Result<Workspace>> createWorkspace({
    required String name,
    String? slug,
  }) async {
    final result = await _remote.createWorkspace(name, slug);
    return result.fold((json) {
      // Membership DTO wraps the workspace; tolerate both shapes.
      final nested = json.nested('workspace');
      final workspace = AuthModels.workspace(nested.isEmpty ? json : nested);
      if (workspace.id.isEmpty) {
        return const Err(
          UnknownFailure(
            'The server created the workspace but returned no '
            'workspace id. Refresh to see it in the list.',
          ),
        );
      }
      return Ok(workspace);
    }, Err.new);
  }

  @override
  Future<Result<Session>> switchWorkspace(String workspaceId) async =>
      _sessionFrom(await _remote.switchWorkspace(workspaceId));
}
