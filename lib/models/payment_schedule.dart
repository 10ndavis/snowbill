import 'package:snowbill/models/debt.dart';
import 'package:snowbill/models/debtSnowball.dart';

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
/// Each debt gets its own monthly payment. Each month, the debt with the
/// smallest remaining balance also gets the snowball: the monthly extra plus
/// the payments of debts paid off before that month. A payment never exceeds
/// what is left on the debt; whatever a final payment doesn't need goes to the
/// next debt due later that month. A debt created after [from] only counts
/// payments due after it was added.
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

  events.sort((a, b) {
    final int byDate = a.date.compareTo(b.date);
    if (byDate != 0) return byDate;
    return balances[a.debt]!.compareTo(balances[b.debt]!);
  });

  // money available to the smallest debt each month, keyed by year * 12 + month
  final Map<int, double> snowballPool = {};
  final List<DuePayment> payments = [];

  for (final event in events) {
    final double balance = balances[event.debt]!;
    if (balance <= 0) continue;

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

    final List<Debt> open = balances.keys.where((Debt debt) => balances[debt]! > 0).toList()
      ..sort((a, b) => balances[a]!.compareTo(balances[b]!));
    if (open.first == event.debt) {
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

/// Applies the confirmed [payments] to each debt's balance. Missed payments and
/// zero amounts change nothing, and no balance goes below zero.
void applyPayments(Iterable<DuePayment> payments) {
  for (final DuePayment payment in payments) {
    if (!payment.paid || payment.amount <= 0) continue;
    final double next = _roundCents(payment.debt.remainingBalance - payment.amount);
    payment.debt.remainingBalance = next < 0 ? 0 : next;
  }
}
