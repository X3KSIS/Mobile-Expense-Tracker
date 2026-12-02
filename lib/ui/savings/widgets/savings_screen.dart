import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../routing/routes.dart';
import '../../../utils/currency.dart';
import '../../../utils/result.dart';
import '../../core/themes/colors.dart';
import '../../core/themes/dimens.dart';
import '../../core/themes/theme.dart';
import '../../core/ui/category_tile.dart';
import '../../core/ui/empty_state.dart';
import '../../core/ui/fade_switcher.dart';
import '../../core/ui/screen_header.dart';
import '../../core/ui/skeleton.dart';
import '../view_models/savings_view_model.dart';
import 'savings_balance_card.dart';
import 'savings_gate_cards.dart';
import 'savings_history.dart';
import 'savings_move_sheet.dart';

/// The savings wallet behind the phone's fingerprint or screen lock: set
/// it up, unlock it, see the balance and wishlist progress, and move
/// money in and out. Locks again whenever the app leaves the screen.
class SavingsScreen extends StatefulWidget {
  const SavingsScreen({super.key, required this.viewModel});

  final SavingsViewModel viewModel;

  @override
  State<SavingsScreen> createState() => _SavingsScreenState();
}

class _SavingsScreenState extends State<SavingsScreen>
    with WidgetsBindingObserver {
  /// The fingerprint prompt opens by itself once, when the page opens.
  bool _askedOnOpen = false;

  SavingsViewModel get _vm => widget.viewModel;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _vm.addListener(_askOnOpen);
    _askOnOpen();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _vm.removeListener(_askOnOpen);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _vm.lock();
    }
  }

  void _askOnOpen() {
    if (_askedOnOpen || _vm.isLoading || !_vm.isSetUp || _vm.isUnlocked) {
      return;
    }
    _askedOnOpen = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _vm.unlock.execute();
    });
  }

  static String? _errorOf(Result<void>? result) => switch (result) {
    Error(:final error) => SavingsViewModel.messageFor(error),
    _ => null,
  };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListenableBuilder(
          listenable: Listenable.merge([_vm, _vm.load, _vm.unlock, _vm.setUp]),
          builder: (context, _) => ListView(
            padding: const EdgeInsets.fromLTRB(
              Dimens.screenPadding,
              Dimens.gapL,
              Dimens.screenPadding,
              Dimens.screenPadding,
            ),
            children: [
              const ScreenHeader(title: 'Savings'),
              const SizedBox(height: Dimens.sectionGap),
              FadeSwitcher(child: _body(context)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _body(BuildContext context) {
    if (_vm.isLoading) {
      return const Shimmer(
        key: ValueKey('loading'),
        child: SkeletonBox(height: 220, radius: Dimens.radiusCard),
      );
    }
    if (_vm.hasError) {
      return EmptyState(
        key: const ValueKey('error'),
        icon: Icons.cloud_off_outlined,
        title: "Couldn't load your savings",
        message: 'Please try again.',
        actionLabel: 'Try again',
        onAction: _vm.load.execute,
      );
    }
    if (!_vm.isSetUp) {
      return SavingsSetupCard(
        key: const ValueKey('setup'),
        loading: _vm.setUp.running,
        error: _errorOf(_vm.setUp.result),
        validateOpening: _vm.validateOpeningBalance,
        onSetUp: _vm.setUp.execute,
      );
    }
    if (!_vm.isUnlocked) {
      return SavingsLockedCard(
        key: const ValueKey('locked'),
        loading: _vm.unlock.running,
        error: _errorOf(_vm.unlock.result),
        onUnlock: _vm.unlock.execute,
      );
    }
    return _Unlocked(key: const ValueKey('open'), viewModel: _vm);
  }
}

class _Unlocked extends StatelessWidget {
  const _Unlocked({super.key, required this.viewModel});

  final SavingsViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final canMove = viewModel.wallets.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SavingsBalanceCard(
          balance: viewModel.balance,
          onAdd: canMove
              ? () => showSavingsMoveSheet(
                  context,
                  viewModel: viewModel,
                  into: true,
                )
              : null,
          onTakeOut: canMove
              ? () => showSavingsMoveSheet(
                  context,
                  viewModel: viewModel,
                  into: false,
                )
              : null,
        ),
        const SizedBox(height: Dimens.sectionGap + Dimens.gapS),
        const _Heading(title: 'Wishlist'),
        _WishlistSummary(viewModel: viewModel),
        const SizedBox(height: Dimens.sectionGap + Dimens.gapS),
        const _Heading(title: 'Money in and out'),
        SavingsHistory(entries: viewModel.history),
      ],
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: Dimens.gapM),
      child: Semantics(
        header: true,
        child: Text(title, style: context.text.sectionTitle),
      ),
    );
  }
}

/// How far savings goes towards the wishlist; opens the wishlist.
class _WishlistSummary extends StatelessWidget {
  const _WishlistSummary({required this.viewModel});

  final SavingsViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final wanted = viewModel.wanted;
    final String title;
    final String detail;
    if (wanted.isEmpty) {
      title = 'Add what you are saving for';
      detail = 'See how close your savings get you to each one.';
    } else {
      final count = wanted.length;
      final covered = viewModel.affordableCount;
      title =
          '$count item${count == 1 ? '' : 's'} · '
          '${formatZmw(viewModel.wishlistTotal)}';
      detail = covered == 0
          ? 'Your savings don\'t cover any of them yet.'
          : 'Your savings cover $covered of them.';
    }
    final radius = BorderRadius.circular(Dimens.radiusList);
    return Material(
      color: colors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(color: colors.border),
      ),
      child: InkWell(
        borderRadius: radius,
        onTap: () => context.push(Routes.wishlist),
        child: Padding(
          padding: const EdgeInsets.all(Dimens.gapL),
          child: Row(
            children: [
              const CategoryTile(icon: 'wish'),
              const SizedBox(width: Dimens.gapM),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: context.text.listTitle),
                    const SizedBox(height: 2),
                    Text(detail, style: context.text.caption),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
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
