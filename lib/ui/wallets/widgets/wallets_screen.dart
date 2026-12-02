import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../routing/routes.dart';
import '../../core/themes/dimens.dart';
import '../../core/themes/theme.dart';
import '../../core/ui/empty_state.dart';
import '../../core/ui/fade_switcher.dart';
import '../../core/ui/header_icon_button.dart';
import '../../core/ui/primary_button.dart';
import '../../core/ui/screen_header.dart';
import '../../core/ui/skeleton.dart';
import '../view_models/wallets_view_model.dart';
import 'transfer_list.dart';
import 'transfer_sheet.dart';
import 'savings_row.dart';
import 'wallet_list.dart';
import 'wallet_sheet.dart';
import 'wallets_total_card.dart';

/// Every wallet (cash, mobile money, bank): the total and what went out
/// this pay cycle (charges too), moving money, each wallet's balance and
/// spending, and recent transfers.
class WalletsScreen extends StatelessWidget {
  const WalletsScreen({super.key, required this.viewModel});

  final WalletsViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListenableBuilder(
          listenable: Listenable.merge([viewModel, viewModel.load]),
          builder: (context, _) => ListView(
            padding: const EdgeInsets.fromLTRB(
              Dimens.screenPadding,
              Dimens.gapL,
              Dimens.screenPadding,
              Dimens.screenPadding,
            ),
            children: [
              ScreenHeader(
                title: 'Wallets',
                trailing: HeaderIconButton(
                  icon: Icons.add_rounded,
                  tooltip: 'Add wallet',
                  onPressed: () =>
                      showWalletSheet(context, viewModel: viewModel),
                ),
              ),
              const SizedBox(height: Dimens.sectionGap),
              FadeSwitcher(child: _body(context)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _body(BuildContext context) {
    if (viewModel.isLoading) {
      return const Shimmer(
        key: ValueKey('loading'),
        child: Column(
          children: [
            SkeletonBox(height: 150, radius: Dimens.radiusCard),
            SizedBox(height: Dimens.sectionGap),
            SkeletonListCard(rows: 3),
          ],
        ),
      );
    }
    if (viewModel.hasError) {
      return EmptyState(
        key: const ValueKey('error'),
        icon: Icons.cloud_off_outlined,
        title: "Couldn't load your wallets",
        message: 'Check your connection and try again.',
        actionLabel: 'Try again',
        onAction: viewModel.load.execute,
      );
    }
    final calendarMonth = viewModel.cycle.isCalendarMonth;
    final period = calendarMonth ? 'this month' : 'since payday';
    return Column(
      key: const ValueKey('content'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        WalletsTotalCard(
          total: viewModel.total,
          count: viewModel.balances.length,
          spent: viewModel.cycleSpent,
          fees: viewModel.cycleFees,
          carryOver: viewModel.carryOver,
          calendarMonth: calendarMonth,
        ),
        const SizedBox(height: Dimens.gapL),
        PrimaryButton(
          label: 'Move money',
          onPressed: viewModel.canTransfer
              ? () => showTransferSheet(context, viewModel: viewModel)
              : null,
        ),
        if (!viewModel.canTransfer) ...[
          const SizedBox(height: Dimens.gapS),
          Text(
            'Add a second wallet, or set up savings, to move money.',
            style: context.text.caption,
            textAlign: TextAlign.center,
          ),
        ],
        const SizedBox(height: Dimens.sectionGap + Dimens.gapS),
        _Heading(
          title: 'Your wallets',
          subtitle: 'What each holds and what went out of it $period',
        ),
        WalletList(
          balances: viewModel.balances,
          spendingOf: viewModel.spendingOf,
          shareOf: viewModel.shareOf,
          period: period,
          onWalletTap: (wallet) =>
              showWalletSheet(context, viewModel: viewModel, wallet: wallet),
        ),
        const SizedBox(height: Dimens.gapM),
        SavingsRow(
          isSetUp: viewModel.savingsWallet != null,
          onTap: () => context.push(Routes.savings),
        ),
        const SizedBox(height: Dimens.sectionGap + Dimens.gapS),
        const _Heading(
          title: 'Recent transfers',
          subtitle: 'Cash withdrawals, top-ups and money moved between wallets',
        ),
        TransferList(entries: viewModel.recentTransfers),
      ],
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: Dimens.gapM),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text(title, style: context.text.sectionTitle),
          ),
          const SizedBox(height: 2),
          Text(subtitle, style: context.text.caption),
        ],
      ),
    );
  }
}
