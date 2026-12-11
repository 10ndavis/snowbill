import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:snowbill/models/debt.dart';
import 'package:snowbill/models/money.dart';
import 'package:snowbill/widgets/amount_input_formatter.dart';
import 'package:snowbill/models/payment_schedule.dart';
import 'package:snowbill/providers/snowball_provider.dart';

/// Asks the user to confirm payments that came due since they last opened the
/// app, once on launch and again whenever the app comes back to the foreground.
///
/// Dismissing the prompt or the review sheet without answering records the
/// payments as shown, so ignoring the prompt never stalls the plan.
class PaymentCheckIn extends StatefulWidget {
  const PaymentCheckIn({super.key, required this.child});

  final Widget child;

  @override
  State<PaymentCheckIn> createState() => _PaymentCheckInState();
}

class _PaymentCheckInState extends State<PaymentCheckIn> with WidgetsBindingObserver {
  bool _checking = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _check());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _check();
  }

  Future<void> _check() async {
    if (_checking || !mounted) return;
    final SnowballProvider provider = Provider.of<SnowballProvider>(context, listen: false);
    final DateTime now = DateTime.now();
    final List<DuePayment> payments = provider.pendingPayments(now: now);
    if (payments.isEmpty) return;

    _checking = true;
    try {
      final bool? review = await showDialog<bool>(
        context: context,
        builder: (BuildContext context) => _DuePrompt(count: payments.length),
      );
      if (review == true && mounted) {
        await showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          builder: (BuildContext context) => PaymentReviewSheet(payments: payments),
        );
      }
      provider.recordPayments(payments, now: now);
    } finally {
      _checking = false;
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _DuePrompt extends StatelessWidget {
  const _DuePrompt({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final Color accent = Theme.of(context).colorScheme.secondary;
    final String noun = count == 1 ? 'payment' : 'payments';
    return AlertDialog(
      backgroundColor: Theme.of(context).cardColor,
      title: Text('$count $noun came due since you last checked', style: TextStyle(color: accent)),
      content: Text(count == 1 ? 'Was it paid?' : 'All paid?', style: TextStyle(color: accent)),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: Text('Review', style: TextStyle(color: accent)),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(
            count == 1 ? 'Yes' : 'Yes, all',
            style: TextStyle(color: accent, fontWeight: FontWeight.bold),
          ),
        ),
      ],
    );
  }
}

/// Lists each due payment pre-filled, so the user can mark one missed, change
/// its amount, or add an extra payment. Edits apply to [payments] in place.
class PaymentReviewSheet extends StatefulWidget {
  const PaymentReviewSheet({super.key, required this.payments});

  final List<DuePayment> payments;

  @override
  State<PaymentReviewSheet> createState() => _PaymentReviewSheetState();
}

class _PaymentReviewSheetState extends State<PaymentReviewSheet> {
  final DateFormat _dateFormat = DateFormat('MMM d');

  void _addExtra(List<Debt> debts) {
    setState(() {
      widget.payments.add(
        DuePayment(debt: debts.first, dueDate: DateTime.now(), amount: 0, isExtra: true),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final Color accent = Theme.of(context).colorScheme.secondary;
    final List<Debt> openDebts = Provider.of<SnowballProvider>(context, listen: false)
        .snowball
        .debts
        .where((Debt debt) => debt.remainingBalance > 0)
        .toList();

    return Container(
      color: Theme.of(context).scaffoldBackgroundColor,
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.85),
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Review payments', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final DuePayment payment in widget.payments)
                    _PaymentRow(
                      key: ObjectKey(payment),
                      payment: payment,
                      dateLabel: payment.isExtra ? 'Extra' : _dateFormat.format(payment.dueDate),
                      debts: openDebts,
                      onRemove: () => setState(() => widget.payments.remove(payment)),
                    ),
                ],
              ),
            ),
            if (openDebts.isNotEmpty)
              TextButton.icon(
                onPressed: () => _addExtra(openDebts),
                icon: Icon(Icons.add, color: accent),
                label: Text('Add extra payment', style: TextStyle(color: accent)),
              ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: ElevatedButton(
                onPressed: () => Navigator.of(context).pop(),
                child: Text('Save', style: TextStyle(color: Theme.of(context).scaffoldBackgroundColor)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PaymentRow extends StatefulWidget {
  const _PaymentRow({
    super.key,
    required this.payment,
    required this.dateLabel,
    required this.debts,
    required this.onRemove,
  });

  final DuePayment payment;
  final String dateLabel;
  final List<Debt> debts;

  /// Removes an extra payment the user added.
  final VoidCallback onRemove;

  @override
  State<_PaymentRow> createState() => _PaymentRowState();
}

class _PaymentRowState extends State<_PaymentRow> {
  late final TextEditingController _amount;

  @override
  void initState() {
    super.initState();
    _amount = TextEditingController(
      text: widget.payment.amount == 0 ? '' : formatAmountForInput(widget.payment.amount),
    );
    _amount.addListener(() {
      widget.payment.amount = parseAmount(_amount.text) ?? 0;
    });
  }

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final Color accent = Theme.of(context).colorScheme.secondary;
    final DuePayment payment = widget.payment;
    final TextStyle style = TextStyle(color: accent);

    return Card(
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        child: Row(
          children: [
            Expanded(
              flex: 3,
              child: payment.isExtra
                  ? DropdownButton<Debt>(
                      value: payment.debt,
                      isExpanded: true,
                      dropdownColor: Theme.of(context).cardColor,
                      underline: const SizedBox.shrink(),
                      style: style,
                      items: [
                        for (final Debt debt in widget.debts)
                          DropdownMenuItem<Debt>(value: debt, child: Text(debt.name, overflow: TextOverflow.ellipsis)),
                      ],
                      onChanged: (Debt? debt) {
                        if (debt == null) return;
                        setState(() => payment.debt = debt);
                      },
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(payment.debt.name, style: style, overflow: TextOverflow.ellipsis),
                        Text(widget.dateLabel, style: Theme.of(context).textTheme.bodySmall),
                      ],
                    ),
            ),
            Expanded(
              flex: 2,
              child: TextField(
                controller: _amount,
                enabled: payment.paid,
                style: style,
                cursorColor: accent,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                keyboardAppearance: Brightness.dark,
                inputFormatters: [AmountInputFormatter()],
                decoration: InputDecoration(
                  prefixText: '\$',
                  prefixStyle: style,
                  hintText: '0.00',
                  hintStyle: const TextStyle(color: Colors.white30),
                  border: InputBorder.none,
                ),
              ),
            ),
            if (payment.isExtra)
              IconButton(
                tooltip: 'Remove',
                icon: const Icon(Icons.close, color: Colors.redAccent),
                onPressed: widget.onRemove,
              )
            else
              Switch(
                value: payment.paid,
                activeThumbColor: accent,
                onChanged: (bool paid) => setState(() => payment.paid = paid),
              ),
          ],
        ),
      ),
    );
  }
}
