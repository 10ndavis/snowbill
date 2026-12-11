import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:snowbill/models/debt_calculation_container.dart';
import 'package:snowbill/models/money.dart';
import 'package:snowbill/providers/snowball_provider.dart';
import 'package:snowbill/widgets/add_debt_sheet.dart';
import 'package:snowbill/widgets/extra_payment_dialog.dart';

class DebtCard extends StatelessWidget {
  const DebtCard({super.key, required this.container});
  final DebtCalculationContainer container;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        showModalBottomSheet(
          context: context,
          isScrollControlled: true,
          builder: (BuildContext context) {
            return AddDebtSheet(
              container: container,
            );
          },
        );
      },
      child: ListTile(
        key: UniqueKey(),
        title: Card(
          color: Theme.of(context).cardColor,
          surfaceTintColor: Colors.transparent,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          elevation: 0,
          child: Dismissible(
            onDismissed: (DismissDirection direction) {
              Provider.of<SnowballProvider>(context, listen: false).deleteDebt(container.debt);
            },
            key: UniqueKey(),
            direction: DismissDirection.endToStart,
            background: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                color: Colors.redAccent,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: const [
                  Padding(
                    padding: EdgeInsets.only(right: 8.0),
                    child: Icon(
                      Icons.delete,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Column(
                // stretch gives each Wrap the full width, so spaceBetween
                // pushes the second item to the right edge
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 12,
                    children: [
                      Text(
                        container.debt.name,
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                      Text(
                        container.paysOff
                            ? 'Payoff: ${container.payoffMonthString} (${container.totalPayments} mo)'
                            : 'Payoff: 100+ years',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.only(top: 4.0),
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      spacing: 12,
                      runSpacing: 4,
                      children: [
                        RichText(
                          text: TextSpan(
                            children: <TextSpan>[
                              TextSpan(
                                text: 'Remaining: ',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                              TextSpan(
                                text: formatCurrency(container.debt.remainingBalance),
                                style: Theme.of(context).textTheme.bodySmall!.copyWith(color: Colors.redAccent),
                              ),
                            ],
                          ),
                        ),
                        RichText(
                          text: TextSpan(
                            children: <TextSpan>[
                              TextSpan(
                                text: 'Interest Saved: ',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                              TextSpan(
                                text: container.interestSaved == null ? '—' : formatCurrency(container.interestSaved!),
                                style: Theme.of(context).textTheme.bodySmall!.copyWith(color: Colors.greenAccent),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (container.debt.remainingBalance > 0)
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        key: const Key('extraPayment'),
                        style: TextButton.styleFrom(
                          foregroundColor: Theme.of(context).colorScheme.secondary,
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          visualDensity: VisualDensity.compact,
                        ),
                        onPressed: () => showExtraPaymentDialog(context, container.debt),
                        icon: const Icon(Icons.add_card, size: 18),
                        label: const Text('Extra payment'),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
