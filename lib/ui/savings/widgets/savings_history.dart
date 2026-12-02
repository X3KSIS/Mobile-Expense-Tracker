import 'package:flutter/material.dart';

import '../../../utils/currency.dart';
import '../../../utils/dates.dart';
import '../../core/themes/colors.dart';
import '../../core/themes/dimens.dart';
import '../../core/themes/theme.dart';
import '../../core/ui/list_card.dart';
import '../view_models/savings_view_model.dart';

/// Money moved into and out of savings, and purchases paid from it.
class SavingsHistory extends StatelessWidget {
  const SavingsHistory({super.key, required this.entries});

  final List<SavingsEntry> entries;

  @override
  Widget build(BuildContext context) {
    if (entries.isEmpty) {
      return ListCard(
        children: [
          Padding(
            padding: const EdgeInsets.all(Dimens.cardPadding),
            child: Text(
              'Nothing yet. Use Add money to put some aside, or choose '
              'Savings when you move money from a wallet.',
              style: context.text.body.copyWith(
                color: context.colors.textSecondary,
              ),
              textAlign: TextAlign.center,
            ),
          ),
        ],
      );
    }
    return ListCard(
      children: [for (final entry in entries) _EntryRow(entry: entry)],
    );
  }
}

class _EntryRow extends StatelessWidget {
  const _EntryRow({required this.entry});

  final SavingsEntry entry;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final into = entry.amount >= 0;
    final note = entry.note;
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.all(Dimens.gapL),
        child: Row(
          children: [
            Container(
              width: Dimens.iconTileSize,
              height: Dimens.iconTileSize,
              decoration: BoxDecoration(
                color: colors.surfaceMuted,
                borderRadius: BorderRadius.circular(Dimens.radiusIconTile),
              ),
              child: Icon(
                into ? Icons.south_west_rounded : Icons.north_east_rounded,
                size: Dimens.iconSize,
                color: colors.textPrimary,
              ),
            ),
            const SizedBox(width: Dimens.gapM),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    entry.title,
                    style: context.text.listTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    [formatActivityTime(entry.date), ?note].join(' · '),
                    style: context.text.caption,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: Dimens.gapM),
            Text(
              formatZmwSigned(entry.amount, isIncome: into),
              style: context.text.listAmount.copyWith(
                color: into ? colors.success : null,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
