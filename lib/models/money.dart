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
