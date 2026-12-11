import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:snowbill/models/debt_calculation_container.dart';
import 'package:snowbill/providers/snowball_provider.dart';

import '../models/debt.dart';

class AddDebtSheet extends StatefulWidget {
  const AddDebtSheet({super.key, this.container});

  final DebtCalculationContainer? container;

  @override
  State<AddDebtSheet> createState() => _AddDebtSheetState();
}

class _AddDebtSheetState extends State<AddDebtSheet> {
  final TextEditingController name = TextEditingController();

  final TextEditingController monthlyPayment = TextEditingController();

  final TextEditingController remainingBalance = TextEditingController();

  final TextEditingController interestRate = TextEditingController();

  final TextEditingController paymentDay = TextEditingController();

  int? get parsedPaymentDay {
    final int? day = int.tryParse(paymentDay.text);
    return day != null && day >= 1 && day <= 31 ? day : null;
  }

  bool get formComplete =>
      name.text.isNotEmpty &&
      monthlyPayment.text.isNotEmpty &&
      remainingBalance.text.isNotEmpty &&
      interestRate.text.isNotEmpty &&
      parsedPaymentDay != null;

  @override
  void initState() {
    if (widget.container != null) {
      name.text = widget.container!.debt.name;
      monthlyPayment.text = widget.container!.debt.monthlyPayment.toStringAsFixed(2);
      remainingBalance.text = widget.container!.debt.remainingBalance.toStringAsFixed(2);
      interestRate.text = widget.container!.debt.interestRate.toStringAsFixed(2);
      paymentDay.text = widget.container!.debt.paymentDay.toString();
    } else {
      paymentDay.text = DateTime.now().day.toString();
    }

    name.addListener(() {
      setState(() {
        // set state on update
      });
    });

    monthlyPayment.addListener(() {
      setState(() {
        // set state on update
      });
    });

    remainingBalance.addListener(() {
      setState(() {
        // set state on update
      });
    });

    interestRate.addListener(() {
      setState(() {
        // set state on update
      });
    });

    paymentDay.addListener(() {
      setState(() {
        // set state on update
      });
    });

    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Container(
        padding: EdgeInsets.only(
          left: 16,
          right: 16,
          top: 16,
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        color: Theme.of(context).scaffoldBackgroundColor,
        child: SafeArea(
          child: Center(
            child: Stack(
              children: [
                Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    TextField(
                      cursorColor: Theme.of(context).colorScheme.secondary,
                      controller: name,
                      style: TextStyle(color: Theme.of(context).colorScheme.secondary),
                      keyboardType: TextInputType.name,
                      keyboardAppearance: Brightness.dark,
                      textInputAction: TextInputAction.next,
                      decoration: InputDecoration(
                        label: const Text('Name'),
                        hintStyle: const TextStyle(
                          color: Colors.white30,
                        ),
                        labelStyle: TextStyle(
                          color: Theme.of(context).colorScheme.secondary,
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                        border: InputBorder.none,
                      ),
                    ),
                    TextField(
                      controller: monthlyPayment,
                      style: TextStyle(color: Theme.of(context).colorScheme.secondary),
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      keyboardAppearance: Brightness.dark,
                      textInputAction: TextInputAction.next,
                      cursorColor: Theme.of(context).colorScheme.secondary,
                      decoration: InputDecoration(
                        prefixText: '\$',
                        prefixStyle: TextStyle(
                          color: Theme.of(context).colorScheme.secondary,
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                        label: const Text('Monthly Payment with Interest'),
                        labelStyle: TextStyle(
                          color: Theme.of(context).colorScheme.secondary,
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                        hintStyle: const TextStyle(
                          color: Colors.white30,
                        ),
                        border: InputBorder.none,
                      ),
                    ),
                    TextField(
                      cursorColor: Theme.of(context).colorScheme.secondary,
                      controller: paymentDay,
                      style: TextStyle(color: Theme.of(context).colorScheme.secondary),
                      keyboardType: TextInputType.number,
                      keyboardAppearance: Brightness.dark,
                      textInputAction: TextInputAction.next,
                      decoration: InputDecoration(
                        label: const Text('Payment Due Day (1-31)'),
                        labelStyle: TextStyle(
                          color: Theme.of(context).colorScheme.secondary,
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                        hintStyle: const TextStyle(
                          color: Colors.white30,
                        ),
                        border: InputBorder.none,
                      ),
                    ),
                    TextField(
                      cursorColor: Theme.of(context).colorScheme.secondary,
                      controller: remainingBalance,
                      style: TextStyle(color: Theme.of(context).colorScheme.secondary),
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      keyboardAppearance: Brightness.dark,
                      textInputAction: TextInputAction.done,
                      decoration: InputDecoration(
                        prefixText: '\$',
                        prefixStyle: TextStyle(
                          color: Theme.of(context).colorScheme.secondary,
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                        label: const Text('Balance Remaining with Interest'),
                        labelStyle: TextStyle(
                          color: Theme.of(context).colorScheme.secondary,
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                        hintStyle: const TextStyle(
                          color: Colors.white30,
                        ),
                        border: InputBorder.none,
                      ),
                    ),
                    TextField(
                      cursorColor: Theme.of(context).colorScheme.secondary,
                      controller: interestRate,
                      style: TextStyle(color: Theme.of(context).colorScheme.secondary),
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      keyboardAppearance: Brightness.dark,
                      textInputAction: TextInputAction.done,
                      decoration: InputDecoration(
                        label: const Text('Interest Rate'),
                        suffixText: '%',
                        suffixStyle: TextStyle(
                          color: Theme.of(context).colorScheme.secondary,
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                        labelStyle: TextStyle(
                          color: Theme.of(context).colorScheme.secondary,
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                        hintStyle: const TextStyle(
                          color: Colors.white30,
                        ),
                        border: InputBorder.none,
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(top: 24),
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 300),
                        child: formComplete
                            ? SizedBox(
                                child: ElevatedButton(
                                  child: widget.container != null
                                      ? Text(
                                          'Update',
                                          style: TextStyle(color: Theme.of(context).scaffoldBackgroundColor),
                                        )
                                      : Text(
                                          'Add to Snowball',
                                          style: TextStyle(color: Theme.of(context).scaffoldBackgroundColor),
                                        ),
                                  onPressed: () {
                                    if (widget.container != null) {
                                      Provider.of<SnowballProvider>(context, listen: false).updateDebt(
                                        widget.container!.debt,
                                        Debt(
                                          monthlyPayment: double.parse(monthlyPayment.text),
                                          name: name.text,
                                          remainingBalance: double.parse(remainingBalance.text),
                                          createdAt: widget.container!.debt.createdAt,
                                          interestRate: double.parse(interestRate.text),
                                          paymentDay: parsedPaymentDay,
                                        ),
                                      );
                                    } else {
                                      Provider.of<SnowballProvider>(context, listen: false).addDebt(
                                        Debt(
                                          monthlyPayment: double.parse(monthlyPayment.text),
                                          name: name.text,
                                          remainingBalance: double.parse(remainingBalance.text),
                                          createdAt: DateTime.now(),
                                          interestRate: double.parse(interestRate.text),
                                          paymentDay: parsedPaymentDay,
                                        ),
                                      );
                                    }

                                    Navigator.pop(context);
                                  },
                                ),
                              )
                            : Opacity(
                                opacity: 0,
                                child: ElevatedButton(
                                  child: const Text('Close BottomSheet'),
                                  onPressed: () {},
                                ),
                              ),
                      ),
                    ),
                  ],
                ),
                if (widget.container != null)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      IconButton(
                        onPressed: () {
                          Navigator.of(context).pop();
                          Provider.of<SnowballProvider>(context, listen: false).deleteDebt(widget.container!.debt);
                        },
                        icon: const Icon(
                          Icons.delete,
                          color: Colors.redAccent,
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
