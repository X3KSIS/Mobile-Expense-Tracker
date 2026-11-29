import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../domain/models/bill.dart';
import '../../../domain/models/recurring_payment.dart';
import '../../../routing/routes.dart';
import '../../../utils/currency.dart';
import '../../../utils/dates.dart';
import '../../core/themes/dimens.dart';
import '../../core/themes/theme.dart';
import '../../core/ui/category_tile.dart';
import '../../core/ui/recurring_row.dart';

/// The user's bills in one line, then the biggest repeat payments found
/// in the spending, with a link to all of them.
class RegularPaymentsSummary extends StatelessWidget {
  const RegularPaymentsSummary({
    super.key,
    required this.payments,
    required this.now,
    this.bills = const [],
    this.billsMonthlyTotal = 0,
    this.shown = 3,
  });

  final List<RecurringPayment> payments;
  final DateTime now;

  /// The bills the user set up, soonest due first.
  final List<Bill> bills;
  final double billsMonthlyTotal;

  /// How many repeat payments to list before "See all".
  final int shown;

  @override
  Widget build(BuildContext context) {
    if (payments.isEmpty && bills.isEmpty) {
      return Text(
        'Nothing paid on a regular rhythm yet. Set up your bills, and rent, '
        'DStv or weekly fuel show up here once paid three times.',
        style: context.text.caption,
      );
    }
    final rows = <Widget>[
      if (bills.isNotEmpty)
        _BillsLine(bills: bills, monthlyTotal: billsMonthlyTotal),
      for (final p in payments.take(shown)) RecurringRow(payment: p, now: now),
    ];
    final total = payments.length + bills.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, row) in rows.indexed) ...[
          if (i > 0)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: Dimens.gapM),
              child: Divider(),
            ),
          row,
        ],
        const SizedBox(height: Dimens.gapS),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton(
            onPressed: () => context.push(Routes.recurring),
            child: Text(
              payments.length > shown
                  ? 'See all $total regular payments'
                  : 'See regular payments',
            ),
          ),
        ),
      ],
    );
  }
}

/// "Your bills · 3 set up · next DStv on 3 Dec", with what they cost a
/// month. Opens Bills.
class _BillsLine extends StatelessWidget {
  const _BillsLine({required this.bills, required this.monthlyTotal});

  final List<Bill> bills;
  final double monthlyTotal;

  @override
  Widget build(BuildContext context) {
    final next = bills.reduce((a, b) => a.nextDue.isBefore(b.nextDue) ? a : b);
    final count = bills.length;
    return MergeSemantics(
      child: InkWell(
        onTap: () => context.push(Routes.bills),
        borderRadius: BorderRadius.circular(Dimens.radiusTile),
        child: Row(
          children: [
            const IconTile(icon: Icons.event_repeat_rounded),
            const SizedBox(width: Dimens.gapM),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Your bills', style: context.text.listTitle),
                  const SizedBox(height: 2),
                  Text(
                    '$count set up · next ${next.name} on '
                    '${formatDayMonth(next.nextDue)}',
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
                Text(formatZmw(monthlyTotal), style: context.text.listAmount),
                const SizedBox(height: 2),
                Text('a month', style: context.text.caption),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
