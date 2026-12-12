import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:snowbill/models/debt_calculation_container.dart';
import 'package:snowbill/models/money.dart';
import 'package:snowbill/models/payoff_plan.dart';
import 'package:snowbill/providers/snowball_provider.dart';
import 'package:snowbill/theme.dart';

/// Charts for the plan: the balance coming down, when each debt is paid off
/// and how the debt splits up today.
class BreakdownScreen extends StatelessWidget {
  const BreakdownScreen({super.key});

  /// The longest stretch the balance chart shows.
  static const int chartMonths = 600;

  @override
  Widget build(BuildContext context) {
    final SnowballProvider snowballProvider = Provider.of<SnowballProvider>(context);
    final snowball = snowballProvider.snowball;
    final List<DebtCalculationContainer> plan = snowball.snowBallPayments();
    final PlanTotals totals = PlanTotals.of(plan);
    final int monthlyCents = DebtCalculationContainer.toCents(snowball.extra) +
        plan.where((c) => c.debt.remainingBalance > 0).fold<int>(0, (sum, c) => sum + c.minimumCents);

    return SafeArea(
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
            children: [
              const Text(
                'Breakdown',
                style: TextStyle(color: Colors.white, fontSize: 30, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: _Stat(
                      label: 'Debt-free',
                      value: totals.months == null ? 'Never' : planMonthLabel(totals.months!),
                      color: totals.months == null ? SnowbillColors.owed : Colors.white,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _Stat(
                      label: 'Left to pay',
                      value: formatWholeCurrency(snowball.totalDebt),
                      color: SnowbillColors.owed,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _Stat(
                      label: 'Interest to go',
                      value: totals.months == null ? '—' : formatWholeCurrency(totals.interestCents / 100),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _Stat(label: 'Paid each month', value: formatWholeCurrency(monthlyCents / 100)),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              _Section(
                title: 'Balance over time',
                subtitle: snowball.extra > 0 ? 'Your plan, against paying no extra.' : 'Everything you owe, month by month.',
                child: _BalanceChart(
                  withExtra: balanceByMonth(snowball.debts, extra: snowball.extra, maxMonths: chartMonths),
                  withoutExtra: snowball.extra > 0 ? balanceByMonth(snowball.debts, maxMonths: chartMonths) : null,
                ),
              ),
              const SizedBox(height: 24),
              _Section(
                title: 'Payoff timeline',
                subtitle: 'When each debt is paid off, and when the snowball takes over.',
                child: _PayoffTimeline(plan: plan),
              ),
              if (snowball.totalDebt > 0) ...[
                const SizedBox(height: 24),
                _Section(
                  title: 'Where the debt is',
                  subtitle: 'Today\'s balances.',
                  child: _DebtSplit(plan: plan, total: snowball.totalDebt),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value, this.color = Colors.white});

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: SnowbillColors.surface, borderRadius: BorderRadius.circular(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(color: Colors.white54, fontSize: 12)),
          const SizedBox(height: 4),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(value, style: TextStyle(color: color, fontSize: 20, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.subtitle, required this.child});

  final String title;
  final String subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      decoration: BoxDecoration(color: SnowbillColors.surface, borderRadius: BorderRadius.circular(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700)),
          const SizedBox(height: 2),
          Text(subtitle, style: const TextStyle(color: Colors.white54, fontSize: 12)),
          const SizedBox(height: 16),
          child,
        ],
      ),
    );
  }
}

class _BalanceChart extends StatelessWidget {
  const _BalanceChart({required this.withExtra, required this.withoutExtra});

  final List<int> withExtra;
  final List<int>? withoutExtra;

  List<FlSpot> _spots(List<int> totals) =>
      [for (int i = 0; i < totals.length; i++) FlSpot(i.toDouble(), totals[i] / 100)];

  @override
  Widget build(BuildContext context) {
    final List<int>? without = withoutExtra;
    final int months = math.max(withExtra.length, without?.length ?? 0) - 1;
    final double top = [...withExtra, ...?without].fold<int>(0, math.max) / 100;
    final double xInterval = math.max(1, (months / 4).ceil()).toDouble();
    final NumberFormat compact = NumberFormat.compactSimpleCurrency(locale: 'en_US', decimalDigits: 0);
    final DateTime now = DateTime.now();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AspectRatio(
          aspectRatio: 1.7,
          child: LineChart(
            LineChartData(
              minX: 0,
              maxX: math.max(1, months).toDouble(),
              minY: 0,
              maxY: top <= 0 ? 1 : top * 1.05,
              borderData: FlBorderData(show: false),
              gridData: FlGridData(
                drawVerticalLine: false,
                getDrawingHorizontalLine: (_) => const FlLine(color: Colors.white10, strokeWidth: 1),
              ),
              titlesData: FlTitlesData(
                topTitles: const AxisTitles(),
                rightTitles: const AxisTitles(),
                leftTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 44,
                    getTitlesWidget: (double value, TitleMeta meta) {
                      // fl_chart labels the top edge too, which lands on an odd amount.
                      if (value == meta.max && value % meta.appliedInterval != 0) return const SizedBox.shrink();
                      return SideTitleWidget(
                        meta: meta,
                        child: Text(compact.format(value), style: const TextStyle(color: Colors.white38, fontSize: 10)),
                      );
                    },
                  ),
                ),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 24,
                    interval: xInterval,
                    getTitlesWidget: (double value, TitleMeta meta) {
                      if (value == meta.max && value % xInterval != 0) return const SizedBox.shrink();
                      return SideTitleWidget(
                        meta: meta,
                        child: Text(
                          value == 0 ? 'Now' : DateFormat("MMM ''yy").format(DateTime(now.year, now.month + value.toInt())),
                          style: const TextStyle(color: Colors.white38, fontSize: 10),
                        ),
                      );
                    },
                  ),
                ),
              ),
              lineTouchData: LineTouchData(
                touchTooltipData: LineTouchTooltipData(
                  getTooltipColor: (_) => SnowbillColors.raised,
                  getTooltipItems: (List<LineBarSpot> spots) => spots
                      .map(
                        (LineBarSpot spot) => LineTooltipItem(
                          '${spot.barIndex == 0 ? 'Plan' : 'No extra'}: ${formatWholeCurrency(spot.y)}',
                          TextStyle(
                            color: spot.barIndex == 0 ? SnowbillColors.accent : Colors.white70,
                            fontSize: 12,
                          ),
                        ),
                      )
                      .toList(),
                ),
              ),
              lineBarsData: [
                LineChartBarData(
                  spots: _spots(withExtra),
                  color: SnowbillColors.accent,
                  barWidth: 3,
                  dotData: const FlDotData(show: false),
                  belowBarData: BarAreaData(
                    show: true,
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        SnowbillColors.accent.withValues(alpha: 0.3),
                        SnowbillColors.accent.withValues(alpha: 0),
                      ],
                    ),
                  ),
                ),
                if (without != null)
                  LineChartBarData(
                    spots: _spots(without),
                    color: Colors.white38,
                    barWidth: 2,
                    dashArray: const [6, 4],
                    dotData: const FlDotData(show: false),
                  ),
              ],
            ),
          ),
        ),
        if (without != null) ...[
          const SizedBox(height: 12),
          const Wrap(
            spacing: 16,
            children: [
              _Legend(color: SnowbillColors.accent, label: 'With your extra'),
              _Legend(color: Colors.white38, label: 'No extra'),
            ],
          ),
        ],
      ],
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(width: 12, height: 4, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2))),
        const SizedBox(width: 6),
        Text(label, style: const TextStyle(color: Colors.white70, fontSize: 12)),
      ],
    );
  }
}

/// A bar per debt from now to its payoff month, with the stretch where the
/// snowball is on it in the accent color.
class _PayoffTimeline extends StatelessWidget {
  const _PayoffTimeline({required this.plan});

  final List<DebtCalculationContainer> plan;

  @override
  Widget build(BuildContext context) {
    final List<DebtCalculationContainer> open = plan.where((c) => c.debt.remainingBalance > 0).toList();
    final int longest = open.fold<int>(1, (m, c) => c.totalPayments > m ? c.totalPayments : m);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final DebtCalculationContainer item in open)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        item.debt.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: Colors.white, fontSize: 13, fontWeight: FontWeight.w600),
                      ),
                    ),
                    Text(
                      item.paysOff ? planMonthLabel(item.totalPayments) : 'Never',
                      style: TextStyle(
                        color: item.paysOff ? Colors.white54 : SnowbillColors.owed,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                LayoutBuilder(
                  builder: (BuildContext context, BoxConstraints constraints) {
                    final double width = constraints.maxWidth;
                    final double end = item.paysOff ? width * item.totalPayments / longest : width;
                    final int? start = item.snowballStartMonth;
                    final double snowballFrom = start == null ? end : width * (start - 1) / longest;
                    return SizedBox(
                      height: 10,
                      child: Stack(
                        children: [
                          Container(
                            decoration: BoxDecoration(
                              color: Colors.white10,
                              borderRadius: BorderRadius.circular(5),
                            ),
                          ),
                          Positioned(
                            left: 0,
                            width: end,
                            top: 0,
                            bottom: 0,
                            child: Container(
                              decoration: BoxDecoration(
                                color: item.paysOff ? Colors.white30 : SnowbillColors.owed.withValues(alpha: 0.4),
                                borderRadius: BorderRadius.circular(5),
                              ),
                            ),
                          ),
                          if (item.paysOff && start != null && end > snowballFrom)
                            Positioned(
                              left: snowballFrom,
                              width: end - snowballFrom,
                              top: 0,
                              bottom: 0,
                              child: Container(
                                decoration: BoxDecoration(
                                  color: SnowbillColors.accent,
                                  borderRadius: BorderRadius.circular(5),
                                ),
                              ),
                            ),
                        ],
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
        const Wrap(
          spacing: 16,
          children: [
            _Legend(color: Colors.white30, label: 'Its own payment'),
            _Legend(color: SnowbillColors.accent, label: 'With the snowball'),
          ],
        ),
      ],
    );
  }
}

class _DebtSplit extends StatelessWidget {
  const _DebtSplit({required this.plan, required this.total});

  final List<DebtCalculationContainer> plan;
  final double total;

  @override
  Widget build(BuildContext context) {
    final List<DebtCalculationContainer> open = plan.where((c) => c.debt.remainingBalance > 0).toList();
    return Row(
      children: [
        SizedBox(
          width: 130,
          height: 130,
          child: Stack(
            alignment: Alignment.center,
            children: [
              PieChart(
                PieChartData(
                  sectionsSpace: 2,
                  centerSpaceRadius: 42,
                  startDegreeOffset: -90,
                  borderData: FlBorderData(show: false),
                  sections: [
                    for (int i = 0; i < open.length; i++)
                      PieChartSectionData(
                        color: SnowbillColors.forIndex(i),
                        value: open[i].debt.remainingBalance,
                        showTitle: false,
                        radius: 20,
                      ),
                  ],
                ),
              ),
              FittedBox(
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Text(
                    formatWholeCurrency(total),
                    style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (int i = 0; i < open.length; i++)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(color: SnowbillColors.forIndex(i), shape: BoxShape.circle),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          open[i].debt.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Colors.white, fontSize: 13),
                        ),
                      ),
                      Text(
                        '${(open[i].debt.remainingBalance / total * 100).round()}%',
                        style: const TextStyle(color: Colors.white54, fontSize: 12),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
