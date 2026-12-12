import 'package:flutter_test/flutter_test.dart';
import 'package:snowbill/models/interest_solver.dart';

void main() {
  test('payment for a textbook loan', () {
    // \$10,000 at 6% for 60 months is \$193.33 a month.
    expect(InterestSolver.paymentFor(10000, 60, 6), closeTo(193.33, 0.005));
    expect(InterestSolver.paymentFor(1200, 12, 0), 100);
  });

  test('APR from months left recovers the loan rate', () {
    expect(InterestSolver.aprFromMonths(10000, 193.33, 60), closeTo(6.0, 0.01));
    expect(InterestSolver.aprFromMonths(25000, 483.32, 60), closeTo(6.0, 0.01));
    expect(InterestSolver.aprFromMonths(5000, 150, 49.06), closeTo(20.0, 0.05));
  });

  test('APR from months left is 0% when the payment times months is the balance', () {
    expect(InterestSolver.aprFromMonths(1200, 100, 12), 0);
  });

  test('no APR when even 0% would take longer than the months given', () {
    expect(InterestSolver.aprFromMonths(1200, 90, 12), isNull);
  });

  test('no APR when the rate would have to be absurd', () {
    expect(InterestSolver.aprFromMonths(1000, 900, 2), isNull);
  });

  test('no APR from bad inputs', () {
    expect(InterestSolver.aprFromMonths(0, 100, 12), isNull);
    expect(InterestSolver.aprFromMonths(1000, 0, 12), isNull);
    expect(InterestSolver.aprFromMonths(1000, 100, 0), isNull);
  });

  test('APR from last month\'s interest charge', () {
    // \$83.33 on \$5,000 is about 20% a year.
    expect(InterestSolver.aprFromInterestCharge(5000, 83.33), closeTo(20, 0.01));
    expect(InterestSolver.aprFromInterestCharge(5000, 0), 0);
    expect(InterestSolver.aprFromInterestCharge(0, 10), isNull);
    expect(InterestSolver.aprFromInterestCharge(100, 50), isNull);
  });

  test('months to payoff matches the closed form and flags payments that never finish', () {
    expect(InterestSolver.monthsToPayoff(5000, 150, 20), closeTo(49.06, 0.01));
    expect(InterestSolver.monthsToPayoff(1000, 100, 0), 10);
    expect(InterestSolver.monthsToPayoff(1000, 20, 24), isNull);
    expect(InterestSolver.monthsToPayoff(1000, 15, 24), isNull);
    expect(InterestSolver.monthsToPayoff(0, 15, 24), 0);
  });

  test('round trip: rate -> months -> rate', () {
    for (final apr in [0.0, 3.5, 12.0, 24.99]) {
      final months = InterestSolver.monthsToPayoff(8000, 250, apr)!;
      expect(InterestSolver.aprFromMonths(8000, 250, months), closeTo(apr, 0.01));
    }
  });

  test('calendar months between dates', () {
    expect(InterestSolver.monthsUntil(DateTime(2026, 12, 11), DateTime(2027, 12)), 12);
    expect(InterestSolver.monthsUntil(DateTime(2026, 12, 11), DateTime(2026, 12, 31)), isNull);
    expect(InterestSolver.payoffMonth(DateTime(2026, 12, 11), 49.06), DateTime(2031, 2));
  });
}
