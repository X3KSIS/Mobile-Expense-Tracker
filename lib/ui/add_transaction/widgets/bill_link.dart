import 'package:flutter/material.dart';

import '../../../domain/models/bill.dart';
import '../../../utils/dates.dart';
import '../../core/themes/colors.dart';
import '../../core/themes/dimens.dart';
import '../../core/themes/theme.dart';

/// "Pays your DStv bill": shown when a new expense looks like a bill's
/// payment. Switched on, saving moves the bill to its next date.
class BillLink extends StatelessWidget {
  const BillLink({
    super.key,
    required this.bill,
    required this.pays,
    required this.onChanged,
  });

  final Bill bill;
  final bool pays;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final next = bill.advanced().nextDue;
    return MergeSemantics(
      child: Container(
        padding: const EdgeInsets.fromLTRB(
          Dimens.gapL,
          Dimens.gapS,
          Dimens.gapS,
          Dimens.gapS,
        ),
        decoration: BoxDecoration(
          color: colors.surfaceMuted,
          borderRadius: BorderRadius.circular(Dimens.radiusTile),
        ),
        child: Row(
          children: [
            Icon(
              Icons.event_available_outlined,
              size: Dimens.iconSizeSmall,
              color: colors.accentText,
            ),
            const SizedBox(width: Dimens.gapM),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Pays your ${bill.name} bill',
                    style: context.text.listTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    pays
                        ? 'Due ${formatDayMonth(bill.nextDue)}. Next due '
                              '${formatDayMonth(next)}'
                        : 'The bill stays due ${formatDayMonth(bill.nextDue)}',
                    style: context.text.caption,
                  ),
                ],
              ),
            ),
            Switch(value: pays, onChanged: onChanged),
          ],
        ),
      ),
    );
  }
}
