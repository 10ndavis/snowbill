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
///
/// [onMonth], if given, is called after each month with the month number and
/// the plan as it stands then.
List<DebtCalculationContainer> runSnowball(
  Iterable<Debt> debts, {
  double extra = 0,
  int maxMonths = maxPlanMonths,
  void Function(int month, List<DebtCalculationContainer> plan)? onMonth,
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

    // The first open debt in snowball order is the one the snowball goes to
    // this month. Remember when it first got there and how big it was.
    final DebtCalculationContainer target = open.first;
    if (target.snowballStartMonth == null) {
      target.snowballStartMonth = month;
      target.snowballCents = extraCents + freedCents;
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
    onMonth?.call(month, plan);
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

/// Total months and interest for a whole plan.
class PlanTotals {
  const PlanTotals({required this.months, required this.interestCents});

  /// Months until every debt is paid off. Null when some debt never is.
  final int? months;

  /// Interest paid across every debt over the plan.
  final int interestCents;

  factory PlanTotals.of(List<DebtCalculationContainer> plan) {
    int months = 0;
    int interest = 0;
    bool paysOff = true;
    for (final DebtCalculationContainer item in plan) {
      interest += item.interestCents;
      if (!item.paysOff) paysOff = false;
      if (item.totalPayments > months) months = item.totalPayments;
    }
    return PlanTotals(months: paysOff ? months : null, interestCents: interest);
  }
}

/// What the monthly [extra] does compared with the same debts and no extra.
class ExtraImpact {
  const ExtraImpact({required this.withExtra, required this.withoutExtra});

  final PlanTotals withExtra;
  final PlanTotals withoutExtra;

  /// Months sooner the debts are paid off. Null when either plan never
  /// finishes, since there's no date to compare.
  int? get monthsSooner {
    final int? a = withExtra.months;
    final int? b = withoutExtra.months;
    if (a == null || b == null) return null;
    return b - a;
  }

  /// Interest saved by the extra. Only meaningful when both plans finish.
  int? get interestSavedCents {
    if (withExtra.months == null || withoutExtra.months == null) return null;
    final int saved = withoutExtra.interestCents - withExtra.interestCents;
    return saved < 0 ? 0 : saved;
  }

  /// True when the extra is what lets every debt get paid off.
  bool get extraMakesItPayable => withExtra.months != null && withoutExtra.months == null;
}

/// Compares the plan with [extra] against the plan with no extra. Null when
/// there's no extra or no debts.
ExtraImpact? extraImpact(Iterable<Debt> debts, double extra) {
  if (extra <= 0 || debts.isEmpty) return null;
  return ExtraImpact(
    withExtra: PlanTotals.of(runSnowball(debts, extra: extra)),
    withoutExtra: PlanTotals.of(runSnowball(debts)),
  );
}

/// Total balance left across every debt, in cents: today first, then after
/// each month of the plan, until everything is paid off or the plan stops.
List<int> balanceByMonth(Iterable<Debt> debts, {double extra = 0, int maxMonths = maxPlanMonths}) {
  final List<int> totals = [];
  final List<DebtCalculationContainer> start =
      debts.map((Debt debt) => DebtCalculationContainer(debt: debt)).toList();
  totals.add(start.fold<int>(0, (int sum, item) => sum + (item.balanceCents > 0 ? item.balanceCents : 0)));
  runSnowball(
    debts,
    extra: extra,
    maxMonths: maxMonths,
    onMonth: (int month, List<DebtCalculationContainer> plan) {
      totals.add(plan.fold<int>(0, (int sum, item) => sum + item.balanceCents));
    },
  );
  return totals;
}
