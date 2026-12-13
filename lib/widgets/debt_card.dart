import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:snowbill/models/debt_calculation_container.dart';
import 'package:snowbill/models/money.dart';
import 'package:snowbill/providers/snowball_provider.dart';
import 'package:snowbill/theme.dart';
import 'package:snowbill/widgets/add_debt_sheet.dart';
import 'package:snowbill/widgets/extra_payment_dialog.dart';

/// One debt in the snowball: what's left, when it's paid off, and how much
/// goes to it each month once the snowball gets there. Tap to edit, swipe
/// left to delete.
class DebtCard extends StatelessWidget {
  const DebtCard({super.key, required this.container, required this.largestPaymentCents});

  final DebtCalculationContainer container;

  /// The biggest monthly payment any debt in the plan gets, so the payment
  /// bars grow down the list as the snowball does.
  final int largestPaymentCents;

  bool get _paidOff => container.debt.remainingBalance <= 0;

  bool get _reached => container.snowballStartMonth != null;

  int get _paymentCents => _reached ? container.snowballPaymentCents : container.minimumCents;

  void _edit(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (BuildContext context) => AddDebtSheet(container: container),
    );
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    return Dismissible(
      key: ObjectKey(container.debt),
      direction: DismissDirection.endToStart,
      confirmDismiss: (_) => confirmDeleteDebt(context, container.debt.name),
      onDismissed: (_) => Provider.of<SnowballProvider>(context, listen: false).deleteDebt(container.debt),
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        decoration: BoxDecoration(color: Colors.redAccent, borderRadius: BorderRadius.circular(16)),
        child: const Icon(Icons.delete, color: Colors.white),
      ),
      child: Material(
        color: SnowbillColors.surface,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          key: Key('debtCard-${container.debt.name}'),
          borderRadius: BorderRadius.circular(16),
          onTap: () => _edit(context),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 8, 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          container.debt.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: text.titleMedium!.copyWith(color: Colors.white, fontWeight: FontWeight.w600),
                        ),
                      ),
                      const SizedBox(width: 8),
                      _PayoffPill(container: container),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.end,
                    spacing: 12,
                    runSpacing: 2,
                    children: [
                      Text(
                        formatCurrency(container.debt.remainingBalance),
                        style: const TextStyle(color: SnowbillColors.owed, fontSize: 22, fontWeight: FontWeight.w700),
                      ),
                      Padding(
                        padding: const EdgeInsets.only(bottom: 3),
                        child: Text(
                          '${_rate()} · due the ${ordinalDay(container.debt.paymentDay)}',
                          style: const TextStyle(color: Colors.white54, fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                if (!_paidOff)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: _PaymentBar(
                      minimumCents: container.minimumCents,
                      snowballCents: _reached ? container.snowballCents : 0,
                      largestCents: largestPaymentCents,
                    ),
                  ),
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: _PaymentLine(container: container, paymentCents: _paymentCents),
                ),
                Row(
                  children: [
                    Expanded(
                      child: (container.interestSaved ?? 0) >= 1
                          ? Text(
                              'Saves ${formatCurrency(container.interestSaved!)} interest',
                              style: const TextStyle(color: SnowbillColors.saved, fontSize: 12),
                            )
                          : const SizedBox.shrink(),
                    ),
                    if (!_paidOff)
                      TextButton.icon(
                        key: const Key('extraPayment'),
                        style: TextButton.styleFrom(
                          foregroundColor: SnowbillColors.accent,
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          visualDensity: VisualDensity.compact,
                        ),
                        onPressed: () => showExtraPaymentDialog(context, container.debt),
                        icon: const Icon(Icons.add_card, size: 18),
                        label: const Text('Extra payment'),
                      )
                    else
                      const SizedBox(height: 40),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _rate() {
    final double apr = container.debt.interestRate;
    if (apr <= 0) return 'No interest';
    final String shown = apr == apr.roundToDouble() ? apr.toStringAsFixed(0) : apr.toStringAsFixed(2);
    return '$shown% APR';
  }
}

class _PayoffPill extends StatelessWidget {
  const _PayoffPill({required this.container});

  final DebtCalculationContainer container;

  @override
  Widget build(BuildContext context) {
    final bool paidOff = container.debt.remainingBalance <= 0;
    final String label = paidOff
        ? 'Paid off'
        : container.paysOff
            ? planMonthLabel(container.totalPayments)
            : 'Never at this rate';
    final Color color = container.paysOff ? SnowbillColors.accent : SnowbillColors.owed;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(paidOff ? Icons.check : Icons.flag_outlined, size: 14, color: color),
          const SizedBox(width: 4),
          Text(label, style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}

/// A bar for this debt's monthly payment: its own payment, plus the
/// snowball once it gets here. Its length is relative to the biggest payment
/// in the plan.
class _PaymentBar extends StatelessWidget {
  const _PaymentBar({required this.minimumCents, required this.snowballCents, required this.largestCents});

  final int minimumCents;
  final int snowballCents;
  final int largestCents;

  @override
  Widget build(BuildContext context) {
    final int total = minimumCents + snowballCents;
    final double share = largestCents <= 0 ? 1 : (total / largestCents).clamp(0.06, 1.0);
    return ClipRRect(
      borderRadius: BorderRadius.circular(4),
      child: Container(
        height: 8,
        color: Colors.white10,
        alignment: Alignment.centerLeft,
        child: FractionallySizedBox(
          widthFactor: share,
          child: Row(
            children: [
              if (minimumCents > 0) Expanded(flex: minimumCents, child: Container(color: Colors.white38)),
              if (snowballCents > 0)
                Expanded(flex: snowballCents, child: Container(color: SnowbillColors.accent)),
            ],
          ),
        ),
      ),
    );
  }
}

class _PaymentLine extends StatelessWidget {
  const _PaymentLine({required this.container, required this.paymentCents});

  final DebtCalculationContainer container;
  final int paymentCents;

  @override
  Widget build(BuildContext context) {
    const TextStyle plain = TextStyle(color: Colors.white70, fontSize: 13);
    const TextStyle strong = TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600);
    final String own = formatWholeCurrency(container.minimumCents / 100);
    final List<InlineSpan> spans;

    if (container.debt.remainingBalance <= 0) {
      spans = [TextSpan(text: 'Its $own/mo is in the snowball.', style: plain)];
    } else if (!container.paysOff) {
      spans = [
        TextSpan(text: '$own/mo', style: strong),
        const TextSpan(text: " doesn't keep up with the interest, and the snowball doesn't get here.", style: plain),
      ];
    } else if (container.snowballStartMonth == null) {
      spans = [
        TextSpan(text: '$own/mo', style: strong),
        const TextSpan(text: ', its own payment. Paid off before the snowball gets here.', style: plain),
      ];
    } else if (container.snowballCents == 0) {
      spans = [
        TextSpan(text: '$own/mo', style: strong),
        const TextSpan(text: ', its own payment. First in line for any extra.', style: plain),
      ];
    } else {
      final String start = container.snowballStartMonth == 1 ? 'now' : planMonthLabel(container.snowballStartMonth!);
      spans = [
        TextSpan(text: '${formatWholeCurrency(paymentCents / 100)}/mo', style: strong),
        TextSpan(text: start == 'now' ? ' from now: ' : ' from $start: ', style: plain),
        TextSpan(text: '$own own + ', style: plain),
        TextSpan(
          text: '${formatWholeCurrency(container.snowballCents / 100)} snowball',
          style: plain.copyWith(color: SnowbillColors.accent),
        ),
      ];
    }
    return Text.rich(TextSpan(children: spans), key: const Key('paymentLine'));
  }
}

/// Asks before a swiped debt is deleted. Returns true only when the user
/// taps Delete; Cancel, back or tapping outside keeps the debt.
Future<bool> confirmDeleteDebt(BuildContext context, String name) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      backgroundColor: SnowbillColors.raised,
      title: Text('Delete $name?'),
      content: const Text('This removes the debt and its payment history from your plan.'),
      actions: [
        TextButton(
          key: const Key('cancelDelete'),
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Cancel'),
        ),
        TextButton(
          key: const Key('confirmDelete'),
          onPressed: () => Navigator.of(context).pop(true),
          style: TextButton.styleFrom(foregroundColor: SnowbillColors.owed),
          child: const Text('Delete'),
        ),
      ],
    ),
  );
  return confirmed ?? false;
}
