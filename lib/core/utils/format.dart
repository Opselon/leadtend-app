import 'package:intl/intl.dart';

abstract final class Fmt {
  static final _money = NumberFormat.currency(symbol: r'$', decimalDigits: 0);
  static final _moneyCents = NumberFormat.currency(
    symbol: r'$',
    decimalDigits: 2,
  );
  static final _date = DateFormat.yMMMd();
  static final _dateTime = DateFormat.yMMMd().add_jm();
  static final _compact = NumberFormat.compact();

  /// Minor units (cents) to display money. Currency is shown when not USD.
  static String moneyMinor(int? minor, {String? currency}) {
    if (minor == null) return '—';
    final value = minor / 100;
    final formatted = minor % 100 == 0
        ? _money.format(value)
        : _moneyCents.format(value);
    if (currency != null && currency != 'USD') return '$formatted $currency';
    return formatted;
  }

  static String moneyUsd(num? value) =>
      value == null ? '—' : _money.format(value);

  static String date(DateTime? value) =>
      value == null ? '—' : _date.format(value);

  static String dateTime(DateTime? value) =>
      value == null ? '—' : _dateTime.format(value);

  static String compact(num? value) =>
      value == null ? '—' : _compact.format(value);

  static String percent(num? value) =>
      value == null ? '—' : '${value.toStringAsFixed(value % 1 == 0 ? 0 : 1)}%';

  /// `in_progress` -> `In progress`
  static String humanize(String? value) {
    if (value == null || value.isEmpty) return '—';
    final words = value.replaceAll('_', ' ').replaceAll('-', ' ');
    return words[0].toUpperCase() + words.substring(1);
  }

  static String initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return '?';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return (parts.first[0] + parts.last[0]).toUpperCase();
  }
}
