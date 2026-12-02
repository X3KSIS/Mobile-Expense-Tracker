import 'package:flutter/material.dart';

import '../../core/themes/colors.dart';
import '../../core/themes/dimens.dart';
import '../../core/themes/theme.dart';
import '../../core/ui/category_tile.dart';

/// The savings wallet on the Wallets page: locked, no balance shown. Or,
/// before it exists, an invitation to set it up.
class SavingsRow extends StatelessWidget {
  const SavingsRow({super.key, required this.isSetUp, required this.onTap});

  final bool isSetUp;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final radius = BorderRadius.circular(Dimens.radiusList);
    return Material(
      color: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(color: colors.border),
      ),
      child: InkWell(
        borderRadius: radius,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(Dimens.gapL),
          child: Row(
            children: [
              const CategoryTile(icon: 'savings'),
              const SizedBox(width: Dimens.gapM),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isSetUp ? 'Savings' : 'Set up savings',
                      style: context.text.listTitle,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      isSetUp
                          ? 'Locked. Not counted in the total above.'
                          : 'A wallet kept apart, opened with your fingerprint',
                      style: context.text.caption,
                    ),
                  ],
                ),
              ),
              Icon(
                isSetUp
                    ? Icons.lock_outline_rounded
                    : Icons.chevron_right_rounded,
                size: Dimens.iconSize,
                color: colors.textSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
