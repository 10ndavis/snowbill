import 'dart:math' as math;

/// Works out a debt's interest rate from whatever the user knows, and the
/// other figures from the rate. Rates are APR in percent (19.99 means
/// 19.99% a year), compounded monthly, with a fixed monthly payment.
class InterestSolver {
  InterestSolver._();

  /// The highest APR the solver will report. Anything above this is treated
  /// as "no sensible rate fits these numbers".
  static const double maxApr = 200;

  /// Interest charged in one month on [balance] at [apr].
  static double monthlyInterest(double balance, double apr) => balance * apr / 1200;

  /// Whether [payment] covers more than a month's interest, so the debt
  /// shrinks. At 0% any positive payment does.
  static bool paymentCoversInterest(double balance, double payment, double apr) {
    if (payment <= 0) return false;
    return payment > monthlyInterest(balance, apr);
  }

  /// Months (possibly fractional) to pay [balance] off at [payment] a month
  /// and [apr]. Null when the payment never pays it off.
  static double? monthsToPayoff(double balance, double payment, double apr) {
    if (balance <= 0) return 0;
    if (!paymentCoversInterest(balance, payment, apr)) return null;
    final double r = apr / 1200;
    if (r == 0) return balance / payment;
    return -math.log(1 - r * balance / payment) / math.log(1 + r);
  }

  /// Monthly payment that pays [balance] off in [months] at [apr].
  static double paymentFor(double balance, double months, double apr) {
    final double r = apr / 1200;
    if (r == 0) return balance / months;
    return balance * r / (1 - math.pow(1 + r, -months));
  }

  /// The APR at which [payment] a month pays [balance] off in exactly
  /// [months]. Null when no rate between 0% and [maxApr] fits, for example
  /// when the payment would clear the balance sooner even at 0%.
  static double? aprFromMonths(double balance, double payment, double months) {
    if (balance <= 0 || payment <= 0 || months <= 0) return null;
    final double atZero = balance / months;
    // Within a cent of the 0% payment counts as 0%.
    if ((payment - atZero).abs() < 0.005) return 0;
    if (payment < atZero) return null;
    if (payment > paymentFor(balance, months, maxApr)) return null;

    // The payment rises with the rate, so a bisection converges.
    double low = 0;
    double high = maxApr;
    for (int i = 0; i < 100; i++) {
      final double mid = (low + high) / 2;
      if (paymentFor(balance, months, mid) < payment) {
        low = mid;
      } else {
        high = mid;
      }
    }
    return (low + high) / 2;
  }

  /// APR from one month's interest charge on a card or line of credit.
  /// Null when the numbers can't give a rate.
  static double? aprFromInterestCharge(double balance, double charge) {
    if (balance <= 0 || charge < 0) return null;
    final double apr = charge / balance * 1200;
    return apr > maxApr ? null : apr;
  }

  /// Whole calendar months from [from] to [to], at least 1. [to] in the
  /// same month or earlier returns null.
  static int? monthsUntil(DateTime from, DateTime to) {
    final int months = (to.year - from.year) * 12 + to.month - from.month;
    return months < 1 ? null : months;
  }

  /// The month a debt is paid off, [months] from [from], rounded up to a
  /// whole month.
  static DateTime payoffMonth(DateTime from, double months) {
    return DateTime(from.year, from.month + months.ceil());
  }
}
