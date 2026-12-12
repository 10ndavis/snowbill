import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:snowbill/main.dart';
import 'package:snowbill/models/debtSnowball.dart';
import 'package:snowbill/models/money.dart';
import 'package:snowbill/models/payoff_plan.dart';
import 'package:snowbill/providers/snowball_provider.dart';
import 'package:snowbill/widgets/monthly_extra_card.dart';

/// card 500 at 50 and loan 2,000 at 100, both at 0%, checked today so the
/// app opens with no payment prompt.
Map<String, Object> _saved({double extra = 100}) {
  final now = DateTime.now();
  Map<String, Object> debt(String name, double balance, double payment) => {
    'monthlyPayment': payment,
    'remainingBalance': balance,
    'name': name,
    'createdAt': DateTime(now.year - 1).toString(),
    'interestRate': 0.0,
    'paymentDay': 1,
  };
  return {
    'snowball': jsonEncode({
      'extra': extra,
      'lastCheckedAt': now.toIso8601String(),
      'debts': {'0': debt('loan', 2000, 100), '1': debt('card', 500, 50)},
    }),
  };
}

Future<SnowballProvider> _pumpApp(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1236, 7200);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final provider = SnowballProvider();
  await tester.pumpWidget(ChangeNotifierProvider.value(value: provider, child: const MyApp()));
  await tester.pumpAndSettle();
  return provider;
}

Future<double> _storedExtra() async {
  final prefs = await SharedPreferences.getInstance();
  return DebtSnowball.fromJson(jsonDecode(prefs.getString('snowball')!)).extra;
}

String _text(WidgetTester tester, Key key) {
  final Widget widget = tester.widget(find.byKey(key));
  return widget is Text ? (widget.data ?? widget.textSpan!.toPlainText()) : '';
}

void main() {
  group('monthly extra at the top', () {
    testWidgets('shows the saved extra above the debts', (tester) async {
      SharedPreferences.setMockInitialValues(_saved());
      await _pumpApp(tester);

      final field = tester.widget<TextField>(find.byKey(const Key('monthlyExtra')));
      expect(field.controller!.text, '100.00');
      final double extraTop = tester.getTopLeft(find.byKey(const Key('monthlyExtra'))).dy;
      final double firstDebtTop = tester.getTopLeft(find.byKey(const Key('debtCard-card'))).dy;
      expect(extraTop < firstDebtTop, isTrue);
    });

    testWidgets('plus and minus step the extra by \$25 and save it', (tester) async {
      SharedPreferences.setMockInitialValues(_saved(extra: 110));
      final provider = await _pumpApp(tester);

      await tester.tap(find.byKey(const Key('extraUp')));
      await tester.pumpAndSettle();
      expect(provider.snowball.extra, 125);
      expect(await _storedExtra(), 125);
      expect(tester.widget<TextField>(find.byKey(const Key('monthlyExtra'))).controller!.text, '125.00');

      for (int i = 0; i < 6; i++) {
        await tester.tap(find.byKey(const Key('extraDown')));
        await tester.pumpAndSettle();
      }
      expect(provider.snowball.extra, 0);
      expect(
        tester
            .widget<IconButton>(
              find.descendant(of: find.byKey(const Key('extraDown')), matching: find.byType(IconButton)),
            )
            .onPressed,
        isNull,
      );
    });

    testWidgets('typing an amount updates the plan right away', (tester) async {
      SharedPreferences.setMockInitialValues(_saved(extra: 0));
      final provider = await _pumpApp(tester);
      expect(find.text('Snowball starts when card is paid off'), findsOneWidget);

      await tester.enterText(find.byKey(const Key('monthlyExtra')), '150');
      await tester.pumpAndSettle();

      expect(provider.snowball.extra, 150);
      expect(await _storedExtra(), 150);
      expect(find.text('Snowball starts at \$150/mo'), findsOneWidget);
      // card + 150 = 200 a month; card is done in month 3, then 150 + 50 rolls on.
      expect(find.text('\$200/mo rolls into loan'), findsOneWidget);
    });

    testWidgets('says what the extra does compared with none', (tester) async {
      SharedPreferences.setMockInitialValues(_saved());
      await _pumpApp(tester);

      expect(_text(tester, const Key('extraImpact')), startsWith('Debt-free'));
      expect(_text(tester, const Key('extraImpact')), contains('sooner'));
    });
  });

  group('snowball rollover', () {
    testWidgets('shows the snowball growing as it rolls from card into loan', (tester) async {
      SharedPreferences.setMockInitialValues(_saved());
      await _pumpApp(tester);

      expect(find.text('Snowball starts at \$100/mo'), findsOneWidget);
      // card gets 50 + 100 = 150 a month and is paid off in month 4.
      expect(find.textContaining('\$150/mo from now', findRichText: true), findsOneWidget);
      final rollover = find.byKey(const Key('rollover-loan'));
      expect(find.descendant(of: rollover, matching: find.text('\$150/mo rolls into loan')), findsOneWidget);
      expect(find.descendant(of: rollover, matching: find.text('+\$50')), findsOneWidget);
      expect(find.descendant(of: rollover, matching: find.text('Starting ${planMonthLabel(5)}')), findsOneWidget);
      // loan gets its own 100 plus the 150 snowball.
      expect(find.textContaining('\$250/mo from ${planMonthLabel(5)}', findRichText: true), findsOneWidget);
      // loan: 100 a month for 4 months plus card's 100 left over in month 4
      // leaves 1,500, then 250 a month for 6 more: done in month 10.
      expect(find.text('Debt-free in ${planMonthLabel(10)}'), findsOneWidget);
    });

    testWidgets('card comes before loan, smallest balance first', (tester) async {
      SharedPreferences.setMockInitialValues(_saved());
      await _pumpApp(tester);

      final double card = tester.getTopLeft(find.byKey(const Key('debtCard-card'))).dy;
      final double rollover = tester.getTopLeft(find.byKey(const Key('rollover-loan'))).dy;
      final double loan = tester.getTopLeft(find.byKey(const Key('debtCard-loan'))).dy;
      expect(card < rollover && rollover < loan, isTrue);
    });

    testWidgets('tapping a debt opens it for editing', (tester) async {
      SharedPreferences.setMockInitialValues(_saved());
      await _pumpApp(tester);

      await tester.tap(find.byKey(const Key('debtCard-loan')));
      await tester.pumpAndSettle();

      expect(find.text('Save changes'), findsOneWidget);
    });

    testWidgets('the breakdown tab shows the charts', (tester) async {
      SharedPreferences.setMockInitialValues(_saved());
      await _pumpApp(tester);

      await tester.tap(find.text('Breakdown'));
      await tester.pumpAndSettle();

      expect(find.text('Balance over time'), findsOneWidget);
      expect(find.text('Payoff timeline'), findsOneWidget);
      expect(find.text('Where the debt is'), findsOneWidget);
    });
  });

  group('labels', () {
    test('the extra steps to the next \$25', () {
      expect(MonthlyExtraCard.stepped(0, up: true), 25);
      expect(MonthlyExtraCard.stepped(110, up: true), 125);
      expect(MonthlyExtraCard.stepped(125, up: true), 150);
      expect(MonthlyExtraCard.stepped(110, up: false), 100);
      expect(MonthlyExtraCard.stepped(25, up: false), 0);
      expect(MonthlyExtraCard.stepped(10, up: false), 0);
      expect(MonthlyExtraCard.stepped(0, up: false), 0);
    });

    test('impact lines', () {
      const PlanTotals six = PlanTotals(months: 6, interestCents: 0);
      const PlanTotals twelve = PlanTotals(months: 12, interestCents: 25000);
      const PlanTotals never = PlanTotals(months: null, interestCents: 0);

      expect(impactText(null), startsWith('Every extra dollar'));
      expect(
        impactText(const ExtraImpact(withExtra: six, withoutExtra: twelve)),
        'Debt-free 6 months sooner, with \$250 less interest, than with no extra.',
      );
      expect(
        impactText(const ExtraImpact(withExtra: six, withoutExtra: PlanTotals(months: 18, interestCents: 0))),
        'Debt-free 1 year sooner than with no extra.',
      );
      expect(impactText(const ExtraImpact(withExtra: six, withoutExtra: never)), startsWith('Without this extra'));
      expect(impactText(const ExtraImpact(withExtra: never, withoutExtra: never)), startsWith('Some debts'));
      expect(impactText(const ExtraImpact(withExtra: six, withoutExtra: six)), startsWith('Not enough yet'));
    });

    test('durations, days and months', () {
      expect(durationLabel(1), '1 month');
      expect(durationLabel(11), '11 months');
      expect(durationLabel(12), '1 year');
      expect(durationLabel(29), '2 years 5 months');
      expect([1, 2, 3, 4, 11, 12, 13, 21, 22, 23, 31].map(ordinalDay), [
        '1st',
        '2nd',
        '3rd',
        '4th',
        '11th',
        '12th',
        '13th',
        '21st',
        '22nd',
        '23rd',
        '31st',
      ]);
      expect(planMonthLabel(3, now: DateTime(2026, 11, 20)), 'Feb 2027');
    });
  });

  group('swipe to delete', () {
    Future<void> swipeCard(WidgetTester tester) async {
      await tester.drag(find.byKey(const Key('debtCard-card')), const Offset(-600, 0));
      await tester.pumpAndSettle();
    }

    testWidgets('asks first and keeps the debt on Cancel', (tester) async {
      SharedPreferences.setMockInitialValues(_saved());
      final provider = await _pumpApp(tester);
      await swipeCard(tester);
      expect(find.text('Delete card?'), findsOneWidget);
      await tester.tap(find.byKey(const Key('cancelDelete')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('debtCard-card')), findsOneWidget);
      expect(provider.snowball.debts.map((d) => d.name), contains('card'));
    });

    testWidgets('keeps the debt when the dialog is dismissed', (tester) async {
      SharedPreferences.setMockInitialValues(_saved());
      final provider = await _pumpApp(tester);
      await swipeCard(tester);
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(find.text('Delete card?'), findsNothing);
      expect(provider.snowball.debts.map((d) => d.name), contains('card'));
    });

    testWidgets('deletes the debt on Delete', (tester) async {
      SharedPreferences.setMockInitialValues(_saved());
      final provider = await _pumpApp(tester);
      await swipeCard(tester);
      await tester.tap(find.byKey(const Key('confirmDelete')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('debtCard-card')), findsNothing);
      expect(provider.snowball.debts.map((d) => d.name), isNot(contains('card')));
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getString('snowball'), isNot(contains('"card"')));
    });
  });
}
