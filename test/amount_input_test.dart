import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:snowbill/models/money.dart';
import 'package:snowbill/widgets/amount_input_formatter.dart';

String _type(AmountInputFormatter formatter, String text) => formatter
    .formatEditUpdate(
      TextEditingValue.empty,
      TextEditingValue(text: text, selection: TextSelection.collapsed(offset: text.length)),
    )
    .text;

void main() {
  test('dollar fields group thousands and keep two decimals', () {
    final f = AmountInputFormatter();
    expect(_type(f, '1234567'), '1,234,567');
    expect(_type(f, '1234.567'), '1,234.56');
    expect(_type(f, '00012'), '12');
    expect(_type(f, '.5'), '0.5');
    expect(_type(f, '1.2.3'), '1.23');
    expect(_type(f, '\$5,0a0'), '500');
    expect(_type(f, ''), '');
  });

  test('the rate field keeps three decimals and no commas', () {
    final f = AmountInputFormatter(decimals: 3, groupThousands: false);
    expect(_type(f, '1234.5678'), '1234.567');
  });

  test('the cursor stays after the same digit when a comma appears', () {
    final result = AmountInputFormatter().formatEditUpdate(
      const TextEditingValue(text: '123'),
      const TextEditingValue(text: '1234', selection: TextSelection.collapsed(offset: 4)),
    );
    expect(result.text, '1,234');
    expect(result.selection.baseOffset, 5);
  });

  test('currency helpers', () {
    expect(formatCurrency(5000), '\$5,000.00');
    expect(formatCurrency(-72.22), '\$0.00');
    expect(formatCurrency(0.005), '\$0.01');
    expect(formatAmountForInput(1234.5), '1,234.50');
    expect(parseAmount('1,234.50'), 1234.5);
    expect(parseAmount(''), isNull);
    expect(parseAmount('abc'), isNull);
  });
}
