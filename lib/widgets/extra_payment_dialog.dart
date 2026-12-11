import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:snowbill/models/debt.dart';
import 'package:snowbill/models/money.dart';
import 'package:snowbill/providers/snowball_provider.dart';
import 'package:snowbill/widgets/amount_input_formatter.dart';

/// Asks for a one-time extra payment on [debt] and takes it off the balance.
Future<void> showExtraPaymentDialog(BuildContext context, Debt debt) {
  return showDialog<void>(
    context: context,
    builder: (BuildContext context) => ExtraPaymentDialog(debt: debt),
  );
}

class ExtraPaymentDialog extends StatefulWidget {
  const ExtraPaymentDialog({super.key, required this.debt});

  final Debt debt;

  @override
  State<ExtraPaymentDialog> createState() => _ExtraPaymentDialogState();
}

class _ExtraPaymentDialogState extends State<ExtraPaymentDialog> {
  final TextEditingController amount = TextEditingController();

  double? get parsedAmount {
    final double? value = parseAmount(amount.text);
    return value != null && value > 0 ? value : null;
  }

  @override
  void initState() {
    super.initState();
    amount.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    amount.dispose();
    super.dispose();
  }

  void _save() {
    Provider.of<SnowballProvider>(context, listen: false).makeExtraPayment(widget.debt, parsedAmount!);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final Color accent = theme.colorScheme.secondary;
    final double balance = widget.debt.remainingBalance;
    final double? value = parsedAmount;
    final String note = value == null
        ? 'Balance: ${formatCurrency(balance)}'
        : value >= balance
            ? 'This pays off ${widget.debt.name}.'
            : 'New balance: ${formatCurrency(balance - value)}';

    return AlertDialog(
      backgroundColor: theme.cardColor,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Text(
        'Extra payment',
        style: theme.textTheme.titleLarge!.copyWith(color: Colors.white, fontWeight: FontWeight.w600),
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'A one-time payment to ${widget.debt.name}, on top of the monthly payment. '
            'It comes off the balance today.',
            style: const TextStyle(color: Colors.white70, fontSize: 14),
          ),
          const SizedBox(height: 16),
          TextField(
            key: const Key('extraPaymentAmount'),
            controller: amount,
            autofocus: true,
            style: const TextStyle(color: Colors.white, fontSize: 16),
            cursorColor: accent,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            keyboardAppearance: Brightness.dark,
            inputFormatters: [AmountInputFormatter()],
            onSubmitted: (_) {
              if (parsedAmount != null) _save();
            },
            decoration: InputDecoration(
              labelText: 'Amount',
              prefixText: '\$ ',
              hintText: '0.00',
              helperText: note,
              filled: true,
              fillColor: theme.scaffoldBackgroundColor,
              labelStyle: const TextStyle(color: Colors.white70),
              floatingLabelStyle: TextStyle(color: accent),
              hintStyle: const TextStyle(color: Colors.white30),
              prefixStyle: const TextStyle(color: Colors.white70, fontSize: 16),
              helperStyle: const TextStyle(color: Colors.white54),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: accent, width: 1.5),
              ),
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel', style: TextStyle(color: Colors.white70)),
        ),
        FilledButton(
          key: const Key('saveExtraPayment'),
          style: FilledButton.styleFrom(
            backgroundColor: accent,
            foregroundColor: theme.scaffoldBackgroundColor,
            disabledBackgroundColor: Colors.white12,
            disabledForegroundColor: Colors.white38,
          ),
          onPressed: value == null ? null : _save,
          child: const Text('Add payment'),
        ),
      ],
    );
  }
}
