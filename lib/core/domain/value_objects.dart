/// Shared value objects (DDD): immutable, equality by value, validation
/// inside the type so invalid state is unrepresentable in domain code.
library;

/// Money in minor units (cents) with an ISO currency code. Never a double.
final class Money {
  const Money({required this.minorUnits, this.currency = 'USD'});

  factory Money.fromMinor(int? minor, {String currency = 'USD'}) =>
      Money(minorUnits: minor ?? 0, currency: currency);

  final int minorUnits;
  final String currency;

  double get majorUnits => minorUnits / 100;
  bool get isZero => minorUnits == 0;
  bool get isNegative => minorUnits < 0;

  Money operator +(Money other) {
    assert(currency == other.currency, 'currency mismatch');
    return Money(minorUnits: minorUnits + other.minorUnits, currency: currency);
  }

  @override
  bool operator ==(Object other) =>
      other is Money &&
      other.minorUnits == minorUnits &&
      other.currency == currency;

  @override
  int get hashCode => Object.hash(minorUnits, currency);

  @override
  String toString() => 'Money($minorUnits $currency)';
}

/// Validated email address value object.
final class EmailAddress {
  const EmailAddress._(this.value);

  static final _pattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

  /// Returns null for invalid input instead of throwing across layers.
  static EmailAddress? tryParse(String? raw) {
    final value = raw?.trim().toLowerCase() ?? '';
    if (!_pattern.hasMatch(value)) return null;
    return EmailAddress._(value);
  }

  final String value;

  @override
  bool operator ==(Object other) =>
      other is EmailAddress && other.value == value;

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() => value;
}

/// Non-empty entity identifier value object.
final class EntityId {
  const EntityId._(this.value);

  static EntityId? tryParse(String? raw) {
    final value = raw?.trim() ?? '';
    if (value.isEmpty) return null;
    return EntityId._(value);
  }

  final String value;

  @override
  bool operator ==(Object other) => other is EntityId && other.value == value;

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() => value;
}
