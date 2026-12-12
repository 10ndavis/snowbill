import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:snowbill/models/debt.dart';
import 'package:snowbill/models/debt_calculation_container.dart';
import 'package:snowbill/models/debtSnowball.dart';
import 'package:snowbill/models/money.dart';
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

/// Standard amortization, worked out independently of the app: whole
/// payments for every month but the last, which pays what's left.
({int months, double interest}) _amortize(double balance, double apr, double payment) {
  final double r = apr / 1200;
  final double exact = r == 0 ? balance / payment : -math.log(1 - r * balance / payment) / math.log(1 + r);
  final int months = exact.ceil();
  final int k = months - 1;
  final double grown = math.pow(1 + r, k).toDouble();
  final double balanceAfterK = r == 0 ? balance - payment * k : balance * grown - payment * (grown - 1) / r;
  final double finalPayment = balanceAfterK * (1 + r);
  return (months: months, interest: k * payment + finalPayment - balance);
}

void main() {
  group('one debt against standard amortization', () {
    test('textbook car loan: \$10,000 at 6% for 60 months is \$193.33 a month', () {
      final loan = runSnowball([_debt('car', 10000, 193.33, apr: 6)]).single;

      expect(loan.paysOff, isTrue);
      expect(loan.totalPayments, 60);
      // Published total interest for this loan is \$1,599.68 at the exact
      // payment of \$193.328; rounding to cents moves it by under a dollar.
      expect(loan.interestPaid, closeTo(1599.68, 1.0));
    });

    test('credit card: \$5,000 at 20% paying \$150 a month', () {
      final expected = _amortize(5000, 20, 150);
      final card = runSnowball([_debt('card', 5000, 150, apr: 20)]).single;

      expect(expected.months, 50);
      expect(card.totalPayments, expected.months);
      expect(card.interestPaid, closeTo(expected.interest, 0.25));
    });

    test('several rates and payments match the formula', () {
      for (final (b, apr, p) in [(1200.0, 0.0, 100.0), (2500.0, 29.99, 95.0), (18000.0, 7.5, 350.0), (300.0, 12.0, 40.0)]) {
        final expected = _amortize(b, apr, p);
        final plan = runSnowball([_debt('d', b, p, apr: apr)]).single;
        expect(plan.totalPayments, expected.months, reason: '$b at $apr% paying $p');
        expect(plan.interestPaid, closeTo(expected.interest, 0.25), reason: '$b at $apr% paying $p');
      }
    });

    test('0% charges no interest and takes balance ÷ payment months, rounded up', () {
      final plan = runSnowball([_debt('d', 1000, 75)]).single;
      expect(plan.totalPayments, 14);
      expect(plan.interestCents, 0);
    });

    test('rounds each month\'s interest to the cent', () {
      expect(monthlyInterestCents(100000, 10), 833); // \$8.333…
      expect(monthlyInterestCents(100000, 0), 0);
      expect(monthlyInterestCents(0, 20), 0);
    });
  });

  group('snowball order and rollover (worked by hand at 0%)', () {
    test('pays smallest balance first without reordering the saved list', () {
      final debts = [_debt('car', 5000, 250), _debt('card', 500, 50), _debt('loan', 2000, 100), _debt('tie', 500, 10)];

      final names = runSnowball(debts).map((c) => c.debt.name).toList();

      expect(names, ['card', 'tie', 'loan', 'car']);
      expect(debts.map((d) => d.name), ['car', 'card', 'loan', 'tie']);
    });

    test('a paid-off payment rolls into the next debt the month after', () {
      // card: 500 / 50 = 10 months. loan: 100 a month for 10 months leaves
      // 1,000, then 150 a month: 7 more months, the last one partial.
      final plan = runSnowball([_debt('card', 500, 50), _debt('loan', 2000, 100)]);

      expect(_find(plan, 'card').totalPayments, 10);
      expect(_find(plan, 'loan').totalPayments, 17);
    });

    test('a final payment\'s unused part goes to the next debt that month', () {
      // card: 100 -> 40 -> 0 (needs 40 of its 60 in month 2, 20 left over).
      // loan: 950, then 1000 - 50 - 50 - 20 = 880, then 110 a month: 8 more.
      final plan = runSnowball([_debt('card', 100, 60), _debt('loan', 1000, 50)]);

      expect(_find(plan, 'card').totalPayments, 2);
      expect(_find(plan, 'loan').totalPayments, 10);
    });

    test('the monthly extra goes to the smallest debt', () {
      // card: 100 - 30 - 20 = 50, then 50 - 30 - 20 = 0 in month 2.
      // loan: 1000 - 50 - 50 = 900, then 100 a month from month 3: 9 more.
      final snowball = DebtSnowball()
        ..extra = 20
        ..debts = [_debt('loan', 1000, 50), _debt('card', 100, 30)];

      final plan = snowball.snowBallPayments();

      expect(_find(plan, 'card').totalPayments, 2);
      expect(_find(plan, 'loan').totalPayments, 11);
    });

    test('a debt already at zero frees its payment from the start', () {
      final plan = runSnowball([_debt('done', 0, 40), _debt('loan', 600, 60)]);

      expect(_find(plan, 'done').totalPayments, 0);
      expect(_find(plan, 'loan').totalPayments, 6);
    });
  });

  group('interest saved', () {
    test('one debt with no extra saves nothing', () {
      final snowball = DebtSnowball()..debts = [_debt('Credit Card', 5000, 150, apr: 20)];

      final card = snowball.snowBallPayments().single;

      expect(card.interestSaved, 0);
      expect(formatCurrency(card.interestSaved!), '\$0.00');
    });

    test('an extra saves the difference from paying the minimum only', () {
      final baseline = _amortize(5000, 20, 150);
      final faster = _amortize(5000, 20, 200);
      final snowball = DebtSnowball()
        ..extra = 50
        ..debts = [_debt('Credit Card', 5000, 150, apr: 20)];

      final card = snowball.snowBallPayments().single;

      expect(card.totalPayments, faster.months);
      expect(card.baselineMonths, baseline.months);
      expect(card.interestSaved, closeTo(baseline.interest - faster.interest, 0.5));
    });

    test('is never negative and the snowball is never slower, across random plans', () {
      final random = math.Random(42);
      for (int trial = 0; trial < 300; trial++) {
        final List<Debt> debts = List.generate(1 + random.nextInt(5), (i) {
          final double balance = (random.nextInt(2000000)) / 100;
          final double apr = random.nextBool() ? 0 : random.nextInt(3000) / 100;
          final double interest = balance * apr / 1200;
          // Covers the interest and finishes inside the plan's 100 years.
          final double payment = math
              .max(interest * (1.05 + random.nextDouble()) + 5 + random.nextInt(200), balance / 400)
              .ceilToDouble();
          return _debt('d$i', balance, payment, apr: apr);
        });
        final snowball = DebtSnowball()
          ..extra = random.nextInt(4) * 50.0
          ..debts = debts;

        for (final c in snowball.snowBallPayments()) {
          expect(c.paysOff, isTrue);
          expect(c.interestSaved, greaterThanOrEqualTo(0), reason: 'trial $trial');
          expect(c.totalPayments, lessThanOrEqualTo(c.baselineMonths!), reason: 'trial $trial');
          expect(formatCurrency(c.interestSaved!), isNot(contains('-')));
        }
      }
    });
  });

  group('payments that never pay a debt off', () {
    test('a payment below the monthly interest never finishes', () {
      // 1,000 at 24% charges 20 a month; 15 never gets ahead of it.
      final plan = runSnowball([_debt('card', 1000, 15, apr: 24)], maxMonths: 600).single;

      expect(plan.paysOff, isFalse);
      expect(plan.balance, greaterThan(1000));
    });

    test('shows no interest saved when there is nothing to compare', () {
      final snowball = DebtSnowball()..debts = [_debt('card', 1000, 15, apr: 24)];
      expect(snowball.snowBallPayments().single.interestSaved, isNull);
    });

    test('the snowball can rescue it once another debt is paid off', () {
      final snowball = DebtSnowball()..debts = [_debt('small', 100, 100), _debt('card', 1000, 15, apr: 24)];

      final card = _find(snowball.snowBallPayments(), 'card');

      expect(card.paysOff, isTrue);
      // On its own payment it never finishes, so there's no baseline.
      expect(card.baselineMonths, isNull);
      expect(card.interestSaved, isNull);
    });
  });
}
