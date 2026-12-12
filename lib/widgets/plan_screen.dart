import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:snowbill/models/debt_calculation_container.dart';
import 'package:snowbill/models/money.dart';
import 'package:snowbill/models/payoff_plan.dart';
import 'package:snowbill/providers/snowball_provider.dart';
import 'package:snowbill/theme.dart';
import 'package:snowbill/widgets/add_debt_card.dart';
import 'package:snowbill/widgets/monthly_extra_card.dart';
import 'package:snowbill/widgets/snowball_timeline.dart';

/// The CI build number, passed in with --dart-define, so the screen shows
/// which build is installed. Empty in local builds.
const String buildNumber = String.fromEnvironment('SNOWBILL_BUILD');
const String versionName = String.fromEnvironment('SNOWBILL_VERSION');

/// The main screen: when you'll be debt-free, the monthly extra, and the
/// snowball rolling from debt to debt.
class PlanScreen extends StatelessWidget {
  const PlanScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final SnowballProvider snowballProvider = Provider.of<SnowballProvider>(context);
    final List<DebtCalculationContainer> plan = snowballProvider.snowball.snowBallPayments();

    return SafeArea(
      child: GestureDetector(
        onTap: () => FocusScope.of(context).unfocus(),
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
              children: [
                _Header(plan: plan, totalDebt: snowballProvider.snowball.totalDebt),
                const SizedBox(height: 16),
                const MonthlyExtraCard(),
                const SizedBox(height: 24),
                if (plan.isNotEmpty) ...[
                  const Text(
                    'Your snowball',
                    style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 2),
                  const Text(
                    'Smallest balance first. Each payoff rolls its payment into the next debt.',
                    style: TextStyle(color: Colors.white54, fontSize: 13),
                  ),
                  const SizedBox(height: 12),
                  SnowballTimeline(plan: plan),
                  const SizedBox(height: 8),
                ],
                const AddDebtCard(),
                if (buildNumber.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 24),
                    child: Text(
                      'Snowbill $versionName (build $buildNumber)',
                      key: const Key('buildNumber'),
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: Colors.white24, fontSize: 12),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.plan, required this.totalDebt});

  final List<DebtCalculationContainer> plan;
  final double totalDebt;

  @override
  Widget build(BuildContext context) {
    const TextStyle label = TextStyle(color: Colors.white54, fontSize: 13, fontWeight: FontWeight.w500);
    const TextStyle big = TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w700, height: 1.15);

    if (plan.isEmpty) {
      return const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('SNOWBILL', style: TextStyle(color: SnowbillColors.accent, fontSize: 12, letterSpacing: 2)),
          SizedBox(height: 6),
          Text('Pay off debt, smallest first', style: big),
          SizedBox(height: 6),
          Text(
            'Add your debts and a monthly extra. Each payoff rolls its payment into the next debt.',
            style: TextStyle(color: Colors.white70, fontSize: 14),
          ),
        ],
      );
    }

    final PlanTotals totals = PlanTotals.of(plan);
    final int open = plan.where((c) => c.debt.remainingBalance > 0).length;
    return Column(
      key: const Key('planHeader'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(totals.months == null ? 'At these payments' : 'Debt-free by', style: label),
        const SizedBox(height: 2),
        Text(
          totals.months == null
              ? 'Not debt-free yet'
              : totals.months == 0
                  ? 'Already there'
                  : planMonthLabel(totals.months!),
          style: big.copyWith(color: totals.months == null ? SnowbillColors.owed : Colors.white),
        ),
        const SizedBox(height: 6),
        Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: formatCurrency(totalDebt),
                style: const TextStyle(color: SnowbillColors.owed, fontWeight: FontWeight.w600),
              ),
              TextSpan(text: ' left on $open ${open == 1 ? 'debt' : 'debts'}'),
              if (totals.months != null && totals.interestCents > 0)
                TextSpan(text: ' · ${formatWholeCurrency(totals.interestCents / 100)} interest to go'),
            ],
          ),
          style: const TextStyle(color: Colors.white70, fontSize: 14),
        ),
      ],
    );
  }
}
