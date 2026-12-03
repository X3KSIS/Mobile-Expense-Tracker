import 'package:flutter/material.dart';

import '../../../utils/currency.dart';
import '../../core/themes/colors.dart';
import '../../core/themes/dimens.dart';
import '../../core/themes/gradients.dart';
import '../../core/themes/theme.dart';
import '../../core/ui/animated_number.dart';
import '../../core/ui/mesh_gradient_box.dart';

/// Navy card with what the user still owes, what they are owed, and how
/// many debts are overdue.
class DebtSummaryCard extends StatelessWidget {
  const DebtSummaryCard({
    super.key,
    required this.owing,
    required this.owed,
    required this.overdue,
  });

  final double owing;
  final double owed;
  final int overdue;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final muted = context.text.body.copyWith(color: colors.textOnNavyMuted);
    return MeshGradientBox(
      mesh: context.gradients.navyMesh,
      padding: const EdgeInsets.all(Dimens.cardPadding + 2),
      borderRadius: BorderRadius.circular(Dimens.radiusCard),
      boxShadow: context.shadows.soft,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'YOU OWE',
            style: context.text.overline.copyWith(
              color: colors.textOnNavyMuted,
            ),
          ),
          const SizedBox(height: Dimens.gapS),
          _Amount(value: owing, label: 'You owe'),
          const SizedBox(height: Dimens.gapL),
          Container(height: 1, color: colors.navyTrack),
          const SizedBox(height: Dimens.gapM),
          Row(
            children: [
              Expanded(child: Text('Owed to you', style: muted)),
              AnimatedNumber(
                value: owed,
                builder: (context, value) => Text(
                  formatZmw(value),
                  style: context.text.listAmount.copyWith(
                    color: colors.textOnNavy,
                  ),
                ),
              ),
            ],
          ),
          if (overdue > 0) ...[
            const SizedBox(height: Dimens.gapS),
            Row(
              children: [
                Icon(
                  Icons.schedule_rounded,
                  size: Dimens.iconSizeSmall,
                  color: colors.accent,
                ),
                const SizedBox(width: Dimens.gapXs + 2),
                Text(
                  overdue == 1
                      ? '1 debt is overdue'
                      : '$overdue debts are overdue',
                  style: muted,
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _Amount extends StatelessWidget {
  const _Amount({required this.value, required this.label});

  final double value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return AnimatedNumber(
      value: value,
      builder: (context, shown) {
        final money = splitMoney(shown);
        return Semantics(
          label: '$label ${formatZmw(value)}',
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
              maxLines: 1,
            ),
          ),
        );
      },
    );
  }
}
