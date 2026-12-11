import 'package:intl/intl.dart';
import 'package:snowbill/models/debt.dart';

/// One debt's results in a payoff plan. Money is kept in whole cents so
/// rounding can't drift over hundreds of months.
class DebtCalculationContainer {
  DebtCalculationContainer({required this.debt}) : balanceCents = toCents(debt.remainingBalance);

  final Debt debt;

  /// Balance left in the plan as it runs. Zero once the plan has paid it off.
  int balanceCents;

  /// Months until this debt is paid off in the snowball plan. When
  /// [paysOff] is false this is the length of the plan that was tried.
  int totalPayments = 0;

  /// Interest the snowball plan pays on this debt.
  int interestCents = 0;

  /// False when the plan never pays this debt off, because its payment
  /// doesn't cover its interest and no snowball money ever reaches it.
  bool paysOff = true;

  /// Interest this debt would cost on its own monthly payment, with no extra
  /// and nothing rolled over. Null when its payment alone never pays it off.
  int? baselineInterestCents;

  /// Months this debt would take on its own monthly payment. Null when its
  /// payment alone never pays it off.
  int? baselineMonths;

  static int toCents(double amount) => (amount * 100).round();

  double get balance => balanceCents / 100;

  bool get hasBalance => balanceCents > 0;

  double get interestPaid => interestCents / 100;

  /// Interest saved by the snowball compared with paying only this debt's
  /// own monthly payment. Never below zero. Null when there's nothing to
  /// compare: the debt never gets paid off on its own payment, or never
  /// gets paid off at all.
  double? get interestSaved {
    final int? baseline = baselineInterestCents;
    if (baseline == null || !paysOff) return null;
    final int saved = baseline - interestCents;
    return saved <= 0 ? 0 : saved / 100;
  }

  String get payoffMonthString {
    final DateTime today = DateTime.now();
    final DateTime payoffDate = DateTime(today.year, today.month + totalPayments);
    return DateFormat('MM/yy').format(payoffDate);
  }
}
