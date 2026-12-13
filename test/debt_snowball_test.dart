import 'package:flutter_test/flutter_test.dart';
import 'package:snowbill/models/debt.dart';
import 'package:snowbill/models/debtSnowball.dart';

Debt _debt(String name, double balance, double payment) =>
    Debt(name: name, remainingBalance: balance, monthlyPayment: payment, interestRate: 0, createdAt: DateTime(2024));

void main() {
  test('orders debts smallest balance first', () {
    final snowball = DebtSnowball()
      ..debts = [_debt('car', 5000, 250), _debt('card', 500, 50), _debt('loan', 2000, 100)];

    final names = snowball.snowBallPayments().map((c) => c.debt.name).toList();

    expect(names, ['card', 'loan', 'car']);
  });

  test('rolls a paid-off payment into the next debt', () {
    final snowball = DebtSnowball()..debts = [_debt('small', 100, 50), _debt('big', 1000, 100)];

    final results = snowball.snowBallPayments();

    // small is gone in 2 months; big then gets 100 + 50 a month.
    expect(results.first.totalPayments, 2);
    expect(results.last.totalPayments, lessThan(10));
    expect(results.every((c) => !c.hasBalance), isTrue);
  });

  test('survives a save and load round trip', () {
    final snowball = DebtSnowball()
      ..extra = 25
      ..debts = [_debt('card', 500, 50)];

    final restored = DebtSnowball.fromJson(snowball.toMap());

    expect(restored.extra, 25);
    expect(restored.debts.single.name, 'card');
    expect(restored.debts.single.remainingBalance, 500);
  });
}
