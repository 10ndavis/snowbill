import 'package:flutter_test/flutter_test.dart';
import 'package:snowbill/models/debt.dart';
import 'package:snowbill/models/debtSnowball.dart';
import 'package:snowbill/models/payment_schedule.dart';

Debt _debt(String name, double balance, double payment, int day, {DateTime? createdAt}) => Debt(
      name: name,
      remainingBalance: balance,
      monthlyPayment: payment,
      interestRate: 0,
      createdAt: createdAt ?? DateTime(2026, 1, 1),
      paymentDay: day,
    );

void main() {
  test('uses the last day of short months', () {
    expect(dueDateIn(2026, 2, 31), DateTime(2026, 2, 28));
    expect(dueDateIn(2028, 2, 30), DateTime(2028, 2, 29));
    expect(dueDateIn(2026, 4, 15), DateTime(2026, 4, 15));
  });

  test('counts one payment per debt per month in the window', () {
    final snowball = DebtSnowball()..debts = [_debt('car', 5000, 250, 10)];

    final due = paymentsDueBetween(snowball, DateTime(2026, 3, 1), DateTime(2026, 6, 1));

    expect(due.map((p) => p.dueDate), [DateTime(2026, 3, 10), DateTime(2026, 4, 10), DateTime(2026, 5, 10)]);
    expect(due.every((p) => p.amount == 250), isTrue);
  });

  test('skips payments due before the debt was added', () {
    final snowball = DebtSnowball()..debts = [_debt('card', 500, 50, 5, createdAt: DateTime(2026, 3, 20))];

    final due = paymentsDueBetween(snowball, DateTime(2026, 1, 1), DateTime(2026, 4, 30));

    expect(due.map((p) => p.dueDate), [DateTime(2026, 4, 5)]);
  });

  test('adds the monthly extra to the smallest debt once a month', () {
    final snowball = DebtSnowball()
      ..extra = 100
      ..debts = [_debt('car', 5000, 250, 1), _debt('card', 500, 50, 15)];

    final due = paymentsDueBetween(snowball, DateTime(2026, 3, 31), DateTime(2026, 4, 30));

    expect(due.firstWhere((p) => p.debt.name == 'car').amount, 250);
    expect(due.firstWhere((p) => p.debt.name == 'card').amount, 150);
  });

  test('caps the last payment at the balance and rolls it into the next debt', () {
    final snowball = DebtSnowball()..debts = [_debt('card', 60, 50, 1), _debt('loan', 1000, 100, 2)];

    final due = paymentsDueBetween(snowball, DateTime(2026, 2, 28), DateTime(2026, 5, 31));
    final card = due.where((p) => p.debt.name == 'card').map((p) => p.amount).toList();
    final loan = due.where((p) => p.debt.name == 'loan').map((p) => p.amount).toList();

    expect(card, [50, 10]);
    // March: loan gets its own 100. April: card only needs 10 of its 50, so
    // loan gets the other 40. May: card's whole 50 rolls into loan.
    expect(loan, [100, 140, 150]);
  });

  test('applies paid payments and skips missed ones', () {
    final card = _debt('card', 500, 50, 1);
    final loan = _debt('loan', 1000, 100, 1);
    final payments = [
      DuePayment(debt: card, dueDate: DateTime(2026, 4, 1), amount: 50),
      DuePayment(debt: loan, dueDate: DateTime(2026, 4, 1), amount: 100, paid: false),
      DuePayment(debt: card, dueDate: DateTime(2026, 4, 2), amount: 600, isExtra: true),
    ];

    applyPayments(payments);

    expect(card.remainingBalance, 0);
    expect(loan.remainingBalance, 1000);
  });

  test('loads data saved before payment days existed', () {
    final json = {
      'extra': 0,
      'debts': {
        '0': {
          'monthlyPayment': 50,
          'remainingBalance': 500.5,
          'name': 'card',
          'createdAt': DateTime(2024, 5, 17).toString(),
          'interestRate': 0,
        },
      },
    };

    final snowball = DebtSnowball.fromJson(json);

    expect(snowball.debts.single.paymentDay, 17);
    expect(snowball.debts.single.monthlyPayment, 50.0);
  });
}
