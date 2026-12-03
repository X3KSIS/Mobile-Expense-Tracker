import 'package:flutter/material.dart';

import '../../../domain/models/debt.dart';
import '../../../utils/currency.dart';
import '../../../utils/dates.dart';
import '../../core/themes/colors.dart';
import '../../core/themes/dimens.dart';
import '../../core/themes/theme.dart';
import '../../core/ui/category_tile.dart';
import '../../core/ui/fade_switcher.dart';
import '../../core/ui/list_card.dart';
import '../../core/ui/primary_button.dart';
import '../../core/ui/progress_bar.dart';
import '../view_models/debts_view_model.dart';
import 'debt_payment_sheet.dart';
import 'debt_row.dart';
import 'debt_sheet.dart';

/// Opens one debt: what is left, its repayments, and what can be done.
Future<void> showDebtDetailsSheet(
  BuildContext context, {
  required DebtsViewModel viewModel,
  required String debtId,
}) {
  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    builder: (_) => DebtDetailsSheet(viewModel: viewModel, debtId: debtId),
  );
}

/// A debt in full: who, what is left, how much is paid back, when it is
/// due, and each repayment. Record a payment, edit, settle or reopen.
/// Follows the view model, so it updates as payments are recorded.
class DebtDetailsSheet extends StatefulWidget {
  const DebtDetailsSheet({
    super.key,
    required this.viewModel,
    required this.debtId,
  });

  final DebtsViewModel viewModel;
  final String debtId;

  @override
  State<DebtDetailsSheet> createState() => _DebtDetailsSheetState();
}

class _DebtDetailsSheetState extends State<DebtDetailsSheet> {
  bool _closing = false;

  DebtsViewModel get _vm => widget.viewModel;

  void _closeIfGone() {
    if (_closing || _vm.standingOf(widget.debtId) != null) return;
    _closing = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) Navigator.of(context).pop();
    });
  }

  Future<bool> _confirm({
    required String title,
    required String message,
    required String action,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            style: TextButton.styleFrom(
              foregroundColor: context.colors.textPrimary,
            ),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(action),
          ),
        ],
      ),
    );
    return confirmed ?? false;
  }

  Future<void> _settle(DebtStanding s) async {
    final ok = await _confirm(
      title: 'Mark as settled?',
      message:
          '${formatZmw(s.remaining)} is still left. Mark it settled when '
          'the rest is forgiven or written off. You can reopen it later.',
      action: 'Mark settled',
    );
    if (ok) _vm.settle.execute(s.debt.id);
  }

  Future<void> _removePayment(DebtPayment p) async {
    final ok = await _confirm(
      title: 'Remove this payment?',
      message:
          '${formatZmw(p.amount)} on ${formatDayMonth(p.date)} comes off '
          'what is paid back.',
      action: 'Remove',
    );
    if (ok) _vm.deletePayment.execute(p.id);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _vm,
      builder: (context, _) {
        final s = _vm.standingOf(widget.debtId);
        if (s == null) {
          _closeIfGone();
          return const SizedBox(height: 120);
        }
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              Dimens.screenPadding,
              0,
              Dimens.screenPadding,
              Dimens.screenPadding,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _Header(standing: s),
                const SizedBox(height: Dimens.sectionGap),
                _Figures(standing: s, now: _vm.now),
                const SizedBox(height: Dimens.sectionGap),
                ..._actions(context, s),
                const SizedBox(height: Dimens.sectionGap),
                Text(
                  s.debt.iOwe ? 'Payments' : 'Money back',
                  style: context.text.sectionTitle,
                ),
                const SizedBox(height: Dimens.gapM),
                FadeSwitcher(
                  child: s.payments.isEmpty
                      ? Text(
                          key: const ValueKey('none'),
                          'Nothing paid back yet.',
                          style: context.text.body.copyWith(
                            color: context.colors.textSecondary,
                          ),
                        )
                      : ListCard(
                          key: const ValueKey('payments'),
                          children: [
                            for (final p in s.payments)
                              _PaymentRow(
                                key: ValueKey(p.id),
                                payment: p,
                                onTap: () => _removePayment(p),
                              ),
                          ],
                        ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  List<Widget> _actions(BuildContext context, DebtStanding s) {
    final reopenable = s.debt.closedAt != null && !s.isPaidOff;
    return [
      if (!s.isSettled)
        PrimaryButton(
          label: s.debt.iOwe ? 'Record a payment' : 'Record money back',
          onPressed: () =>
              showDebtPaymentSheet(context, viewModel: _vm, standing: s),
        ),
      const SizedBox(height: Dimens.gapM),
      Row(
        children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: () {
                final navigator = Navigator.of(context);
                navigator.pop();
                showDebtSheet(navigator.context, viewModel: _vm, debt: s.debt);
              },
              icon: const Icon(Icons.edit_outlined),
              label: const Text('Edit'),
            ),
          ),
          if (!s.isSettled) ...[
            const SizedBox(width: Dimens.gapM),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _vm.settle.running ? null : () => _settle(s),
                icon: const Icon(Icons.done_all_rounded),
                label: const Text('Settle'),
              ),
            ),
          ],
          if (reopenable) ...[
            const SizedBox(width: Dimens.gapM),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _vm.reopen.running
                    ? null
                    : () => _vm.reopen.execute(s.debt.id),
                icon: const Icon(Icons.undo_rounded),
                label: const Text('Reopen'),
              ),
            ),
          ],
        ],
      ),
    ];
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.standing});

  final DebtStanding standing;

  @override
  Widget build(BuildContext context) {
    final debt = standing.debt;
    final note = debt.note;
    return Row(
      children: [
        IconTile(icon: debtIcon(debt)),
        const SizedBox(width: Dimens.gapM),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(debt.person, style: context.text.sectionTitle),
              const SizedBox(height: 2),
              Text(
                [
                  '${debt.iOwe ? 'You borrowed' : 'You lent'} '
                      '${formatZmw(debt.amount)} on '
                      '${formatDayMonth(debt.startedAt)}',
                  ?note,
                ].join(' · '),
                style: context.text.caption,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// What is left, the bar, what is paid, and when it is due.
class _Figures extends StatelessWidget {
  const _Figures({required this.standing, required this.now});

  final DebtStanding standing;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final s = standing;
    final colors = context.colors;
    final badge = dueBadge(s, now);
    final percent = (s.progress * 100).round();
    return Container(
      padding: const EdgeInsets.all(Dimens.gapL),
      decoration: BoxDecoration(
        color: colors.surfaceMuted,
        borderRadius: BorderRadius.circular(Dimens.radiusTile),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            s.isSettled ? 'SETTLED' : 'STILL TO ${s.debt.iOwe ? 'PAY' : 'GET'}',
            style: context.text.overline,
          ),
          const SizedBox(height: Dimens.gapXs),
          Text(formatZmw(s.remaining), style: context.text.statValue),
          const SizedBox(height: Dimens.gapM),
          ProgressBar(
            value: s.progress,
            color: s.debt.iOwe ? null : colors.success,
            semanticLabel: '$percent percent paid back',
          ),
          const SizedBox(height: Dimens.gapS),
          Text(
            '${formatZmw(s.paid)} paid back · $percent%'
            '${s.overpaid > 0 ? ' · ${formatZmw(s.overpaid)} over' : ''}',
            style: context.text.caption,
          ),
          if (badge != null) ...[const SizedBox(height: Dimens.gapS), badge],
        ],
      ),
    );
  }
}

class _PaymentRow extends StatelessWidget {
  const _PaymentRow({super.key, required this.payment, required this.onTap});

  final DebtPayment payment;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final note = payment.note;
    return Semantics(
      hint: 'Tap to remove',
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: Dimens.menuRowMinHeight),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: Dimens.gapL,
              vertical: Dimens.gapM,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        formatPickerDate(payment.date),
                        style: context.text.listTitle,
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
                Text(formatZmw(payment.amount), style: context.text.listAmount),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
