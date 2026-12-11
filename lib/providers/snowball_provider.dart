import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:snowbill/models/debt.dart';
import 'package:snowbill/models/debtSnowball.dart';
import 'package:snowbill/models/payment_schedule.dart';

class SnowballProvider with ChangeNotifier {
  SharedPreferences? _prefs;

  Future<bool> init() async {
    _prefs = await SharedPreferences.getInstance();
    String? snowballJson = _prefs?.getString('snowball');
    if (snowballJson != null) {
      Map<String, dynamic> json = jsonDecode(snowballJson);
      _snowball = DebtSnowball.fromJson(json);
      // persist fields added in newer versions (payment day, last check-in)
      saveToStorage();
    }
    notifyListeners();
    return true;
  }

  void saveToStorage() {
    Map<String, dynamic>? jsonMap = _snowball?.toMap();
    if (jsonMap != null) {
      // print(jsonEncode(jsonMap));
      // String jsonString = jsonEncode(jsonMap);
      // print(jsonString);
      _prefs?.setString('snowball', jsonEncode(_snowball?.toMap()));
    }
  }

  DebtSnowball? _snowball;

  void addDebt(Debt debt) {
    snowball.debts.add(debt);
    saveToStorage();
    notifyListeners();
  }

  void updateDebt(Debt oldDebt, Debt newDebt) {
    List<Debt> found = snowball.debts.where((Debt item) => item == oldDebt).toList();
    if (found.isNotEmpty) {
      Debt foundDebt = found.first;
      foundDebt.name = newDebt.name;
      foundDebt.remainingBalance = newDebt.remainingBalance;
      foundDebt.monthlyPayment = newDebt.monthlyPayment;
      foundDebt.interestRate = newDebt.interestRate;
      foundDebt.paymentDay = newDebt.paymentDay;
      saveToStorage();
      notifyListeners();
    }
  }

  void deleteDebt(Debt debt) {
    snowball.debts.remove(debt);
    saveToStorage();
    notifyListeners();
  }

  void updateExtraPayment(double value) {
    snowball.extra = value;
    saveToStorage();
    notifyListeners();
  }

  /// Takes a one-time extra payment off [debt]'s balance now. Adds no
  /// interest, since the monthly check-in already charges it.
  void makeExtraPayment(Debt debt, double amount, {DateTime? now}) {
    applyPayments([DuePayment(debt: debt, dueDate: now ?? DateTime.now(), amount: amount, isExtra: true)]);
    saveToStorage();
    notifyListeners();
  }

  /// Payments that came due since the user last confirmed payments.
  List<DuePayment> pendingPayments({DateTime? now}) {
    return paymentsDueBetween(snowball, snowball.lastCheckedAt, now ?? DateTime.now());
  }

  /// Applies the confirmed payments and moves the check-in date to [now], so
  /// the same payments are not offered again.
  void recordPayments(List<DuePayment> payments, {DateTime? now}) {
    applyPayments(payments);
    snowball.lastCheckedAt = now ?? DateTime.now();
    saveToStorage();
    notifyListeners();
  }

  DebtSnowball get snowball {
    return _snowball ??= DebtSnowball();
  }

  set snowball(DebtSnowball snowball) {
    _snowball = snowball;
    saveToStorage();

    notifyListeners();
  }
}
