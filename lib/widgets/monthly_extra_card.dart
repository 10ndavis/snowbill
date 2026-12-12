import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:snowbill/models/money.dart';
import 'package:snowbill/models/payoff_plan.dart';
import 'package:snowbill/providers/snowball_provider.dart';
import 'package:snowbill/theme.dart';
import 'package:snowbill/widgets/amount_input_formatter.dart';

/// The monthly extra, at the top of the plan: type an amount or step it by
/// $25, and see what it does to the payoff date.
class MonthlyExtraCard extends StatefulWidget {
  const MonthlyExtraCard({super.key});

  static const double step = 25;

  /// The next amount up or down from [current], on a multiple of [step].
  static double stepped(double current, {required bool up}) {
    final double steps = current / step;
    final double next = up ? (steps.floor() + 1) * step : (steps.ceil() - 1) * step;
    return next < 0 ? 0 : next;
  }

  @override
  State<MonthlyExtraCard> createState() => _MonthlyExtraCardState();
}

class _MonthlyExtraCardState extends State<MonthlyExtraCard> {
  late final TextEditingController amount;

  SnowballProvider get provider => Provider.of<SnowballProvider>(context, listen: false);

  @override
  void initState() {
    super.initState();
    final double extra = Provider.of<SnowballProvider>(context, listen: false).snowball.extra;
    amount = TextEditingController(text: extra > 0 ? formatAmountForInput(extra) : '');
  }

  @override
  void dispose() {
    amount.dispose();
    super.dispose();
  }

  void _typed(String text) {
    provider.updateExtraPayment(parseAmount(text) ?? 0);
  }

  void _step({required bool up}) {
    final double next = MonthlyExtraCard.stepped(provider.snowball.extra, up: up);
    amount.text = next > 0 ? formatAmountForInput(next) : '';
    provider.updateExtraPayment(next);
  }

  @override
  Widget build(BuildContext context) {
    final SnowballProvider snowballProvider = Provider.of<SnowballProvider>(context);
    final double extra = snowballProvider.snowball.extra;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
      decoration: BoxDecoration(
        color: SnowbillColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: SnowbillColors.accent.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.ac_unit, color: SnowbillColors.accent, size: 18),
              const SizedBox(width: 8),
              Text(
                'Monthly extra',
                style: Theme.of(
                  context,
                ).textTheme.titleSmall!.copyWith(color: Colors.white, fontWeight: FontWeight.w600),
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Starts the snowball',
                  textAlign: TextAlign.end,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: Colors.white38, fontSize: 12),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _StepButton(
                key: const Key('extraDown'),
                icon: Icons.remove,
                tooltip: 'Less extra',
                onPressed: extra > 0 ? () => _step(up: false) : null,
              ),
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      const Text(
                        '\$',
                        style: TextStyle(color: Colors.white54, fontSize: 24, fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(width: 2),
                      ConstrainedBox(
                        constraints: const BoxConstraints(minWidth: 40, maxWidth: 200),
                        child: IntrinsicWidth(
                          child: TextField(
                            key: const Key('monthlyExtra'),
                            controller: amount,
                            onChanged: _typed,
                            textAlign: TextAlign.center,
                            cursorColor: SnowbillColors.accent,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            keyboardAppearance: Brightness.dark,
                            inputFormatters: [AmountInputFormatter()],
                            style: const TextStyle(color: Colors.white, fontSize: 36, fontWeight: FontWeight.w700),
                            decoration: const InputDecoration(
                              hintText: '0',
                              hintStyle: TextStyle(color: Colors.white30, fontSize: 36, fontWeight: FontWeight.w700),
                              border: InputBorder.none,
                              isDense: true,
                              contentPadding: EdgeInsets.zero,
                            ),
                          ),
                        ),
                      ),
                      const Text('/mo', style: TextStyle(color: Colors.white54, fontSize: 16)),
                    ],
                  ),
                ),
              ),
              _StepButton(
                key: const Key('extraUp'),
                icon: Icons.add,
                tooltip: 'More extra',
                onPressed: () => _step(up: true),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            impactText(extraImpact(snowballProvider.snowball.debts, extra)),
            key: const Key('extraImpact'),
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white70, fontSize: 13, height: 1.35),
          ),
        ],
      ),
    );
  }
}

/// One line on what the extra does, compared with no extra.
String impactText(ExtraImpact? impact) {
  if (impact == null) {
    return 'Every extra dollar goes to your smallest debt first, then rolls down the list.';
  }
  if (impact.extraMakesItPayable) {
    return 'Without this extra, some debts never get paid off.';
  }
  final int? sooner = impact.monthsSooner;
  final int? saved = impact.interestSavedCents;
  if (sooner == null || saved == null) {
    return 'Some debts still never get paid off at these payments.';
  }
  final String interest = formatWholeCurrency(saved / 100);
  if (sooner > 0 && saved >= 100) {
    return 'Debt-free ${durationLabel(sooner)} sooner, with $interest less interest, than with no extra.';
  }
  if (sooner > 0) return 'Debt-free ${durationLabel(sooner)} sooner than with no extra.';
  if (saved >= 100) return 'Saves $interest in interest compared with no extra.';
  return 'Not enough yet to move your debt-free date.';
}

class _StepButton extends StatelessWidget {
  const _StepButton({super.key, required this.icon, required this.tooltip, required this.onPressed});

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton.filled(
      tooltip: tooltip,
      onPressed: onPressed,
      icon: Icon(icon),
      style: IconButton.styleFrom(
        backgroundColor: SnowbillColors.accent.withValues(alpha: 0.16),
        foregroundColor: SnowbillColors.accent,
        disabledBackgroundColor: Colors.white10,
        disabledForegroundColor: Colors.white24,
        fixedSize: const Size(44, 44),
      ),
    );
  }
}
