// ignore_for_file: file_names

import 'package:snowbill/models/debt.dart';
import 'package:snowbill/models/debt_calculation_container.dart';
import 'package:snowbill/models/payoff_plan.dart';

class DebtSnowball {
  DebtSnowball();

  DebtSnowball.fromJson(Map<String, dynamic> json) {
    dynamic jsonDebts = json['debts'];

    extra = (json['extra'] as num).toDouble();
    if (json['lastCheckedAt'] != null) {
      lastCheckedAt = DateTime.parse(json['lastCheckedAt']);
    }
    debts = jsonDebts.values.map<Debt>((dynamic debt) {
      return Debt(
        monthlyPayment: (debt['monthlyPayment'] as num).toDouble(),
        remainingBalance: (debt['remainingBalance'] as num).toDouble(),
        name: debt['name'],
        createdAt: DateTime.parse(debt['createdAt']),
        interestRate: (debt['interestRate'] as num).toDouble(),
        paymentDay: debt['paymentDay'],
      );
    }).toList();
  }

  List<Debt> debts = [];
  double extra = 0;

  /// When the user last confirmed payments. Payments due after this are
  /// offered for confirmation the next time the app opens. Data saved before
  /// this existed starts counting from the first launch after the update.
  DateTime lastCheckedAt = DateTime.now();

  double get totalDebt => debts.fold(0, (acc, current) => acc += current.remainingBalance);

  /// The payoff plan, smallest balance first. See [runSnowball] for how
  /// each month is worked out.
  List<DebtCalculationContainer> snowBallPayments() {
    if (debts.isEmpty) return [];
    return snowballPlan(debts, extra: extra);
  }

  Map<String, dynamic> toMap() {
    return {
      'extra': extra,
      'lastCheckedAt': lastCheckedAt.toIso8601String(),
      'debts': debts.toMap(),
    };
  }
}

extension SnowballExtension on List<Debt> {
  Map<String, Map<String, dynamic>> toMap() {
    List<Map<String, dynamic>> results = map((Debt debt) {
      return debt.toMap();
    }).toList();
    Map<String, Map<String, dynamic>> resultMap = {};
    for (int i = 0; i < results.length; i++) {
      resultMap['$i'] = results[i];
    }

    return resultMap;
  }
}
