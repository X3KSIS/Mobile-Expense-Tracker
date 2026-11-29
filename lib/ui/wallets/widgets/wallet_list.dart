import 'package:flutter/material.dart';

import '../../../domain/models/wallet.dart';
import '../../../domain/models/wallet_balances.dart';
import '../../../domain/models/wallet_spending.dart';
import '../../../utils/currency.dart';
import '../../core/themes/colors.dart';
import '../../core/themes/dimens.dart';
import '../../core/themes/theme.dart';
import '../../core/ui/animated_number.dart';
import '../../core/ui/list_card.dart';
import '../../core/ui/progress_bar.dart';
import '../../core/ui/status_badge.dart';
import '../../core/ui/wallet_tile.dart';

/// Each wallet with its balance, what was spent from it this cycle and
/// its share of all spending. Tap one to edit it.
class WalletList extends StatelessWidget {
  const WalletList({
    super.key,
    required this.balances,
    required this.spendingOf,
    required this.shareOf,
    required this.period,
    required this.onWalletTap,
  });

  final List<WalletBalance> balances;
  final WalletSpending Function(String walletId) spendingOf;
  final double Function(String walletId) shareOf;

  /// "this month" or "since payday".
  final String period;
  final ValueChanged<Wallet> onWalletTap;

  @override
  Widget build(BuildContext context) {
    return ListCard(
      children: [
        for (final b in balances)
          _WalletRow(
            key: ValueKey(b.wallet.id),
            balance: b,
            spending: spendingOf(b.wallet.id),
            share: shareOf(b.wallet.id),
            period: period,
            onTap: () => onWalletTap(b.wallet),
          ),
      ],
    );
  }
}

class _WalletRow extends StatelessWidget {
  const _WalletRow({
    super.key,
    required this.balance,
    required this.spending,
    required this.share,
    required this.period,
    required this.onTap,
  });

  final WalletBalance balance;
  final WalletSpending spending;
  final double share;
  final String period;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final wallet = balance.wallet;
    final negative = balance.balance < 0;
    final percent = (share * 100).round();
    final spentText = spending.payments == 0
        ? 'Nothing spent $period'
        : '${formatZmw(spending.spent)} spent $period, '
              '$percent% of your spending';
    final caption = spending.payments == 0
        ? 'Nothing spent yet'
        : '${formatZmw(spending.spent)} spent · $percent%';
    return Semantics(
      button: true,
      label:
          '${wallet.name}, ${walletKindLabel(wallet.kind)}, '
          '${formatZmw(balance.balance)}. $spentText'
          '${negative ? '. Below zero' : ''}',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(Dimens.gapL),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              WalletIconTile(kind: wallet.kind),
              const SizedBox(width: Dimens.gapM),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _TitleLine(wallet: wallet, balance: balance.balance),
                    const SizedBox(height: 2),
                    Text(
                      caption,
                      style: context.text.caption,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (spending.payments > 0) ...[
                      const SizedBox(height: Dimens.gapS),
                      ProgressBar(value: share),
                    ],
                    if (negative) ...[
                      const SizedBox(height: Dimens.gapS),
                      const _BelowZero(),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Name on the left, balance on the right (red below zero).
class _TitleLine extends StatelessWidget {
  const _TitleLine({required this.wallet, required this.balance});

  final Wallet wallet;
  final double balance;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            wallet.name,
            style: context.text.listTitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        const SizedBox(width: Dimens.gapS),
        AnimatedNumber(
          value: balance,
          builder: (context, value) => Text(
            formatZmw(value),
            style: context.text.listAmount.copyWith(
              color: value < 0 ? context.colors.error : null,
            ),
          ),
        ),
      ],
    );
  }
}

/// A wallet below zero usually means an income or transfer wasn't
/// recorded.
class _BelowZero extends StatelessWidget {
  const _BelowZero();

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.only(top: 1),
          child: StatusMark(tone: StatusTone.danger, size: 12),
        ),
        const SizedBox(width: Dimens.gapXs + 2),
        Expanded(
          child: Text(
            'Below zero. An income or transfer may be missing.',
            style: context.text.caption.copyWith(color: colors.error),
          ),
        ),
      ],
    );
  }
}
