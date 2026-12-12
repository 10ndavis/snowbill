import 'package:intl/intl.dart';

final NumberFormat _currency = NumberFormat.currency(locale: 'en_US', symbol: '\$', decimalDigits: 2);

/// Formats an amount as dollars, like $1,234.56. Amounts that would round to
/// a negative number of cents show as $0.00, so the app never shows "$-".
String formatCurrency(double amount) {
  final double cents = (amount * 100).roundToDouble();
  return _currency.format(cents <= 0 ? 0 : cents / 100);
}

/// Formats an amount for an input field, like 1,234.56, with no symbol.
String formatAmountForInput(double amount) {
  return NumberFormat('#,##0.00', 'en_US').format(amount);
}

/// Reads an amount typed into a currency field, ignoring thousands
/// separators. Returns null when the text isn't a number.
double? parseAmount(String text) {
  final String cleaned = text.replaceAll(',', '').trim();
  if (cleaned.isEmpty) return null;
  return double.tryParse(cleaned);
}

/// The month a plan reaches after [months] monthly payments, like "Mar 2027".
/// Month 1 is next month's payment, matching how payoff dates are shown.
String planMonthLabel(int months, {DateTime? now}) {
  final DateTime today = now ?? DateTime.now();
  return DateFormat('MMM yyyy').format(DateTime(today.year, today.month + months));
}

/// Whole dollars, like "$1,250", for labels where cents are noise.
String formatWholeCurrency(double amount) {
  return NumberFormat.currency(locale: 'en_US', symbol: '\$', decimalDigits: 0).format(amount <= 0 ? 0 : amount);
}

/// "1st", "2nd", "23rd" for a day of the month.
String ordinalDay(int day) {
  if (day >= 11 && day <= 13) return '${day}th';
  switch (day % 10) {
    case 1:
      return '${day}st';
    case 2:
      return '${day}nd';
    case 3:
      return '${day}rd';
    default:
      return '${day}th';
  }
}

/// "1 month", "8 months", "2 years", "1 year 3 months".
String durationLabel(int months) {
  String plural(int n, String unit) => '$n $unit${n == 1 ? '' : 's'}';
  if (months < 12) return plural(months, 'month');
  final int years = months ~/ 12;
  final int rest = months % 12;
  return rest == 0 ? plural(years, 'year') : '${plural(years, 'year')} ${plural(rest, 'month')}';
}
