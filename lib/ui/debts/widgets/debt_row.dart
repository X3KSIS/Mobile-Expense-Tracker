import 'package:flutter/material.dart';

import '../../../domain/models/debt.dart';
import '../../../utils/currency.dart';
import '../../../utils/dates.dart';
import '../../core/themes/colors.dart';
import '../../core/themes/dimens.dart';
import '../../core/themes/theme.dart';
import '../../core/ui/category_tile.dart';
import '../../core/ui/progress_bar.dart';
import '../../core/ui/status_badge.dart';

/// The icon for a debt: money going out for what the user owes, coming in
/// for what they are owed.
IconData debtIcon(Debt debt) =>
    debt.iOwe ? Icons.call_made_rounded : Icons.call_received_rounded;

/// When a running debt is due, as a badge: overdue, due soon, or the
/// date. Null when it has no due date.
Widget? dueBadge(DebtStanding s, DateTime now) {
  final days = s.daysUntilDue(now);
  if (days == null || s.isSettled) return null;
  if (days < 0) {
    final late = -days;
    return StatusBadge(
      tone: StatusTone.danger,
      label: 'Overdue by $late ${late == 1 ? 'day' : 'days'}',
    );
  }
  if (days == 0) {
    return const StatusBadge(tone: StatusTone.warning, label: 'Due today');
  }
  if (days <= 7) {
    return StatusBadge(
      tone: StatusTone.warning,
      label: days == 1 ? 'Due tomorrow' : 'Due in $days days',
    );
  }
  return StatusBadge(
    tone: StatusTone.neutral,
    label: 'Due ${formatDayMonth(s.debt.dueDate!)}',
  );
}

/// One debt: who, what is left, how much is paid back and when it is due.
class DebtRow extends StatelessWidget {
  const DebtRow({
    super.key,
    required this.standing,
    required this.now,
    required this.onTap,
  });

  final DebtStanding standing;
  final DateTime now;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = standing;
    final debt = s.debt;
    final percent = (s.progress * 100).round();
    final badge = dueBadge(s, now);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(Dimens.gapL),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                IconTile(icon: debtIcon(debt)),
                const SizedBox(width: Dimens.gapM),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        debt.person,
                        style: context.text.listTitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${formatZmw(s.paid)} of ${formatZmw(debt.amount)} '
                        '${debt.iOwe ? 'paid' : 'back'}',
                        style: context.text.caption,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: Dimens.gapM),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      formatZmw(s.remaining),
                      style: context.text.listAmount,
                    ),
                    Text('left', style: context.text.caption),
                  ],
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.only(
                top: Dimens.gapM,
                left: Dimens.iconTileSize + Dimens.gapM,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ProgressBar(
                    value: s.progress,
                    color: debt.iOwe ? null : context.colors.success,
                    semanticLabel: '$percent percent paid back',
                  ),
                  if (badge != null) ...[
                    const SizedBox(height: Dimens.gapS),
                    badge,
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A settled debt: who, when it was settled, and how.
class SettledDebtRow extends StatelessWidget {
  const SettledDebtRow({
    super.key,
    required this.standing,
    required this.onTap,
  });

  final DebtStanding standing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = standing;
    final settledAt = s.settledAt;
    final how = s.isPaidOff
        ? (s.debt.iOwe ? 'Paid off' : 'Paid back')
        : 'Marked settled with ${formatZmw(s.remaining)} left';
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(Dimens.gapL),
        child: Row(
          children: [
            SizedBox(
              width: Dimens.iconTileSize,
              child: Center(
                child: StatusMark(
                  tone: s.isPaidOff ? StatusTone.success : StatusTone.neutral,
                ),
              ),
            ),
            const SizedBox(width: Dimens.gapM),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    s.debt.person,
                    style: context.text.listTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    settledAt == null
                        ? how
                        : '$how · ${formatDayMonth(settledAt)}',
                    style: context.text.caption,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: Dimens.gapM),
            Text(formatZmw(s.debt.amount), style: context.text.listAmount),
          ],
        ),
      ),
    );
  }
}
