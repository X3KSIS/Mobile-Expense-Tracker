import 'package:flutter/material.dart';

import '../../../domain/models/wish_item.dart';
import '../../../utils/currency.dart';
import '../../../utils/dates.dart';
import '../../core/themes/colors.dart';
import '../../core/themes/dimens.dart';
import '../../core/themes/theme.dart';
import '../../core/ui/category_tile.dart';
import '../../core/ui/progress_bar.dart';
import '../../core/ui/status_badge.dart';

/// One wished-for item: icon, name, note and price. With [saved] (savings
/// unlocked) it also shows how much of the price savings covers.
class WishRow extends StatelessWidget {
  const WishRow({
    super.key,
    required this.item,
    required this.onTap,
    this.saved,
  });

  final WishItem item;
  final VoidCallback onTap;

  /// What savings holds, or null to keep it hidden.
  final double? saved;

  @override
  Widget build(BuildContext context) {
    final note = item.note;
    final saved = this.saved;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(Dimens.gapL),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                CategoryTile(icon: item.icon),
                const SizedBox(width: Dimens.gapM),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.name,
                        style: context.text.listTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (note != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          note,
                          style: context.text.caption,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: Dimens.gapM),
                Text(formatZmw(item.price), style: context.text.listAmount),
              ],
            ),
            if (saved != null) _Coverage(item: item, saved: saved),
          ],
        ),
      ),
    );
  }
}

/// The bar and what is left to save, under a row.
class _Coverage extends StatelessWidget {
  const _Coverage({required this.item, required this.saved});

  final WishItem item;
  final double saved;

  @override
  Widget build(BuildContext context) {
    final covered = item.coveredBy(saved);
    final percent = (covered * 100).round();
    final toGo = item.price - saved;
    return Padding(
      padding: const EdgeInsets.only(
        top: Dimens.gapM,
        left: Dimens.iconTileSize + Dimens.gapM,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ProgressBar(
            value: covered,
            semanticLabel: 'Savings cover $percent percent',
          ),
          const SizedBox(height: Dimens.gapS),
          covered >= 1
              ? const StatusBadge(
                  tone: StatusTone.success,
                  label: 'Your savings cover it',
                )
              : Text(
                  '$percent% saved · ${formatZmw(toGo)} to go',
                  style: context.text.caption,
                ),
        ],
      ),
    );
  }
}

/// A bought item: name, when, and the price.
class BoughtRow extends StatelessWidget {
  const BoughtRow({super.key, required this.item, required this.onTap});

  final WishItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(Dimens.gapL),
        child: Row(
          children: [
            const SizedBox(
              width: Dimens.iconTileSize,
              child: Center(child: StatusMark(tone: StatusTone.success)),
            ),
            const SizedBox(width: Dimens.gapM),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.name,
                    style: context.text.listTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Bought ${formatActivityTime(item.boughtAt!)}',
                    style: context.text.caption,
                  ),
                ],
              ),
            ),
            const SizedBox(width: Dimens.gapM),
            Text(
              formatZmw(item.price),
              style: context.text.listAmount.copyWith(
                color: colors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
