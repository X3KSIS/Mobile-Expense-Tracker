import 'package:flutter/material.dart';

import '../../../domain/models/budget_progress.dart';
import '../../../utils/currency.dart';
import '../../core/themes/colors.dart';
import '../../core/themes/dimens.dart';
import '../../core/themes/motion.dart';
import '../../core/themes/theme.dart';
import '../../core/ui/category_tile.dart';
import '../../core/ui/expandable_section.dart';
import '../../core/ui/progress_bar.dart';
import '../../core/ui/stat_tile.dart';
import '../../core/ui/status_badge.dart';
import 'budget_bar.dart';

/// One budget: category, what is left (or over), a bar with a "today"
/// marker, how spending compares with an even pace, and a status badge.
///
/// A fixed budget (rent, a subscription) is paid in one go, so it shows
/// whether it is paid instead: no "today" marker, no pace and no per-day
/// figures, and a button to record the payment.
///
/// Tapping the card expands it (350 ms, ease out) to show what can be
/// spent per day, the daily average (or the paid button) and an edit
/// button.
class BudgetCard extends StatefulWidget {
  const BudgetCard({
    super.key,
    required this.progress,
    required this.planned,
    required this.cycleFraction,
    required this.dailyAllowance,
    required this.dailyAverage,
    required this.onEdit,
    this.onMarkPaid,
  });

  final BudgetProgress progress;

  /// What would have been spent by today at an even pace.
  final double planned;

  /// How far through the cycle today is, 0 to 1.
  final double cycleFraction;

  /// What can still be spent each day for the rest of the cycle.
  final double dailyAllowance;

  /// Average spent per day so far this cycle.
  final double dailyAverage;
  final VoidCallback onEdit;

  /// Records what is still to pay on a fixed budget; null while busy.
  final VoidCallback? onMarkPaid;

  @override
  State<BudgetCard> createState() => _BudgetCardState();
}

class _BudgetCardState extends State<BudgetCard> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final progress = widget.progress;
    final radius = BorderRadius.circular(Dimens.radiusList);
    return Semantics(
      expanded: _expanded,
      hint: _expanded ? 'Hides details' : 'Shows details',
      child: Material(
        color: colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(color: colors.border),
        ),
        child: InkWell(
          onTap: () => setState(() => _expanded = !_expanded),
          borderRadius: radius,
          child: Padding(
            padding: const EdgeInsets.all(Dimens.gapL),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _Header(progress: progress, expanded: _expanded),
                const SizedBox(height: Dimens.gapM),
                if (progress.isFixed) ...[
                  _PaidBar(progress: progress),
                  const SizedBox(height: Dimens.gapS),
                  _PaidRow(progress: progress),
                ] else ...[
                  _PaceBar(
                    progress: progress,
                    cycleFraction: widget.cycleFraction,
                  ),
                  const SizedBox(height: Dimens.gapS),
                  _PaceRow(progress: progress, planned: widget.planned),
                ],
                ExpandableSection(
                  expanded: _expanded,
                  child: _Details(
                    progress: progress,
                    dailyAllowance: widget.dailyAllowance,
                    dailyAverage: widget.dailyAverage,
                    onEdit: widget.onEdit,
                    onMarkPaid: widget.onMarkPaid,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Icon, name and "ZMW 3,200 of 3,300" with what is left on the right; for
/// a fixed budget, the amount each cycle with what is still to pay (or
/// what was paid).
class _Header extends StatelessWidget {
  const _Header({required this.progress, required this.expanded});

  final BudgetProgress progress;
  final bool expanded;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final budget = progress.budget;
    final over = progress.isOverLimit;
    final paid = progress.paymentStatus == PaymentStatus.paid;
    final (String caption, double amount, String note) = progress.isFixed
        ? (
            '${formatZmw(progress.limit)} each cycle',
            paid ? progress.spent : progress.toPay,
            paid ? 'paid' : 'to pay',
          )
        : (
            '$currencyCode ${formatWhole(progress.spent)} of '
                '${formatWhole(progress.limit)}',
            over ? progress.overBy : progress.remaining,
            over ? 'over' : 'left',
          );
    return Row(
      children: [
        CategoryTile(icon: budget.categoryIcon),
        const SizedBox(width: Dimens.gapM),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                budget.categoryName,
                style: context.text.listTitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 2),
              Text(
                caption,
                style: context.text.caption,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
        const SizedBox(width: Dimens.gapS),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              formatZmw(amount),
              style: context.text.listAmount.copyWith(
                color: over ? colors.accentText : colors.textPrimary,
              ),
            ),
            const SizedBox(height: 2),
            Text(note, style: context.text.caption),
          ],
        ),
        const SizedBox(width: Dimens.gapXs),
        AnimatedRotation(
          turns: expanded ? 0.5 : 0,
          duration: AppMotion.expand,
          curve: AppMotion.expandCurve,
          child: Icon(
            Icons.expand_more_rounded,
            size: Dimens.iconSize,
            color: colors.textSecondary,
          ),
        ),
      ],
    );
  }
}

/// The bar of a day-to-day budget, with its "today" marker.
class _PaceBar extends StatelessWidget {
  const _PaceBar({required this.progress, required this.cycleFraction});

  final BudgetProgress progress;
  final double cycleFraction;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return BudgetBar(
      value: progress.percentUsed,
      planned: cycleFraction,
      color: progress.needsAttention ? colors.accentStrong : colors.accent,
      markerColor: colors.textPrimary,
      semanticLabel:
          '${progress.budget.categoryName}: '
          '${progress.percentRounded}% used, '
          '${(cycleFraction * 100).round()}% of the cycle gone',
    );
  }
}

/// The bar of a fixed budget: how much of it is paid, with no "today"
/// marker, since it is paid in one go.
class _PaidBar extends StatelessWidget {
  const _PaidBar({required this.progress});

  final BudgetProgress progress;

  @override
  Widget build(BuildContext context) {
    final paid = progress.paymentStatus == PaymentStatus.paid;
    return ProgressBar(
      value: paid ? 1 : progress.percentUsed,
      semanticLabel:
          '${progress.budget.categoryName}: '
          '${paid ? 'paid' : '${progress.percentRounded}% paid'}',
    );
  }
}

/// How spending compares with an even pace by today, and the status badge.
class _PaceRow extends StatelessWidget {
  const _PaceRow({required this.progress, required this.planned});

  final BudgetProgress progress;
  final double planned;

  String _pace() {
    final limit = progress.limit;
    final spent = progress.spent;
    if (progress.status == BudgetStatus.notStarted) {
      return 'Nothing spent yet';
    }
    if (progress.isOverLimit) {
      return '${progress.percentRounded}% of the limit used';
    }
    final gap = spent - planned;
    if (gap.abs() < limit * 0.05) return 'On pace for today';
    return gap > 0
        ? '$currencyCode ${formatWhole(gap)} over plan so far'
        : '$currencyCode ${formatWhole(-gap)} under plan so far';
  }

  @override
  Widget build(BuildContext context) {
    final (tone, label) = switch (progress.status) {
      BudgetStatus.notStarted => (StatusTone.neutral, 'Not started'),
      BudgetStatus.onTrack => (StatusTone.success, 'On track'),
      BudgetStatus.nearLimit => (StatusTone.warning, 'Near limit'),
      BudgetStatus.overLimit => (StatusTone.danger, 'Over budget'),
    };
    return Row(
      children: [
        Expanded(
          child: Text(_pace(), style: context.text.caption, maxLines: 2),
        ),
        const SizedBox(width: Dimens.gapS),
        StatusBadge(tone: tone, label: label),
      ],
    );
  }
}

/// Whether a fixed budget is paid this cycle, and the status badge.
class _PaidRow extends StatelessWidget {
  const _PaidRow({required this.progress});

  final BudgetProgress progress;

  String _line() {
    final extra = progress.spent - progress.limit;
    return switch (progress.paymentStatus) {
      PaymentStatus.notPaid => 'Not paid yet this cycle',
      PaymentStatus.partlyPaid =>
        '${formatZmw(progress.spent)} paid, ${formatZmw(progress.toPay)} '
            'still to pay',
      PaymentStatus.paid when extra >= 1 =>
        'Paid, ${formatZmw(extra)} more than usual',
      PaymentStatus.paid => 'Paid for this cycle',
    };
  }

  @override
  Widget build(BuildContext context) {
    final (tone, label) = switch (progress.paymentStatus) {
      PaymentStatus.notPaid => (StatusTone.neutral, 'Not paid'),
      PaymentStatus.partlyPaid => (StatusTone.warning, 'Part paid'),
      PaymentStatus.paid => (StatusTone.success, 'Paid'),
    };
    return Row(
      children: [
        Expanded(
          child: Text(_line(), style: context.text.caption, maxLines: 2),
        ),
        const SizedBox(width: Dimens.gapS),
        StatusBadge(tone: tone, label: label),
      ],
    );
  }
}

class _Details extends StatelessWidget {
  const _Details({
    required this.progress,
    required this.dailyAllowance,
    required this.dailyAverage,
    required this.onEdit,
    required this.onMarkPaid,
  });

  final BudgetProgress progress;
  final double dailyAllowance;
  final double dailyAverage;
  final VoidCallback onEdit;
  final VoidCallback? onMarkPaid;

  /// What carrying over did to this cycle's limit.
  String _carryLine() {
    final carried = progress.carried;
    final base = formatZmw(progress.budget.limit);
    if (carried > 0) {
      return 'Includes ${formatZmw(carried)} left from earlier cycles on top '
          'of $base. What is left at payday carries on.';
    }
    if (carried < 0) {
      return '${formatZmw(-carried)} less than $base, after going over '
          'before. What is left at payday carries on.';
    }
    return 'What is left at payday carries into the next cycle.';
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: Dimens.gapL),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (progress.isFixed)
            _MarkPaid(progress: progress, onMarkPaid: onMarkPaid)
          else
            Row(
              children: [
                Expanded(
                  child: StatTile(
                    label: 'Left per day',
                    value: formatZmw(dailyAllowance),
                    icon: Icons.today_outlined,
                  ),
                ),
                const SizedBox(width: Dimens.gapM),
                Expanded(
                  child: StatTile(
                    label: 'Spent per day',
                    value: formatZmw(dailyAverage),
                    icon: Icons.show_chart_rounded,
                  ),
                ),
              ],
            ),
          if (progress.budget.rollsOver && !progress.isFixed) ...[
            const SizedBox(height: Dimens.gapM),
            Text(_carryLine(), style: context.text.caption),
          ],
          const SizedBox(height: Dimens.gapS),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Hold and drag to reorder',
                  style: context.text.caption,
                ),
              ),
              TextButton.icon(
                onPressed: onEdit,
                icon: const Icon(
                  Icons.edit_outlined,
                  size: Dimens.iconSizeSmall,
                ),
                label: const Text('Edit'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// For a fixed budget: a button recording what is still to pay, or a line
/// saying it is paid. Paying it some other way (Add, a message) counts too.
class _MarkPaid extends StatelessWidget {
  const _MarkPaid({required this.progress, required this.onMarkPaid});

  final BudgetProgress progress;
  final VoidCallback? onMarkPaid;

  @override
  Widget build(BuildContext context) {
    final toPay = progress.toPay;
    if (toPay <= 0) {
      return Text(
        'Paid for this cycle. It shows as not paid again from payday.',
        style: context.text.caption,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OutlinedButton.icon(
          onPressed: onMarkPaid,
          icon: const Icon(Icons.check_rounded, size: Dimens.iconSizeSmall),
          label: Text('Mark paid · ${formatZmw(toPay)}'),
        ),
        const SizedBox(height: Dimens.gapXs),
        Text(
          'Records ${formatZmw(toPay)} under ${progress.budget.categoryName} '
          'today. Adding the payment yourself counts too.',
          style: context.text.caption,
        ),
      ],
    );
  }
}
