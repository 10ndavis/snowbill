import 'package:flutter_test/flutter_test.dart';
import 'package:snowbill/models/debt.dart';
import 'package:snowbill/models/debt_calculation_container.dart';
import 'package:snowbill/models/payoff_plan.dart';

Debt _debt(String name, double balance, double payment, {double apr = 0}) => Debt(
  name: name,
  remainingBalance: balance,
  monthlyPayment: payment,
  interestRate: apr,
  createdAt: DateTime(2026, 1, 1),
);

DebtCalculationContainer _find(List<DebtCalculationContainer> plan, String name) =>
    plan.firstWhere((c) => c.debt.name == name);

void main() {
  group('when the snowball reaches each debt (worked by hand at 0%)', () {
    test('the first debt gets the extra from month 1, the next gets it when the first is paid off', () {
      // card 500 at 50 + 100 extra = 150 a month: paid off in month 4
      // (150, 150, 150, 50 with 100 left over that month).
      // loan gets the snowball from month 5: 100 extra + card's 50 = 150 on
      // top of its own 100.
      final plan = runSnowball([_debt('card', 500, 50), _debt('loan', 2000, 100)], extra: 100);
      final card = _find(plan, 'card');
      final loan = _find(plan, 'loan');

      expect(card.snowballStartMonth, 1);
      expect(card.snowballCents, 10000);
      expect(card.snowballPaymentCents, 15000);
      expect(card.totalPayments, 4);

      expect(loan.snowballStartMonth, 5);
      expect(loan.snowballCents, 15000);
      expect(loan.snowballPaymentCents, 25000);
    });

    test('the snowball grows with every payoff down the list', () {
      final plan = runSnowball([_debt('a', 100, 50), _debt('b', 1000, 20), _debt('c', 5000, 30)], extra: 10);

      expect(plan.map((c) => c.snowballCents), [1000, 6000, 8000]);
      expect(plan.map((c) => c.snowballPaymentCents), [6000, 8000, 11000]);
      final starts = plan.map((c) => c.snowballStartMonth!).toList();
      expect(starts[0] < starts[1] && starts[1] < starts[2], isTrue);
      // b starts the month after a is paid off.
      expect(starts[1], _find(plan, 'a').totalPayments + 1);
    });

    test('with no extra the first debt gets no snowball until something is paid off', () {
      final plan = runSnowball([_debt('card', 500, 50), _debt('loan', 2000, 100)]);

      expect(_find(plan, 'card').snowballStartMonth, 1);
      expect(_find(plan, 'card').snowballCents, 0);
      expect(_find(plan, 'loan').snowballStartMonth, 11);
      expect(_find(plan, 'loan').snowballCents, 5000);
    });

    test('a debt its own payment pays off first is never reached', () {
      // big pays 900 of 1,000 a month and is done in month 2. small takes
      // 10 months on 50 a month, so the snowball is still on small then.
      final plan = runSnowball([_debt('small', 500, 50), _debt('big', 1000, 900)]);

      expect(_find(plan, 'big').totalPayments, 2);
      expect(_find(plan, 'big').snowballStartMonth, isNull);
      expect(_find(plan, 'big').snowballCents, 0);
      expect(_find(plan, 'big').snowballPaymentCents, 90000);
      // big's 900 joins small's snowball from month 3.
      expect(_find(plan, 'small').snowballStartMonth, 1);
    });

    test('a debt already at zero is never reached and its payment starts the snowball', () {
      final plan = runSnowball([_debt('done', 0, 40), _debt('loan', 600, 60)]);

      expect(_find(plan, 'done').snowballStartMonth, isNull);
      expect(_find(plan, 'loan').snowballStartMonth, 1);
      expect(_find(plan, 'loan').snowballCents, 4000);
    });
  });

  group('plan totals and the extra\'s impact', () {
    test('totals take the last payoff month and add up interest', () {
      final plan = runSnowball([_debt('card', 1000, 100, apr: 12), _debt('loan', 3000, 100, apr: 6)]);
      final totals = PlanTotals.of(plan);

      expect(totals.months, plan.map((c) => c.totalPayments).reduce((a, b) => a > b ? a : b));
      expect(totals.interestCents, plan.fold<int>(0, (sum, c) => sum + c.interestCents));
    });

    test('totals have no end month when a debt never pays off', () {
      final totals = PlanTotals.of(runSnowball([_debt('stuck', 1000, 5, apr: 24)]));

      expect(totals.months, isNull);
    });

    test('an extra pays off sooner and saves interest', () {
      // 1,200 at 0% and 100 a month: 12 months. With 100 extra: 6 months.
      final impact = extraImpact([_debt('loan', 1200, 100)], 100)!;

      expect(impact.withoutExtra.months, 12);
      expect(impact.withExtra.months, 6);
      expect(impact.monthsSooner, 6);
      expect(impact.interestSavedCents, 0);

      final withInterest = extraImpact([_debt('card', 5000, 150, apr: 20)], 50)!;
      expect(withInterest.monthsSooner! > 0, isTrue);
      expect(withInterest.interestSavedCents! > 0, isTrue);
    });

    test('no extra means no comparison', () {
      expect(extraImpact([_debt('loan', 1200, 100)], 0), isNull);
      expect(extraImpact([], 50), isNull);
    });

    test('an extra that makes a stuck debt payable says so', () {
      // 1,000 at 24% charges 20 a month, more than the 5 payment.
      final impact = extraImpact([_debt('stuck', 1000, 5, apr: 24)], 100)!;

      expect(impact.extraMakesItPayable, isTrue);
      expect(impact.monthsSooner, isNull);
      expect(impact.interestSavedCents, isNull);
    });
  });

  group('balance over time', () {
    test('starts at today\'s total and falls to zero by the payoff month', () {
      final debts = [_debt('card', 500, 50), _debt('loan', 2000, 100)];
      final totals = balanceByMonth(debts, extra: 100);
      final months = PlanTotals.of(runSnowball(debts, extra: 100)).months!;

      expect(totals.first, 250000);
      expect(totals.length, months + 1);
      expect(totals.last, 0);
      // 250 a month comes off at 0% until the last month.
      expect(totals[1], 250000 - 25000);
      for (int i = 1; i < totals.length; i++) {
        expect(totals[i] <= totals[i - 1], isTrue);
      }
    });

    test('a debt that never pays off stops at the longest plan', () {
      final totals = balanceByMonth([_debt('stuck', 1000, 5, apr: 24)], maxMonths: 24);

      expect(totals.length, 25);
      expect(totals.last > totals.first, isTrue);
    });
  });
}
