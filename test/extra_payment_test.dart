import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:snowbill/main.dart';
import 'package:snowbill/models/debt.dart';
import 'package:snowbill/models/debtSnowball.dart';
import 'package:snowbill/providers/snowball_provider.dart';

/// One debt at 12% APR, already checked today, so the app opens with no prompt.
Map<String, Object> _savedSnowball({double balance = 1000}) {
  final now = DateTime.now();
  return {
    'snowball': jsonEncode({
      'extra': 0.0,
      'lastCheckedAt': now.toIso8601String(),
      'debts': {
        '0': {
          'monthlyPayment': 50.0,
          'remainingBalance': balance,
          'name': 'Visa',
          'createdAt': DateTime(now.year - 1).toString(),
          'interestRate': 12.0,
          'paymentDay': 1,
        },
      },
    }),
  };
}

Future<SnowballProvider> _pumpApp(WidgetTester tester) async {
  final provider = SnowballProvider();
  await tester.pumpWidget(ChangeNotifierProvider.value(value: provider, child: const MyApp()));
  await tester.pumpAndSettle();
  return provider;
}

Future<DebtSnowball> _stored() async {
  final prefs = await SharedPreferences.getInstance();
  return DebtSnowball.fromJson(jsonDecode(prefs.getString('snowball')!));
}

Finder get _saveButton => find.byKey(const Key('saveExtraPayment'));

bool _enabled(WidgetTester tester) => tester.widget<FilledButton>(_saveButton).onPressed != null;

void main() {
  testWidgets('extra payment button takes the amount off the balance', (tester) async {
    SharedPreferences.setMockInitialValues(_savedSnowball());
    final provider = await _pumpApp(tester);
    expect(find.textContaining('came due'), findsNothing);

    await tester.tap(find.byKey(const Key('extraPayment')));
    await tester.pumpAndSettle();
    expect(find.text('Extra payment'), findsWidgets);
    expect(_enabled(tester), isFalse);

    await tester.enterText(find.byKey(const Key('extraPaymentAmount')), '200');
    await tester.pump();
    expect(find.text('New balance: \$800.00'), findsOneWidget);
    expect(_enabled(tester), isTrue);

    await tester.tap(_saveButton);
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsNothing);
    expect(provider.snowball.debts.single.remainingBalance, 800);
    expect((await _stored()).debts.single.remainingBalance, 800);
  });

  testWidgets('cancel leaves the balance alone', (tester) async {
    SharedPreferences.setMockInitialValues(_savedSnowball());
    final provider = await _pumpApp(tester);

    await tester.tap(find.byKey(const Key('extraPayment')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('extraPaymentAmount')), '200');
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(provider.snowball.debts.single.remainingBalance, 1000);
  });

  testWidgets('a zero amount cannot be saved', (tester) async {
    SharedPreferences.setMockInitialValues(_savedSnowball());
    await _pumpApp(tester);

    await tester.tap(find.byKey(const Key('extraPayment')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('extraPaymentAmount')), '0');
    await tester.pump();

    expect(_enabled(tester), isFalse);
  });

  testWidgets('a payment above the balance pays the debt off', (tester) async {
    SharedPreferences.setMockInitialValues(_savedSnowball(balance: 120));
    final provider = await _pumpApp(tester);

    await tester.tap(find.byKey(const Key('extraPayment')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('extraPaymentAmount')), '500');
    await tester.pump();
    expect(find.text('This pays off Visa.'), findsOneWidget);

    await tester.tap(_saveButton);
    await tester.pumpAndSettle();

    expect(provider.snowball.debts.single.remainingBalance, 0);
    expect(find.byKey(const Key('extraPayment')), findsNothing);
  });

  test('makeExtraPayment adds no interest and keeps the last check date', () async {
    final checked = DateTime(2026, 3, 2);
    SharedPreferences.setMockInitialValues({});
    final provider = SnowballProvider();
    final debt = Debt(
      name: 'Loan',
      remainingBalance: 1000,
      monthlyPayment: 50,
      interestRate: 24,
      createdAt: DateTime(2026, 1, 1),
    );
    provider.addDebt(debt);
    provider.snowball.lastCheckedAt = checked;

    provider.makeExtraPayment(debt, 250.5, now: DateTime(2026, 3, 10));

    expect(debt.remainingBalance, closeTo(749.5, 1e-9));
    expect(provider.snowball.lastCheckedAt, checked);
  });
}
