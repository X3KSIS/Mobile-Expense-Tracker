import 'package:flutter/material.dart';

import '../../../domain/models/carry_over.dart';
import '../../../utils/currency.dart';
import '../../core/themes/colors.dart';
import '../../core/themes/dimens.dart';
import '../../core/themes/gradients.dart';
import '../../core/themes/theme.dart';
import '../../core/ui/animated_number.dart';
import '../../core/ui/fade_switcher.dart';
import '../../core/ui/mesh_gradient_box.dart';

/// Navy card with the money held across all wallets, what went out of
/// them this pay cycle and how much of that was charges, and what the
/// last cycle carried over into this one.
class WalletsTotalCard extends StatelessWidget {
  const WalletsTotalCard({
    super.key,
    required this.total,
    required this.count,
    required this.spent,
    required this.fees,
    required this.calendarMonth,
    this.carryOver,
  });

  final double total;
  final int count;

  /// Spent from all wallets this cycle, and the charges within it.
  final double spent;
  final double fees;

  /// Whether the cycle is a calendar month ("this month") or runs from
  /// payday ("since payday").
  final bool calendarMonth;

  /// Held when this cycle started; null hides the line.
  final CarryOver? carryOver;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return MeshGradientBox(
      mesh: context.gradients.navyMesh,
      padding: const EdgeInsets.all(Dimens.cardPadding + 2),
      borderRadius: BorderRadius.circular(Dimens.radiusCard),
      boxShadow: context.shadows.soft,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'MONEY YOU HAVE',
            style: context.text.overline.copyWith(
              color: colors.textOnNavyMuted,
            ),
          ),
          const SizedBox(height: Dimens.gapS),
          _Total(total: total),
          const SizedBox(height: Dimens.gapXs),
          Text(
            'Across $count wallet${count == 1 ? '' : 's'}',
            style: context.text.body.copyWith(color: colors.textOnNavyMuted),
          ),
          const SizedBox(height: Dimens.gapL),
          Divider(height: 1, color: colors.navyTrack),
          const SizedBox(height: Dimens.gapL),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _Stat(
                    label: calendarMonth
                        ? 'SPENT THIS MONTH'
                        : 'SPENT SINCE PAYDAY',
                    value: spent,
                  ),
                ),
                VerticalDivider(
                  width: Dimens.gapL * 2,
                  color: colors.navyTrack,
                ),
                Expanded(
                  child: _Stat(label: 'ON CHARGES', value: fees),
                ),
              ],
            ),
          ),
          FadeSwitcher(
            child: carryOver == null
                ? const SizedBox(width: double.infinity)
                : _CarryOverLine(
                    key: ValueKey(carryOver),
                    carryOver: carryOver!,
                    calendarMonth: calendarMonth,
                  ),
          ),
        ],
      ),
    );
  }
}

class _Total extends StatelessWidget {
  const _Total({required this.total});

  final double total;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return AnimatedNumber(
      value: total,
      builder: (context, value) {
        final money = splitMoney(value);
        return Semantics(
          label: 'Total ${formatZmw(total)}',
          excludeSemantics: true,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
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
                      color: colors.textOnNavy,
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
              maxLines: 1,
            ),
          ),
        );
      },
    );
  }
}

/// "ZMW 1,300.00 carried over from last month", then how that compares
/// with the carry-over into last month.
class _CarryOverLine extends StatelessWidget {
  const _CarryOverLine({
    super.key,
    required this.carryOver,
    required this.calendarMonth,
  });

  final CarryOver carryOver;
  final bool calendarMonth;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final period = calendarMonth ? 'month' : 'pay cycle';
    final change = carryOver.change;
    final String? compared;
    if (change == null) {
      compared = null;
    } else if (change.abs() < 0.005) {
      compared = 'The same as the $period before.';
    } else {
      compared =
          '${formatZmw(change.abs())} ${change > 0 ? 'more' : 'less'} '
          'than the $period before.';
    }
    final held = carryOver.amount;
    final lead = held < 0
        ? '${formatZmw(-held)} short at the start of this $period'
        : '${formatZmw(held)} carried over from last $period';
    return Padding(
      padding: const EdgeInsets.only(top: Dimens.gapL),
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: lead,
              style: context.text.caption.copyWith(
                color: colors.textOnNavy,
                fontWeight: FontWeight.w600,
              ),
            ),
            if (compared != null) TextSpan(text: '. $compared'),
          ],
        ),
        style: context.text.caption.copyWith(color: colors.textOnNavyMuted),
      ),
    );
  }
}

/// A small label and amount on the navy card.
class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});

  final String label;
  final double value;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: context.text.overline.copyWith(
              color: colors.textOnNavyMuted,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: Dimens.gapXs),
          AnimatedNumber(
            value: value,
            builder: (context, shown) => FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                formatZmw(shown),
                style: context.text.statValue.copyWith(
                  color: colors.textOnNavy,
                ),
                maxLines: 1,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
