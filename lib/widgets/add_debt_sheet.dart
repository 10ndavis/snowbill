import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:snowbill/models/debt_calculation_container.dart';
import 'package:snowbill/models/interest_solver.dart';
import 'package:snowbill/models/money.dart';
import 'package:snowbill/providers/snowball_provider.dart';
import 'package:snowbill/widgets/amount_input_formatter.dart';

import '../models/debt.dart';

/// Which interest field the user filled in. The other three are worked out
/// from it.
enum RateSource { apr, monthsLeft, payoffDate, interestCharge }

class AddDebtSheet extends StatefulWidget {
  const AddDebtSheet({super.key, this.container, this.now});

  final DebtCalculationContainer? container;

  /// Today, for tests. Defaults to the real date.
  final DateTime? now;

  @override
  State<AddDebtSheet> createState() => _AddDebtSheetState();
}

class _AddDebtSheetState extends State<AddDebtSheet> {
  final TextEditingController name = TextEditingController();
  final TextEditingController balance = TextEditingController();
  final TextEditingController payment = TextEditingController();
  final TextEditingController paymentDay = TextEditingController();

  final TextEditingController apr = TextEditingController();
  final TextEditingController monthsLeft = TextEditingController();
  final TextEditingController payoffDate = TextEditingController();
  final TextEditingController interestCharge = TextEditingController();

  static final DateFormat _monthFormat = DateFormat('MMM yyyy');

  DateTime get _now => widget.now ?? DateTime.now();

  RateSource? source;
  DateTime? payoff;
  bool _syncing = false;

  /// A problem with the interest field the user filled in. Blocks saving.
  String? rateError;

  /// A heads-up that doesn't block saving, like a payment that never pays
  /// the debt off.
  String? rateWarning;

  bool get isEditing => widget.container != null;

  int? get parsedPaymentDay {
    final int? day = int.tryParse(paymentDay.text);
    return day != null && day >= 1 && day <= 31 ? day : null;
  }

  double? get parsedBalance => parseAmount(balance.text);
  double? get parsedPayment => parseAmount(payment.text);

  bool get formComplete =>
      name.text.trim().isNotEmpty &&
      parsedBalance != null &&
      (parsedPayment ?? 0) > 0 &&
      parsedPaymentDay != null &&
      rateError == null;

  @override
  void initState() {
    super.initState();
    final Debt? debt = widget.container?.debt;
    if (debt != null) {
      name.text = debt.name;
      balance.text = formatAmountForInput(debt.remainingBalance);
      payment.text = formatAmountForInput(debt.monthlyPayment);
      paymentDay.text = debt.paymentDay.toString();
      apr.text = _formatApr(debt.interestRate);
      source = RateSource.apr;
      _recompute();
    } else {
      paymentDay.text = _now.day.toString();
    }

    name.addListener(_refresh);
    paymentDay.addListener(_refresh);
    balance.addListener(_onAmountsChanged);
    payment.addListener(_onAmountsChanged);
    apr.addListener(() => _onRateFieldChanged(RateSource.apr, apr));
    monthsLeft.addListener(() => _onRateFieldChanged(RateSource.monthsLeft, monthsLeft));
    interestCharge.addListener(() => _onRateFieldChanged(RateSource.interestCharge, interestCharge));
  }

  @override
  void dispose() {
    for (final TextEditingController controller in [
      name,
      balance,
      payment,
      paymentDay,
      apr,
      monthsLeft,
      payoffDate,
      interestCharge,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  void _refresh() => setState(() {});

  void _onAmountsChanged() {
    if (_syncing) return;
    setState(_recompute);
  }

  void _onRateFieldChanged(RateSource field, TextEditingController controller) {
    if (_syncing) return;
    setState(() {
      if (controller.text.trim().isEmpty) {
        if (source == field) {
          source = null;
          payoff = null;
          _clearRateFields();
        }
      } else {
        source = field;
      }
      _recompute();
    });
  }

  Future<void> _pickPayoffDate() async {
    final DateTime now = _now;
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: payoff ?? DateTime(now.year + 1, now.month, 1),
      firstDate: DateTime(now.year, now.month + 1, 1),
      lastDate: DateTime(now.year + 50, 12, 31),
      initialDatePickerMode: DatePickerMode.year,
      helpText: 'Month it will be paid off',
    );
    if (picked == null || !mounted) return;
    setState(() {
      payoff = DateTime(picked.year, picked.month);
      source = RateSource.payoffDate;
      _recompute();
    });
  }

  void _clearPayoffDate() {
    setState(() {
      payoff = null;
      if (source == RateSource.payoffDate) {
        source = null;
        _clearRateFields();
      }
      _recompute();
    });
  }

  void _clearRateFields() {
    _syncing = true;
    apr.clear();
    monthsLeft.clear();
    payoffDate.clear();
    interestCharge.clear();
    _syncing = false;
  }

  void _setField(TextEditingController controller, String text) {
    if (controller.text == text) return;
    controller.value = TextEditingValue(text: text, selection: TextSelection.collapsed(offset: text.length));
  }

  static String _formatApr(double value) => value.toStringAsFixed(2);

  /// Works out the interest rate from whichever field the user filled in,
  /// then fills in the other three from it.
  void _recompute() {
    rateError = null;
    rateWarning = null;
    final RateSource? from = source;
    if (from == null) return;

    final double? b = parsedBalance;
    final double? p = parsedPayment;
    double? rate;
    int? months;

    switch (from) {
      case RateSource.apr:
        rate = double.tryParse(apr.text);
        if (rate != null && rate > InterestSolver.maxApr) {
          rateError = 'Use a rate under ${InterestSolver.maxApr.toStringAsFixed(0)}%';
          rate = null;
        }
      case RateSource.monthsLeft:
      case RateSource.payoffDate:
        if (from == RateSource.monthsLeft) {
          months = int.tryParse(monthsLeft.text);
          if (months != null && months < 1) {
            rateError = 'Use at least 1 month';
            months = null;
          }
        } else if (payoff != null) {
          months = InterestSolver.monthsUntil(_now, payoff!);
          if (months == null) rateError = 'Pick a month after this one';
        }
        if (months != null) {
          if (b == null || p == null || p <= 0) {
            rateWarning = 'Enter the balance and monthly payment to work out the rate.';
          } else {
            rate = InterestSolver.aprFromMonths(b, p, months.toDouble());
            if (rate == null) {
              rateError = p * months < b
                  ? 'At ${formatCurrency(p)} a month this takes longer than $months months, even at 0%.'
                  : 'No rate up to ${InterestSolver.maxApr.toStringAsFixed(0)}% fits $months months. '
                      'Check the numbers.';
            }
          }
        }
      case RateSource.interestCharge:
        final double? charge = parseAmount(interestCharge.text);
        if (charge != null) {
          if (b == null || b <= 0) {
            rateWarning = 'Enter the balance to work out the rate.';
          } else {
            rate = InterestSolver.aprFromInterestCharge(b, charge);
            if (rate == null) rateError = 'That charge is too high for this balance.';
          }
        }
    }

    // Fill in everything but the field the user typed in.
    _syncing = true;
    if (from != RateSource.apr) _setField(apr, rate == null ? '' : _formatApr(rate));

    if (from != RateSource.monthsLeft && from != RateSource.payoffDate) {
      months = null;
      if (rate != null && b != null && p != null && p > 0) {
        final double? exact = InterestSolver.monthsToPayoff(b, p, rate);
        if (exact == null) {
          rateWarning = 'At ${_formatApr(rate)}%, ${formatCurrency(p)} a month doesn\'t cover the interest, '
              'so this balance would never go down.';
        } else {
          months = exact.ceil();
        }
      }
    }
    if (from != RateSource.monthsLeft) _setField(monthsLeft, months?.toString() ?? '');
    if (from != RateSource.payoffDate) {
      payoff = months == null || months == 0 ? null : InterestSolver.payoffMonth(_now, months.toDouble());
    }
    _setField(payoffDate, payoff == null ? '' : _monthFormat.format(payoff!));

    if (from != RateSource.interestCharge) {
      _setField(
        interestCharge,
        rate == null || b == null ? '' : formatAmountForInput(InterestSolver.monthlyInterest(b, rate)),
      );
    }
    _syncing = false;
  }

  void _save() {
    final Debt updated = Debt(
      monthlyPayment: parsedPayment!,
      name: name.text.trim(),
      remainingBalance: parsedBalance!,
      createdAt: widget.container?.debt.createdAt ?? DateTime.now(),
      // Left blank, the rate counts as 0%.
      interestRate: double.tryParse(apr.text) ?? 0,
      paymentDay: parsedPaymentDay,
    );
    final SnowballProvider provider = Provider.of<SnowballProvider>(context, listen: false);
    if (isEditing) {
      provider.updateDebt(widget.container!.debt, updated);
    } else {
      provider.addDebt(updated);
    }
    Navigator.pop(context);
  }

  InputDecoration _decoration(
    BuildContext context, {
    required String label,
    String? hint,
    String? prefix,
    String? suffix,
    String? helper,
    String? error,
    Widget? suffixIcon,
    bool calculated = false,
  }) {
    final Color accent = Theme.of(context).colorScheme.secondary;
    OutlineInputBorder border(Color color, double width) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: width == 0 ? BorderSide.none : BorderSide(color: color, width: width),
        );
    return InputDecoration(
      labelText: label,
      hintText: hint,
      prefixText: prefix,
      suffixText: suffix,
      helperText: calculated ? 'Calculated' : helper,
      errorText: error,
      errorMaxLines: 3,
      helperMaxLines: 2,
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: Theme.of(context).cardColor,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      labelStyle: const TextStyle(color: Colors.white70),
      floatingLabelStyle: TextStyle(color: accent),
      hintStyle: const TextStyle(color: Colors.white30),
      prefixStyle: const TextStyle(color: Colors.white70, fontSize: 16),
      suffixStyle: const TextStyle(color: Colors.white70, fontSize: 16),
      helperStyle: TextStyle(color: calculated ? accent.withValues(alpha: 0.8) : Colors.white54),
      errorStyle: const TextStyle(color: Colors.redAccent),
      border: border(Colors.transparent, 0),
      enabledBorder: border(Colors.transparent, 0),
      focusedBorder: border(accent, 1.5),
      errorBorder: border(Colors.redAccent, 1),
      focusedErrorBorder: border(Colors.redAccent, 1.5),
    );
  }

  bool _isCalculated(RateSource field, TextEditingController controller) =>
      source != null && source != field && controller.text.isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final Color accent = theme.colorScheme.secondary;
    const TextStyle inputStyle = TextStyle(color: Colors.white, fontSize: 16);
    const SizedBox gap = SizedBox(height: 16);

    TextField field({
      required Key key,
      required TextEditingController controller,
      required InputDecoration decoration,
      TextInputType keyboardType = const TextInputType.numberWithOptions(decimal: true),
      List<TextInputFormatter>? formatters,
      TextInputAction action = TextInputAction.next,
      TextCapitalization capitalization = TextCapitalization.none,
    }) {
      return TextField(
        key: key,
        controller: controller,
        style: inputStyle,
        cursorColor: accent,
        keyboardType: keyboardType,
        keyboardAppearance: Brightness.dark,
        textInputAction: action,
        textCapitalization: capitalization,
        inputFormatters: formatters,
        decoration: decoration,
      );
    }

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Row(
                children: [
                  Expanded(
                    child: Text(
                      isEditing ? 'Edit debt' : 'Add a debt',
                      style: theme.textTheme.titleLarge!.copyWith(color: Colors.white, fontWeight: FontWeight.w600),
                    ),
                  ),
                  if (isEditing)
                    IconButton(
                      tooltip: 'Delete debt',
                      onPressed: () {
                        Navigator.of(context).pop();
                        Provider.of<SnowballProvider>(context, listen: false).deleteDebt(widget.container!.debt);
                      },
                      icon: const Icon(Icons.delete_outline, color: Colors.redAccent),
                    ),
                ],
              ),
              const SizedBox(height: 20),
              field(
                key: const Key('name'),
                controller: name,
                keyboardType: TextInputType.text,
                capitalization: TextCapitalization.words,
                decoration: _decoration(context, label: 'Name', hint: 'Credit card, car loan…'),
              ),
              gap,
              field(
                key: const Key('balance'),
                controller: balance,
                formatters: [AmountInputFormatter()],
                decoration: _decoration(
                  context,
                  label: 'Balance owed',
                  prefix: '\$ ',
                  hint: '0.00',
                  helper: 'What it would take to pay it off today',
                ),
              ),
              gap,
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 3,
                    child: field(
                      key: const Key('payment'),
                      controller: payment,
                      formatters: [AmountInputFormatter()],
                      decoration: _decoration(context, label: 'Monthly payment', prefix: '\$ ', hint: '0.00'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: field(
                      key: const Key('dueDay'),
                      controller: paymentDay,
                      keyboardType: TextInputType.number,
                      formatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(2)],
                      decoration: _decoration(
                        context,
                        label: 'Due day',
                        helper: 'Day of the month',
                        error: paymentDay.text.isNotEmpty && parsedPaymentDay == null ? 'Use 1 to 31' : null,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 28),
              Text(
                'Interest',
                style: theme.textTheme.titleMedium!.copyWith(color: Colors.white, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 4),
              const Text(
                'Optional. Fill in whichever one you know and the rest are worked out for you.',
                style: TextStyle(color: Colors.white54, fontSize: 13),
              ),
              const SizedBox(height: 16),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: field(
                      key: const Key('apr'),
                      controller: apr,
                      formatters: [AmountInputFormatter(decimals: 3, groupThousands: false)],
                      decoration: _decoration(
                        context,
                        label: 'Interest rate',
                        suffix: '%',
                        helper: 'APR',
                        calculated: _isCalculated(RateSource.apr, apr),
                        error: source == RateSource.apr ? rateError : null,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: field(
                      key: const Key('monthsLeft'),
                      controller: monthsLeft,
                      keyboardType: TextInputType.number,
                      formatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(3)],
                      decoration: _decoration(
                        context,
                        label: 'Months left',
                        calculated: _isCalculated(RateSource.monthsLeft, monthsLeft),
                        error: source == RateSource.monthsLeft ? rateError : null,
                      ),
                    ),
                  ),
                ],
              ),
              gap,
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: TextField(
                      key: const Key('payoffDate'),
                      controller: payoffDate,
                      readOnly: true,
                      style: inputStyle,
                      onTap: _pickPayoffDate,
                      decoration: _decoration(
                        context,
                        label: 'Payoff date',
                        calculated: _isCalculated(RateSource.payoffDate, payoffDate),
                        error: source == RateSource.payoffDate ? rateError : null,
                        suffixIcon: payoff != null && source == RateSource.payoffDate
                            ? IconButton(
                                tooltip: 'Clear payoff date',
                                icon: const Icon(Icons.close, size: 18, color: Colors.white54),
                                onPressed: _clearPayoffDate,
                              )
                            : const Icon(Icons.calendar_month_outlined, size: 18, color: Colors.white54),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: field(
                      key: const Key('interestCharge'),
                      controller: interestCharge,
                      action: TextInputAction.done,
                      formatters: [AmountInputFormatter()],
                      decoration: _decoration(
                        context,
                        label: 'Last interest charge',
                        prefix: '\$ ',
                        helper: 'From your statement',
                        calculated: _isCalculated(RateSource.interestCharge, interestCharge),
                        error: source == RateSource.interestCharge ? rateError : null,
                      ),
                    ),
                  ),
                ],
              ),
              if (rateWarning != null) ...[
                gap,
                Container(
                  key: const Key('rateWarning'),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.amber.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.info_outline, size: 18, color: Colors.amberAccent),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(rateWarning!, style: const TextStyle(color: Colors.amberAccent, fontSize: 13)),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 28),
              SizedBox(
                height: 52,
                child: FilledButton(
                  key: const Key('saveDebt'),
                  style: FilledButton.styleFrom(
                    backgroundColor: accent,
                    foregroundColor: theme.scaffoldBackgroundColor,
                    disabledBackgroundColor: Colors.white12,
                    disabledForegroundColor: Colors.white38,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                  ),
                  onPressed: formComplete ? _save : null,
                  child: Text(isEditing ? 'Save changes' : 'Add to snowball'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
