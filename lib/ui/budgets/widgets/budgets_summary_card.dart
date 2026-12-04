import 'package:flutter/material.dart';

import '../../../utils/currency.dart';
import '../../core/themes/colors.dart';
import '../../core/themes/dimens.dart';
import '../../core/themes/gradients.dart';
import '../../core/themes/theme.dart';
import '../../core/ui/mesh_gradient_box.dart';
import 'budget_bar.dart';

/// Navy card with what was spent against all budgets this cycle: the bar
/// with its "today" marker, what is left and what the day-to-day budgets
/// allow per day until payday, what fixed costs (rent, subscriptions) are
/// still to pay, and how many budgets need attention.
class BudgetsSummaryCard extends StatelessWidget {
  const BudgetsSummaryCard({
    super.key,
    required this.spent,
    required this.limit,
    required this.remaining,
    required this.percentUsed,
    required this.cycleFraction,
    required this.safePerDay,
    required this.daysLeft,
    this.fixedToPay = 0,
    required this.attentionCount,
  });

  final double spent;
  final double limit;
  final double remaining;
  final double percentUsed;
  final double cycleFraction;
  /// What the day-to-day budgets allow per day, or null when every budget
  /// is paid in one go.
  final double? safePerDay;
  final int daysLeft;

  /// Still to pay this cycle on budgets paid in one go.
  final double fixedToPay;

  /// Budgets near or over their limit.
  final int attentionCount;

  /// What the left-over money means: per day for the day-to-day budgets,
  /// and what fixed costs still need.
  List<String> _lines() {
    final days = '$daysLeft day${daysLeft == 1 ? '' : 's'}';
    return [
      if (safePerDay case final perDay?)
        '${formatZmw(perDay)} a day for $days'
            '${fixedToPay > 0 ? ' on day-to-day budgets' : ''}',
      if (fixedToPay > 0) '${formatZmw(fixedToPay)} of bills still to pay',
    ];
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final muted = context.text.caption.copyWith(color: colors.textOnNavyMuted);
    final money = splitMoney(spent);
    return MeshGradientBox(
      mesh: context.gradients.navyMesh,
      padding: const EdgeInsets.all(Dimens.cardPadding + 2),
      borderRadius: BorderRadius.circular(Dimens.radiusCard),
      boxShadow: context.shadows.soft,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'SPENT ON BUDGETS',
            style: context.text.overline.copyWith(
              color: colors.textOnNavyMuted,
            ),
          ),
          const SizedBox(height: Dimens.gapS),
          Semantics(
            label: 'Spent ${formatZmw(spent)} of ${formatZmw(limit)}',
            excludeSemantics: true,
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: '$currencyCode ',
                    style: context.text.amountPrefix.copyWith(
                      color: colors.textOnNavyMuted,
                    ),
                  ),
                  TextSpan(
                    text: money.whole,
                    style: context.text.amountLarge.copyWith(
                      color: colors.accent,
                    ),
                  ),
                  TextSpan(
                    text: money.decimals,
                    style: context.text.amountDecimals.copyWith(
                      color: colors.textOnNavyMuted,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Text(
            'of ${formatZmw(limit)} budgeted',
            style: context.text.body.copyWith(color: colors.textOnNavyMuted),
          ),
          const SizedBox(height: Dimens.gapL),
          BudgetBar(
            value: percentUsed,
            planned: cycleFraction,
            trackColor: colors.navyTrack,
            markerColor: colors.textOnNavy,
            semanticLabel:
                '${(percentUsed * 100).round()}% of all budgets used, '
                '${(cycleFraction * 100).round()}% of the cycle gone',
          ),
          const SizedBox(height: Dimens.gapM),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${formatZmw(remaining)} left',
                      style: context.text.listTitle.copyWith(
                        color: colors.textOnNavy,
                      ),
                    ),
                    for (final line in _lines()) ...[
                      const SizedBox(height: 2),
                      Text(line, style: muted),
                    ],
                  ],
                ),
              ),
              if (attentionCount > 0)
                Text(
                  '$attentionCount need${attentionCount == 1 ? 's' : ''} '
                  'a look',
                  style: muted,
                ),
            ],
          ),
        ],
      ),
    );
  }
}
