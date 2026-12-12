import 'package:material_ui/material_ui.dart';
import 'package:snowbill/models/debt_calculation_container.dart';
import 'package:snowbill/models/money.dart';
import 'package:snowbill/models/payoff_plan.dart';
import 'package:snowbill/theme.dart';
import 'package:snowbill/widgets/debt_card.dart';

/// The plan as a line down the screen: the snowball starts at the top, and
/// each time a debt is paid off its payment rolls into the next one, so the
/// snowball on the line grows on its way down.
class SnowballTimeline extends StatelessWidget {
  const SnowballTimeline({super.key, required this.plan});

  final List<DebtCalculationContainer> plan;

  static const double railWidth = 40;
  static const double railX = 16;

  @override
  Widget build(BuildContext context) {
    final List<DebtCalculationContainer> reached = plan.where((c) => c.snowballStartMonth != null).toList();
    final int largestSnowball = plan.fold<int>(0, (m, c) => c.snowballCents > m ? c.snowballCents : m);
    final int largestPayment = plan.fold<int>(0, (m, c) {
      final int payment = c.snowballStartMonth != null ? c.snowballPaymentCents : c.minimumCents;
      return payment > m ? payment : m;
    });
    final PlanTotals totals = PlanTotals.of(plan);

    double ballSize(int cents) {
      if (largestSnowball <= 0) return 14;
      return 14 + 18 * (cents / largestSnowball);
    }

    final List<Widget> rows = [];
    if (reached.isNotEmpty) {
      final DebtCalculationContainer first = reached.first;
      rows.add(
        _RailEntry(
          lineAbove: false,
          node: _Ball(size: ballSize(first.snowballCents), active: first.snowballCents > 0),
          nodeCenter: 18,
          child: _Caption(
            key: const Key('snowballStart'),
            title: first.snowballCents > 0
                ? 'Snowball starts at ${formatWholeCurrency(first.snowballCents / 100)}/mo'
                : 'Snowball starts when ${first.debt.name} is paid off',
            subtitle: first.snowballCents > 0
                ? 'It goes to ${first.debt.name} first, the smallest balance.'
                : 'Add a monthly extra to start it now.',
          ),
        ),
      );
    }

    int previousSnowball = reached.isEmpty ? 0 : reached.first.snowballCents;
    for (final DebtCalculationContainer item in plan) {
      final bool isReached = item.snowballStartMonth != null;
      if (isReached && item != reached.first) {
        rows.add(
          _RailEntry(
            node: const _Arrow(),
            nodeCenter: 22,
            child: _Rollover(item: item, grewBy: item.snowballCents - previousSnowball),
          ),
        );
        previousSnowball = item.snowballCents;
      }
      rows.add(
        _RailEntry(
          node: isReached ? _Ball(size: ballSize(item.snowballCents), active: item.snowballCents > 0) : const _Dot(),
          nodeCenter: 26,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: DebtCard(container: item, largestPaymentCents: largestPayment),
          ),
        ),
      );
    }

    rows.add(
      _RailEntry(
        lineBelow: false,
        node: Icon(
          totals.months != null ? Icons.celebration : Icons.warning_amber_rounded,
          color: totals.months != null ? SnowbillColors.accent : Colors.amberAccent,
          size: 22,
        ),
        nodeCenter: 20,
        child: _Caption(
          key: const Key('snowballEnd'),
          title: totals.months == null
              ? 'Some debts never get paid off'
              : totals.months == 0
                  ? 'Debt-free'
                  : 'Debt-free in ${planMonthLabel(totals.months!)}',
          subtitle: totals.months == null
              ? 'Raise the extra or a payment that doesn\'t cover its interest.'
              : totals.months == 0
                  ? 'Every debt here is paid off.'
                  : '${durationLabel(totals.months!)} from now.',
        ),
      ),
    );

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: rows);
  }
}

/// One row on the line: the line itself, a marker on it, and the content
/// to its right.
class _RailEntry extends StatelessWidget {
  const _RailEntry({
    required this.node,
    required this.nodeCenter,
    required this.child,
    this.lineAbove = true,
    this.lineBelow = true,
  });

  final Widget node;
  final double nodeCenter;
  final Widget child;
  final bool lineAbove;
  final bool lineBelow;

  static final Color lineColor = SnowbillColors.accent.withValues(alpha: 0.3);

  @override
  Widget build(BuildContext context) {
    const double x = SnowballTimeline.railX;
    return Stack(
      children: [
        if (lineAbove)
          Positioned(left: x - 1, width: 2, top: 0, height: nodeCenter, child: ColoredBox(color: lineColor)),
        if (lineBelow)
          Positioned(left: x - 1, width: 2, top: nodeCenter, bottom: 0, child: ColoredBox(color: lineColor)),
        Padding(padding: const EdgeInsets.only(left: SnowballTimeline.railWidth), child: child),
        Positioned(
          left: 0,
          width: x * 2,
          top: nodeCenter - x,
          height: x * 2,
          child: Center(child: node),
        ),
      ],
    );
  }
}

/// The snowball on the line, bigger as it grows.
class _Ball extends StatelessWidget {
  const _Ball({required this.size, required this.active});

  final double size;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: active ? SnowbillColors.accent : SnowbillColors.background,
        border: Border.all(color: SnowbillColors.accent, width: 2),
        boxShadow: active
            ? [BoxShadow(color: SnowbillColors.accent.withValues(alpha: 0.35), blurRadius: 8)]
            : null,
      ),
      child: size >= 24 ? const Icon(Icons.ac_unit, size: 14, color: SnowbillColors.background) : null,
    );
  }
}

/// A debt the snowball never reaches, because its own payment clears it
/// first or it's already paid off.
class _Dot extends StatelessWidget {
  const _Dot();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 10,
      height: 10,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: SnowbillColors.background,
        border: Border.all(color: Colors.white38, width: 2),
      ),
    );
  }
}

class _Arrow extends StatelessWidget {
  const _Arrow();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 22,
      height: 22,
      decoration: const BoxDecoration(shape: BoxShape.circle, color: SnowbillColors.background),
      child: const Icon(Icons.south, size: 16, color: SnowbillColors.accent),
    );
  }
}

class _Caption extends StatelessWidget {
  const _Caption({super.key, required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w600)),
          const SizedBox(height: 2),
          Text(subtitle, style: const TextStyle(color: Colors.white54, fontSize: 13)),
        ],
      ),
    );
  }
}

/// Between two debts: the snowball, now bigger, rolling into the next one.
class _Rollover extends StatelessWidget {
  const _Rollover({required this.item, required this.grewBy});

  final DebtCalculationContainer item;
  final int grewBy;

  @override
  Widget build(BuildContext context) {
    final String amount = formatWholeCurrency(item.snowballCents / 100);
    final String when = planMonthLabel(item.snowballStartMonth!);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Container(
        key: Key('rollover-${item.debt.name}'),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: SnowbillColors.accent.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '$amount/mo rolls into ${item.debt.name}',
                    style: const TextStyle(color: SnowbillColors.accent, fontSize: 14, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Starting $when',
                    style: const TextStyle(color: Colors.white54, fontSize: 12),
                  ),
                ],
              ),
            ),
            if (grewBy > 0)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: SnowbillColors.accent.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '+${formatWholeCurrency(grewBy / 100)}',
                  style: const TextStyle(color: SnowbillColors.accent, fontSize: 12, fontWeight: FontWeight.w700),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
