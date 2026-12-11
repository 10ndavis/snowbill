class Debt {
  Debt({
    required this.monthlyPayment,
    required this.remainingBalance,
    required this.name,
    required this.createdAt,
    required this.interestRate,
    int? paymentDay,
  }) : paymentDay = paymentDay ?? createdAt.day;
  double monthlyPayment;
  double remainingBalance;
  String name;
  DateTime createdAt;
  double interestRate;

  /// Day of the month the payment is due (1-31). Months that are shorter use
  /// their last day. Debts saved before this existed default to the day they
  /// were added.
  int paymentDay;

  Map<String, dynamic> toMap() {
    return {
      'monthlyPayment': monthlyPayment,
      'remainingBalance': remainingBalance,
      'name': name,
      'createdAt': createdAt.toString(),
      'interestRate': interestRate,
      'paymentDay': paymentDay,
    };
  }
}
