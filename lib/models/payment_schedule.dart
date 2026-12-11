import 'package:snowbill/models/debt.dart';
import 'package:snowbill/models/debtSnowball.dart';
import 'package:snowbill/models/payoff_plan.dart';

/// One payment the user is asked to confirm when the app opens.
///
/// [amount] and [paid] are mutable so the review sheet can edit them in place.
class DuePayment {
  DuePayment({
    required this.debt,
    required this.dueDate,
    required this.amount,
    this.paid = true,
    this.isExtra = false,
  });

  Debt debt;
  final DateTime dueDate;
  double amount;
  bool paid;

  /// An extra payment the user added during review, not a scheduled one.
  final bool isExtra;
}

/// The due date for [day] in the given month, using the month's last day when
/// [day] is past it (a payment due on the 31st is due Feb 28 in February).
DateTime dueDateIn(int year, int month, int day) {
  final int lastDay = DateTime(year, month + 1, 0).day;
  return DateTime(year, month, day > lastDay ? lastDay : day);
}

double _roundCents(double value) => (value * 100).round() / 100;

/// Every payment that came due after [from] and on or before [to], oldest
/// first, with the amount the snowball plan expects for each.
///
/// This follows the same rules as the payoff plan ([runSnowball]): each due
/// date first charges the debt a month of interest, then the debt gets its
/// own monthly payment. Each month, the first open debt in snowball order
/// (smallest balance first) also gets the snowball: the monthly extra plus
/// the payments of debts paid off before that month. A payment never exceeds
/// what is owed; whatever a final payment doesn't need goes to the next debt
/// due later that month. A debt created after [from] only counts payments
/// due after it was added.
List<DuePayment> paymentsDueBetween(DebtSnowball snowball, DateTime from, DateTime to) {
  final List<({Debt debt, DateTime date})> events = [];

  for (final Debt debt in snowball.debts) {
    if (debt.remainingBalance <= 0 || debt.monthlyPayment <= 0) continue;

    final DateTime start = debt.createdAt.isAfter(from) ? debt.createdAt : from;
    int year = start.year;
    int month = start.month;
    while (DateTime(year, month).compareTo(DateTime(to.year, to.month)) <= 0) {
      final DateTime due = dueDateIn(year, month, debt.paymentDay);
      if (due.isAfter(start) && !due.isAfter(to)) {
        events.add((debt: debt, date: due));
      }
      month++;
      if (month > 12) {
        month = 1;
        year++;
      }
    }
  }

  final Map<Debt, double> balances = {for (final Debt debt in snowball.debts) debt: debt.remainingBalance};
  final List<Debt> order = snowballOrder(snowball.debts);

  events.sort((a, b) {
    final int byDate = a.date.compareTo(b.date);
    if (byDate != 0) return byDate;
    return order.indexOf(a.debt).compareTo(order.indexOf(b.debt));
  });

  // money available to the smallest debt each month, keyed by year * 12 + month
  final Map<int, double> snowballPool = {};
  final List<DuePayment> payments = [];

  for (final event in events) {
    if (balances[event.debt]! <= 0) continue;
    final double interest = monthlyInterestCents(
          (balances[event.debt]! * 100).round(),
          event.debt.interestRate,
        ) /
        100;
    final double balance = _roundCents(balances[event.debt]! + interest);

    final int monthKey = event.date.year * 12 + event.date.month;
    // events are in date order, so this runs before any payoff in the month
    snowballPool.putIfAbsent(
      monthKey,
      () =>
          snowball.extra +
          balances.keys
              .where((Debt debt) => balances[debt]! <= 0)
              .fold<double>(0, (double acc, Debt debt) => acc + debt.monthlyPayment),
    );

    double amount = event.debt.monthlyPayment;

    final Debt firstOpen = order.firstWhere((Debt debt) => balances[debt]! > 0);
    if (firstOpen == event.debt) {
      amount += snowballPool[monthKey]!;
      snowballPool[monthKey] = 0;
    }

    if (amount > balance) {
      snowballPool[monthKey] = snowballPool[monthKey]! + amount - balance;
      amount = balance;
    }
    amount = _roundCents(amount);
    balances[event.debt] = _roundCents(balance - amount);
    payments.add(DuePayment(debt: event.debt, dueDate: event.date, amount: amount));
  }

  return payments;
}

/// Applies the confirmed [payments] to each debt's balance, in order. Each
/// scheduled payment stands for a month, so the debt is charged that
/// month's interest on its balance first, whether the payment was made or
/// missed. Extra payments add no interest. Missed payments and zero amounts
/// take nothing off, and no balance goes below zero.
void applyPayments(Iterable<DuePayment> payments) {
  for (final DuePayment payment in payments) {
    final Debt debt = payment.debt;
    int cents = (debt.remainingBalance * 100).round();
    if (!payment.isExtra) cents += monthlyInterestCents(cents, debt.interestRate);
    if (payment.paid && payment.amount > 0) cents -= (payment.amount * 100).round();
    debt.remainingBalance = cents <= 0 ? 0 : cents / 100;
  }
}
