import 'package:flutter/material.dart';

import '../../../utils/currency.dart';
import '../../core/themes/colors.dart';
import '../../core/themes/dimens.dart';
import '../../core/themes/gradients.dart';
import '../../core/themes/theme.dart';
import '../../core/ui/animated_number.dart';
import '../../core/ui/mesh_gradient_box.dart';

/// Navy card with the money held across all wallets, and below it what
/// went out of them this pay cycle and how much of that was charges.
class WalletsTotalCard extends StatelessWidget {
  const WalletsTotalCard({
    super.key,
    required this.total,
    required this.count,
    required this.spent,
    required this.fees,
    required this.calendarMonth,
  });

  final double total;
  final int count;

  /// Spent from all wallets this cycle, and the charges within it.
  final double spent;
  final double fees;

  /// Whether the cycle is a calendar month ("this month") or runs from
  /// payday ("since payday").
  final bool calendarMonth;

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
