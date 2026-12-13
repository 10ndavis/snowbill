import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:snowbill/providers/snowball_provider.dart';
import 'package:snowbill/widgets/add_debt_sheet.dart';

final DateTime _today = DateTime(2026, 12, 11);

Future<SnowballProvider> _openSheet(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 2.5;
  addTearDown(tester.view.reset);

  final provider = SnowballProvider();
  await tester.pumpWidget(
    ChangeNotifierProvider.value(
      value: provider,
      child: MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showModalBottomSheet<void>(
                context: context,
                isScrollControlled: true,
                builder: (_) => AddDebtSheet(now: _today),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  return provider;
}

Future<void> _enter(WidgetTester tester, String key, String text) async {
  await tester.enterText(find.byKey(Key(key)), text);
  await tester.pump();
}

String _text(WidgetTester tester, String key) => tester.widget<TextField>(find.byKey(Key(key))).controller!.text;

bool _saveEnabled(WidgetTester tester) => tester.widget<FilledButton>(find.byKey(const Key('saveDebt'))).enabled;

void main() {
  testWidgets('an APR fills in months left, payoff date and interest charge', (tester) async {
    await _openSheet(tester);
    await _enter(tester, 'balance', '5000');
    await _enter(tester, 'payment', '150');
    await _enter(tester, 'apr', '20');

    expect(_text(tester, 'balance'), '5,000');
    expect(_text(tester, 'monthsLeft'), '50');
    expect(_text(tester, 'payoffDate'), 'Feb 2031');
    expect(_text(tester, 'interestCharge'), '83.33');
    expect(find.text('Calculated'), findsNWidgets(3));
  });

  testWidgets('months left works out the APR', (tester) async {
    await _openSheet(tester);
    await _enter(tester, 'balance', '10000');
    await _enter(tester, 'payment', '193.33');
    await _enter(tester, 'monthsLeft', '60');

    expect(_text(tester, 'apr'), '6.00');
  });

  testWidgets('last month\'s interest charge works out the APR', (tester) async {
    await _openSheet(tester);
    await _enter(tester, 'balance', '5000');
    await _enter(tester, 'payment', '150');
    await _enter(tester, 'interestCharge', '83.33');

    expect(_text(tester, 'apr'), '20.00');
    expect(_text(tester, 'monthsLeft'), '50');
  });

  testWidgets('editing a calculated field makes it the one the others follow', (tester) async {
    await _openSheet(tester);
    await _enter(tester, 'balance', '10000');
    await _enter(tester, 'payment', '193.33');
    await _enter(tester, 'apr', '20');
    await _enter(tester, 'monthsLeft', '60');

    expect(_text(tester, 'apr'), '6.00');
  });

  testWidgets('warns when the payment never covers the interest', (tester) async {
    await _openSheet(tester);
    await _enter(tester, 'name', 'Card');
    await _enter(tester, 'balance', '1000');
    await _enter(tester, 'payment', '15');
    await _enter(tester, 'apr', '24');

    expect(find.byKey(const Key('rateWarning')), findsOneWidget);
    expect(_text(tester, 'monthsLeft'), '');
    expect(_saveEnabled(tester), isTrue);
  });

  testWidgets('blocks saving when no rate fits the months given', (tester) async {
    await _openSheet(tester);
    await _enter(tester, 'name', 'Loan');
    await _enter(tester, 'balance', '1200');
    await _enter(tester, 'payment', '90');
    await _enter(tester, 'monthsLeft', '12');

    expect(find.textContaining('even at 0%'), findsOneWidget);
    expect(_saveEnabled(tester), isFalse);
  });

  testWidgets('interest is optional and saves as 0%', (tester) async {
    final provider = await _openSheet(tester);
    await _enter(tester, 'name', 'Dentist');
    await _enter(tester, 'balance', '1250.50');
    await _enter(tester, 'payment', '100');
    expect(_saveEnabled(tester), isTrue);

    await tester.tap(find.byKey(const Key('saveDebt')));
    await tester.pumpAndSettle();

    final debt = provider.snowball.debts.single;
    expect(debt.remainingBalance, 1250.5);
    expect(debt.monthlyPayment, 100);
    expect(debt.interestRate, 0);
    expect(debt.paymentDay, 11);
  });

  testWidgets('saves the worked-out APR', (tester) async {
    final provider = await _openSheet(tester);
    await _enter(tester, 'name', 'Car');
    await _enter(tester, 'balance', '10,000');
    await _enter(tester, 'payment', '193.33');
    await _enter(tester, 'monthsLeft', '60');
    await _enter(tester, 'dueDay', '5');

    await tester.tap(find.byKey(const Key('saveDebt')));
    await tester.pumpAndSettle();

    final debt = provider.snowball.debts.single;
    expect(debt.interestRate, 6.0);
    expect(debt.paymentDay, 5);
  });
}
