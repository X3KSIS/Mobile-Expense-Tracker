import 'package:flutter/material.dart';

import '../../../utils/currency.dart';
import '../../core/themes/colors.dart';
import '../../core/themes/dimens.dart';
import '../../core/themes/gradients.dart';
import '../../core/themes/theme.dart';
import '../../core/ui/animated_number.dart';
import '../../core/ui/mesh_gradient_box.dart';

/// Navy card with what savings holds, and Add money / Take out.
class SavingsBalanceCard extends StatelessWidget {
  const SavingsBalanceCard({
    super.key,
    required this.balance,
    required this.onAdd,
    required this.onTakeOut,
  });

  final double balance;

  /// Null disables the button (no everyday wallet to move from or to).
  final VoidCallback? onAdd;
  final VoidCallback? onTakeOut;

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
          Row(
            children: [
              Icon(
                Icons.lock_open_rounded,
                size: Dimens.iconSizeSmall,
                color: colors.textOnNavyMuted,
              ),
              const SizedBox(width: Dimens.gapXs),
              Text(
                'IN SAVINGS',
                style: context.text.overline.copyWith(
                  color: colors.textOnNavyMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: Dimens.gapS),
          _Amount(balance: balance),
          const SizedBox(height: Dimens.gapXs),
          Text(
            'Kept out of your wallets and safe to spend',
            style: context.text.body.copyWith(color: colors.textOnNavyMuted),
          ),
          const SizedBox(height: Dimens.gapL),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  onPressed: onAdd,
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Add money'),
                ),
              ),
              const SizedBox(width: Dimens.gapM),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: onTakeOut,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: colors.textOnNavy,
                    side: BorderSide(color: colors.navyTrack),
                  ),
                  icon: const Icon(Icons.north_east_rounded),
                  label: const Text('Take out'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Amount extends StatelessWidget {
  const _Amount({required this.balance});

  final double balance;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return AnimatedNumber(
      value: balance,
      builder: (context, value) {
        final money = splitMoney(value);
        return Semantics(
          label: 'In savings ${formatZmw(balance)}',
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
