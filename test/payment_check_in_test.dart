import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:snowbill/main.dart';
import 'package:snowbill/models/debtSnowball.dart';
import 'package:snowbill/providers/snowball_provider.dart';
import 'package:snowbill/widgets/payment_check_in.dart';

/// A snowball with one debt due on the 1st, last checked three months ago.
Map<String, Object> _savedSnowball() {
  final now = DateTime.now();
  final lastChecked = DateTime(now.year, now.month - 3, 2);
  return {
    'snowball': jsonEncode({
      'extra': 0.0,
      'lastCheckedAt': lastChecked.toIso8601String(),
      'debts': {
        '0': {
          'monthlyPayment': 50.0,
          'remainingBalance': 1000.0,
          'name': 'Visa',
          'createdAt': DateTime(now.year - 1).toString(),
          'interestRate': 0.0,
          'paymentDay': 1,
        },
      },
    }),
  };
}

Future<SnowballProvider> _pumpApp(WidgetTester tester) async {
  final provider = SnowballProvider();
  await tester.pumpWidget(
    ChangeNotifierProvider.value(value: provider, child: const MyApp()),
  );
  await tester.pumpAndSettle();
  return provider;
}

Future<double> _storedBalance() async {
  final prefs = await SharedPreferences.getInstance();
  final snowball = DebtSnowball.fromJson(jsonDecode(prefs.getString('snowball')!));
  return snowball.debts.single.remainingBalance;
}

Finder _reviewFields() =>
    find.descendant(of: find.byType(PaymentReviewSheet), matching: find.byType(TextField));

void main() {
  testWidgets('asks once about payments due since the last check', (tester) async {
    SharedPreferences.setMockInitialValues(_savedSnowball());
    await _pumpApp(tester);

    expect(find.text('3 payments came due since you last checked'), findsOneWidget);

    await tester.tap(find.text('Yes, all'));
    await tester.pumpAndSettle();

    expect(await _storedBalance(), 850);
    expect(find.textContaining('came due'), findsNothing);
  });

  testWidgets('ignoring the prompt counts the payments as made', (tester) async {
    SharedPreferences.setMockInitialValues(_savedSnowball());
    await _pumpApp(tester);

    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();

    expect(await _storedBalance(), 850);
  });

  testWidgets('review lets the user mark a payment missed', (tester) async {
    SharedPreferences.setMockInitialValues(_savedSnowball());
    await _pumpApp(tester);

    await tester.tap(find.text('Review'));
    await tester.pumpAndSettle();

    expect(find.text('Review payments'), findsOneWidget);
    await tester.tap(find.byType(Switch).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(await _storedBalance(), 900);
  });

  testWidgets('review lets the user change an amount', (tester) async {
    SharedPreferences.setMockInitialValues(_savedSnowball());
    await _pumpApp(tester);

    await tester.tap(find.text('Review'));
    await tester.pumpAndSettle();
    await tester.enterText(_reviewFields().first, '150');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    // 150 + 50 + 50 instead of 50 + 50 + 50.
    expect(await _storedBalance(), 750);
  });

  testWidgets('review lets the user add an extra payment', (tester) async {
    SharedPreferences.setMockInitialValues(_savedSnowball());
    await _pumpApp(tester);

    await tester.tap(find.text('Review'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add extra payment'));
    await tester.pumpAndSettle();
    await tester.enterText(_reviewFields().last, '25');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(await _storedBalance(), 825);
  });
}
