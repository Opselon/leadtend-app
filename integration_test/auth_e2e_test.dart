// Authenticated E2E against a LOCAL LeadTend backend (never production).
//
// Proven at HTTP level by tool/e2e_local_backend.sh (see docs/E2E.md).
// This test exercises the app's own ApiClient + AuthRepository against the
// same local backend. It is skipped unless all defines are provided:
//
//   flutter test integration_test/auth_e2e_test.dart -d <device> \
//     --dart-define=LEADTEND_E2E_BASE_URL=http://10.0.2.2:18080 \
//     --dart-define=LEADTEND_E2E_STAFF_IDENTIFIER=admin \
//     --dart-define=LEADTEND_E2E_STAFF_PASSWORD=<local-only password>
//
// The staff account must exist only in the throwaway local database
// (bootstrapped owner). Never point this at https://leadtend.tech:
// it registers a customer account.
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:leadtend_app/core/errors/failure.dart';
import 'package:leadtend_app/core/network/api_client.dart';
import 'package:leadtend_app/core/storage/secure_cookie_store.dart';
import 'package:leadtend_app/features/auth/data/datasources/auth_remote_datasource.dart';
import 'package:leadtend_app/features/auth/data/repositories/auth_repository_impl.dart';
import 'package:leadtend_app/features/auth/domain/entities/session.dart';

const _baseUrl = String.fromEnvironment('LEADTEND_E2E_BASE_URL');
const _staffId = String.fromEnvironment('LEADTEND_E2E_STAFF_IDENTIFIER');
const _staffPassword = String.fromEnvironment('LEADTEND_E2E_STAFF_PASSWORD');

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  final configured =
      _baseUrl.isNotEmpty && _staffId.isNotEmpty && _staffPassword.isNotEmpty;

  test(
    'customer session is own-data only; staff session unlocks CRM',
    () async {
      expect(
        _baseUrl.contains('leadtend.tech'),
        isFalse,
        reason: 'E2E must never run against production',
      );
      final api = ApiClient(
        cookieStore: SecureCookieStore(),
        baseUrl: _baseUrl,
      );
      final auth = AuthRepositoryImpl(AuthRemoteDataSource(api));
      await api.clearSession();

      // Register a fresh customer in the throwaway local DB.
      final stamp = DateTime.now().millisecondsSinceEpoch;
      final registered = await auth.register(
        email: 'e2e-$stamp@e2e.local',
        password: 'E2e-local-only-$stamp!',
        displayName: 'E2E Customer',
        acceptTerms: true,
        acceptPrivacy: true,
        acceptLicense: true,
        acceptMarketing: false,
      );
      final customer = registered.valueOrNull?.session;
      expect(customer, isNotNull, reason: '${registered.failureOrNull}');
      expect(customer!.roleKey, 'customer');
      expect(customer.capabilities.hasCrmAccess, isFalse);
      expect(customer.capabilities.has('leads.view'), isFalse);

      // Own data OK, staff endpoint forbidden.
      final profile = await api.getMap('/api/v1/customer/profile');
      expect(profile.isOk, isTrue, reason: '${profile.failureOrNull}');
      final leads = await api.getMap('/api/v1/leads');
      expect(leads.isOk, isFalse);
      expect(leads.failureOrNull, isA<ForbiddenFailure>());

      // Logout really ends the session.
      final out = await auth.logout();
      expect(out.isOk, isTrue, reason: '${out.failureOrNull}');
      final meAfterLogout = await api.getMap('/api/v1/auth/me');
      expect(meAfterLogout.isOk, isFalse);
      expect(meAfterLogout.failureOrNull, isA<UnauthorizedFailure>());

      // Staff/owner session unlocks CRM by permission.
      final staffLogin = await auth.login(_staffId, _staffPassword);
      final staff = switch (staffLogin.valueOrNull) {
        LoginSignedIn(:final session) => session,
        _ => null,
      };
      expect(staff, isNotNull, reason: '${staffLogin.failureOrNull}');
      expect(staff!.capabilities.hasCrmAccess, isTrue);
      expect(staff.capabilities.has('leads.view'), isTrue);
      final staffLeads = await api.getMap('/api/v1/leads');
      expect(staffLeads.isOk, isTrue, reason: '${staffLeads.failureOrNull}');
      await auth.logout();
    },
    skip: !configured,
  );
}
