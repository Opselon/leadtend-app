import 'package:flutter_test/flutter_test.dart';
import 'package:leadtend_app/core/domain/value_objects.dart';

void main() {
  test('Money equality by value, minor units', () {
    expect(const Money(minorUnits: 59000), Money.fromMinor(59000));
    expect(const Money(minorUnits: 100).majorUnits, 1.0);
    expect(
      const Money(minorUnits: 100) + const Money(minorUnits: 250),
      const Money(minorUnits: 350),
    );
  });

  test('EmailAddress validates and normalizes', () {
    expect(EmailAddress.tryParse('  A@B.co ')?.value, 'a@b.co');
    expect(EmailAddress.tryParse('not-an-email'), isNull);
    expect(EmailAddress.tryParse(null), isNull);
  });

  test('EntityId rejects empty', () {
    expect(EntityId.tryParse(' abc ')?.value, 'abc');
    expect(EntityId.tryParse('  '), isNull);
  });
}
