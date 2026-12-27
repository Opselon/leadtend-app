import 'package:flutter_test/flutter_test.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';

void main() {
  test('customer capabilities have no CRM access', () {
    const caps = Capabilities(
      roleKey: 'customer',
      roleName: 'Customer',
      permissions: [
        GrantedPermission(key: Perm.ordersView, scope: 'own'),
        GrantedPermission(key: Perm.customerProfileView, scope: 'own'),
        GrantedPermission(key: Perm.customerBillingView, scope: 'own'),
      ],
    );
    expect(caps.isCustomer, isTrue);
    expect(caps.hasCrmAccess, isFalse);
    expect(caps.has(Perm.leadsView), isFalse);
    expect(caps.scopeOf(Perm.ordersView), 'own');
  });

  test('staff capabilities unlock CRM by permission only', () {
    const caps = Capabilities(
      roleKey: 'admin',
      roleName: 'Admin',
      permissions: [
        GrantedPermission(key: Perm.dashboardView, scope: 'all'),
        GrantedPermission(key: Perm.leadsView, scope: 'all'),
      ],
    );
    expect(caps.hasCrmAccess, isTrue);
    expect(caps.hasAny(const [Perm.analyticsView, Perm.leadsView]), isTrue);
    expect(caps.scopeOf(Perm.analyticsView), isNull);
  });

  test('empty capabilities deny everything', () {
    const caps = Capabilities.none();
    expect(caps.has(Perm.ordersView), isFalse);
    expect(caps.hasCrmAccess, isFalse);
  });
}
