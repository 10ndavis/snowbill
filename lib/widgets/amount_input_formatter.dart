import 'package:flutter/services.dart';

/// Keeps a number field to digits and one decimal point, limits the digits
/// after the point, and, when [groupThousands] is set, adds commas as the
/// user types (1,234.56). Read the value back with parseAmount.
class AmountInputFormatter extends TextInputFormatter {
  AmountInputFormatter({this.decimals = 2, this.groupThousands = true});

  final int decimals;
  final bool groupThousands;

  static bool _isSignificant(String char) => char == '.' || (char.codeUnitAt(0) ^ 0x30) <= 9;

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    final String typed = newValue.text;
    final StringBuffer raw = StringBuffer();
    bool seenDot = false;
    int decimalCount = 0;
    for (final String char in typed.split('')) {
      if (char == '.') {
        if (seenDot || decimals == 0) continue;
        seenDot = true;
        raw.write(char);
      } else if (_isSignificant(char)) {
        if (seenDot) {
          if (decimalCount >= decimals) continue;
          decimalCount++;
        }
        raw.write(char);
      }
    }

    String text = raw.toString();
    final int dot = text.indexOf('.');
    String whole = dot == -1 ? text : text.substring(0, dot);
    final String fraction = dot == -1 ? '' : text.substring(dot);

    // Drop leading zeros, but keep one before a decimal point ("0.5").
    whole = whole.replaceFirst(RegExp(r'^0+(?=\d)'), '');
    if (whole.isEmpty && fraction.isNotEmpty) whole = '0';

    if (groupThousands) {
      whole = whole.replaceAllMapped(RegExp(r'\B(?=(\d{3})+(?!\d))'), (_) => ',');
    }
    final String formatted = whole + fraction;

    // Put the cursor after the same number of digits it was after before.
    final int cursor = newValue.selection.end.clamp(0, typed.length);
    int significantBefore = typed.substring(0, cursor).split('').where(_isSignificant).length;
    int offset = 0;
    while (offset < formatted.length && significantBefore > 0) {
      if (_isSignificant(formatted[offset])) significantBefore--;
      offset++;
    }
    if (significantBefore > 0) offset = formatted.length;

    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: offset),
    );
  }
}
