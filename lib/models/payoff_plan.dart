import 'package:snowbill/models/debt.dart';
import 'package:snowbill/models/debt_calculation_container.dart';

/// The longest plan the app works out. A debt still open after this many
/// months is treated as never paid off.
const int maxPlanMonths = 1200;

/// Interest for one month on [balanceCents] at [apr] percent a year,
/// compounded monthly and rounded to the cent.
int monthlyInterestCents(int balanceCents, double apr) {
  if (balanceCents <= 0 || apr <= 0) return 0;
  return (balanceCents * apr / 1200).round();
}

/// The order the snowball pays debts in: smallest balance first. Ties keep
/// the order the debts were added.
List<Debt> snowballOrder(Iterable<Debt> debts) {
  final List<Debt> ordered = debts.toList();
  final Map<Debt, int> added = {for (int i = 0; i < ordered.length; i++) ordered[i]: i};
  ordered.sort((a, b) {
    final int byBalance = a.remainingBalance.compareTo(b.remainingBalance);
    return byBalance != 0 ? byBalance : added[a]!.compareTo(added[b]!);
  });
  return ordered;
}

/// Runs the debt snowball month by month.
///
/// Each month, in this order:
/// 1. Every open debt is charged a month of interest.
/// 2. Every open debt gets its own monthly payment, capped at what it owes.
///    Whatever a final payment doesn't need joins this month's snowball.
/// 3. The snowball (the monthly [extra], plus the payments of debts paid off
///    in earlier months, plus any unused final payment) goes to the open
///    debts in [snowballOrder], smallest balance first, moving on to the next
///    debt when one is cleared.
/// 4. A debt paid off this month frees its payment for the snowball from
///    next month on.
List<DebtCalculationContainer> runSnowball(
  Iterable<Debt> debts, {
  double extra = 0,
  int maxMonths = maxPlanMonths,
}) {
  final List<DebtCalculationContainer> plan =
      snowballOrder(debts).map((Debt debt) => DebtCalculationContainer(debt: debt)).toList();
  final int extraCents = extra > 0 ? DebtCalculationContainer.toCents(extra) : 0;

  int freedCents = 0;
  for (final DebtCalculationContainer item in plan) {
    if (!item.hasBalance) {
      item.balanceCents = 0;
      freedCents += DebtCalculationContainer.toCents(item.debt.monthlyPayment);
    }
  }

  int month = 0;
  while (month < maxMonths && plan.any((item) => item.hasBalance)) {
    month++;
    final List<DebtCalculationContainer> open = plan.where((item) => item.hasBalance).toList();

    for (final DebtCalculationContainer item in open) {
      final int interest = monthlyInterestCents(item.balanceCents, item.debt.interestRate);
      item.balanceCents += interest;
      item.interestCents += interest;
    }

    int snowballCents = extraCents + freedCents;
    for (final DebtCalculationContainer item in open) {
      final int minimum = DebtCalculationContainer.toCents(item.debt.monthlyPayment);
      if (minimum <= 0) continue;
      final int pay = minimum < item.balanceCents ? minimum : item.balanceCents;
      item.balanceCents -= pay;
      snowballCents += minimum - pay;
    }

    for (final DebtCalculationContainer item in open) {
      if (snowballCents <= 0) break;
      if (!item.hasBalance) continue;
      final int pay = snowballCents < item.balanceCents ? snowballCents : item.balanceCents;
      item.balanceCents -= pay;
      snowballCents -= pay;
    }

    for (final DebtCalculationContainer item in open) {
      if (!item.hasBalance) {
        item.totalPayments = month;
        freedCents += DebtCalculationContainer.toCents(item.debt.monthlyPayment);
      }
    }
  }

  for (final DebtCalculationContainer item in plan) {
    if (item.hasBalance) {
      item.paysOff = false;
      item.totalPayments = month;
    }
  }
  return plan;
}

/// The snowball plan with each debt's baseline (its own payment alone)
/// filled in, for the interest saved figure.
List<DebtCalculationContainer> snowballPlan(Iterable<Debt> debts, {double extra = 0}) {
  final List<DebtCalculationContainer> plan = runSnowball(debts, extra: extra);
  for (final DebtCalculationContainer item in plan) {
    final DebtCalculationContainer alone = runSnowball([item.debt]).single;
    if (alone.paysOff) {
      item.baselineMonths = alone.totalPayments;
      item.baselineInterestCents = alone.interestCents;
    }
  }
  return plan;
}
