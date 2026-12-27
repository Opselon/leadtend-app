import 'package:leadtend_app/core/domain/json_record.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/features/auth/domain/entities/session.dart';

/// JSON -> domain mapping for auth payloads.
abstract final class AuthModels {
  static AppUser user(JsonMap json) => AppUser(
        id: json.str('id') ?? '',
        email: json.str('email') ?? '',
        displayName: json.str('display_name') ?? '',
        username: json.str('username'),
        emailVerified: json.boolean('email_verified') ?? false,
        hasPassword: json.boolean('has_password') ?? true,
        createdAt: json.date('created_at'),
      );

  static Workspace workspace(JsonMap json) => Workspace(
        id: json.str('id') ?? '',
        name: json.str('name') ?? '',
        slug: json.str('slug') ?? '',
      );

  static Capabilities capabilities(JsonMap json) {
    final permissions = json
        .nestedList('permissions')
        .map(
          (p) => GrantedPermission(
            key: p.str('key') ?? '',
            scope: p.str('scope') ?? 'own',
          ),
        )
        .where((p) => p.key.isNotEmpty)
        .toList(growable: false);
    return Capabilities(
      roleKey: json.str('role_key') ?? '',
      roleName: json.str('role_name') ?? '',
      permissions: permissions,
    );
  }

  static Session session(JsonMap auth, JsonMap permissions) {
    final caps = capabilities(permissions);
    return Session(
      user: user(auth.nested('user')),
      workspace: workspace(auth.nested('workspace')),
      role: auth.str('role') ?? '',
      roleKey: auth.str('role_key') ?? caps.roleKey,
      roleName: auth.str('role_name') ?? caps.roleName,
      capabilities: caps,
    );
  }

  static AuthProviders providers(JsonMap json) {
    var password = false;
    var google = false;
    String? googleUrl;
    for (final provider in json.nestedList('providers')) {
      final enabled = provider.boolean('enabled') ?? false;
      switch (provider.str('provider')) {
        case 'password':
          password = enabled;
        case 'google':
          google = enabled;
          googleUrl = provider.str('start_url');
      }
    }
    return AuthProviders(
      passwordEnabled: password,
      googleEnabled: google,
      googleStartUrl: googleUrl,
      registrationEnabled: json.boolean('registration_enabled') ?? false,
      emailVerificationRequired:
          json.boolean('email_verification_required') ?? false,
      mailConfigured: json.boolean('mail_configured') ?? false,
    );
  }

  static UserSessionInfo sessionInfo(JsonMap json) => UserSessionInfo(
        id: json.str('id') ?? '',
        workspaceName: json.str('workspace_name') ?? '',
        createdAt: json.date('created_at'),
        expiresAt: json.date('expires_at'),
        current: json.boolean('current') ?? false,
        userAgent: json.str('user_agent'),
      );
}
