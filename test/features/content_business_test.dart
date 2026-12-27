import 'package:flutter_test/flutter_test.dart';
import 'package:leadtend_app/core/permissions/capabilities.dart';
import 'package:leadtend_app/features/content_business/domain/content_business_repository.dart';

void main() {
  group('content/business capability gates', () {
    test('content admin is permission-gated, never role-gated', () {
      const staff = Capabilities(
        roleKey: 'manager',
        roleName: 'Manager',
        permissions: [
          GrantedPermission(key: Perm.contentArticlesView, scope: 'all'),
        ],
      );
      expect(staff.hasContentAdmin, isTrue);

      const customer = Capabilities(
        roleKey: 'customer',
        roleName: 'Customer',
        permissions: [
          GrantedPermission(key: Perm.customerBusinessesView, scope: 'own'),
        ],
      );
      expect(customer.hasContentAdmin, isFalse);
      expect(customer.hasBusinesses, isTrue);
    });

    test('no permissions means no content admin', () {
      expect(const Capabilities.none().hasContentAdmin, isFalse);
    });
  });

  group('list response parsing', () {
    test('itemsOf reads the items array and tolerates absence', () {
      expect(
        itemsOf({
          'items': [
            {'id': '1', 'name': 'Acme'},
          ],
          'total': 1,
        }).single['name'],
        'Acme',
      );
      expect(itemsOf(const {}), isEmpty);
      expect(itemsOf(const {'items': 'nope'}), isEmpty);
    });
  });
}
