// Test fixtures only — never shipped as app data.
import 'package:flutter_test/flutter_test.dart';
import 'package:leadtend_app/features/auth/data/models/auth_models.dart';
import 'package:leadtend_app/features/auth/domain/usecases/auth_usecases.dart';

void main() {
  test('parses providers payload', () {
    final providers = AuthModels.providers({
      'providers': [
        {'provider': 'password', 'enabled': true},
        {
          'provider': 'google',
          'enabled': true,
          'start_url': '/api/v1/auth/google/start',
        },
      ],
      'registration_enabled': true,
      'email_verification_required': false,
      'mail_configured': true,
    });
    expect(providers.passwordEnabled, isTrue);
    expect(providers.googleEnabled, isTrue);
    expect(providers.googleStartUrl, '/api/v1/auth/google/start');
    expect(providers.registrationEnabled, isTrue);
  });

  test('parses session + permissions', () {
    final session = AuthModels.session(
      {
        'user': {
          'id': 'u1',
          'email': 'customer@example.com',
          'display_name': 'Test Customer',
          'email_verified': true,
          'has_password': true,
          'created_at': '2026-12-27T00:00:00Z',
        },
        'workspace': {'id': 'w1', 'name': 'Acme', 'slug': 'acme'},
        'role': 'sales_member',
        'role_key': 'customer',
        'role_name': 'Customer',
      },
      {
        'role_key': 'customer',
        'role_name': 'Customer',
        'permissions': [
          {'key': 'orders.view', 'scope': 'own'},
        ],
      },
    );
    expect(session.isCustomer, isTrue);
    expect(session.capabilities.has('orders.view'), isTrue);
    expect(session.capabilities.hasCrmAccess, isFalse);
  });

  test('credential rules', () {
    expect(CredentialRules.emailError('bad'), isNotNull);
    expect(CredentialRules.emailError('a@b.co'), isNull);
    expect(CredentialRules.passwordError('short'), isNotNull);
    expect(CredentialRules.passwordError('long-enough'), isNull);
  });
}
