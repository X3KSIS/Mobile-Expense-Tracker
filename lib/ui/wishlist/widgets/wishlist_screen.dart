import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../routing/routes.dart';
import '../../../utils/currency.dart';
import '../../../utils/result.dart';
import '../../core/themes/colors.dart';
import '../../core/themes/dimens.dart';
import '../../core/themes/motion.dart';
import '../../core/themes/theme.dart';
import '../../core/ui/empty_state.dart';
import '../../core/ui/expandable_section.dart';
import '../../core/ui/fade_switcher.dart';
import '../../core/ui/header_icon_button.dart';
import '../../core/ui/list_card.dart';
import '../../core/ui/screen_header.dart';
import '../../core/ui/skeleton.dart';
import '../view_models/wishlist_view_model.dart';
import 'wish_item_sheet.dart';
import 'wish_rows.dart';

/// Things the user is saving up for. Unlocking savings shows how close it
/// gets them to each; buying one records it as an expense.
class WishlistScreen extends StatefulWidget {
  const WishlistScreen({super.key, required this.viewModel});

  final WishlistViewModel viewModel;

  @override
  State<WishlistScreen> createState() => _WishlistScreenState();
}

class _WishlistScreenState extends State<WishlistScreen>
    with WidgetsBindingObserver {
  bool _showBought = false;

  WishlistViewModel get _vm => widget.viewModel;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _vm.lock();
    }
  }

  void _add() => showWishItemSheet(context, viewModel: _vm);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListenableBuilder(
          listenable: Listenable.merge([_vm, _vm.load, _vm.unlock]),
          builder: (context, _) => ListView(
            padding: const EdgeInsets.fromLTRB(
              Dimens.screenPadding,
              Dimens.gapL,
              Dimens.screenPadding,
              Dimens.screenPadding,
            ),
            children: [
              ScreenHeader(
                title: 'Wishlist',
                trailing: HeaderIconButton(
                  icon: Icons.add_rounded,
                  tooltip: 'Add to wishlist',
                  onPressed: _add,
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
    if (_vm.isLoading) {
      return const Shimmer(
        key: ValueKey('loading'),
        child: SkeletonListCard(rows: 3),
      );
    }
    if (_vm.hasError) {
      return EmptyState(
        key: const ValueKey('error'),
        icon: Icons.cloud_off_outlined,
        title: "Couldn't load your wishlist",
        message: 'Please try again.',
        actionLabel: 'Try again',
        onAction: _vm.load.execute,
      );
    }
    if (_vm.isEmpty) {
      return EmptyState(
        key: const ValueKey('empty'),
        icon: Icons.redeem_outlined,
        title: 'What are you saving for?',
        message:
            'Add the things you want to buy. With a savings wallet, you see '
            'how close you are to each.',
        actionLabel: 'Add to wishlist',
        onAction: _add,
      );
    }
    final saved = _vm.isUnlocked ? _vm.saved : null;
    final bought = _vm.bought;
    return Column(
      key: const ValueKey('list'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SavingsStrip(viewModel: _vm),
        const SizedBox(height: Dimens.sectionGap),
        if (_vm.wanted.isNotEmpty)
          ListCard(
            children: [
              for (final item in _vm.wanted)
                WishRow(
                  key: ValueKey(item.id),
                  item: item,
                  saved: saved,
                  onTap: () =>
                      showWishItemSheet(context, viewModel: _vm, item: item),
                ),
            ],
          )
        else
          Text(
            'Everything on your list is bought. Add something new with +.',
            style: context.text.body.copyWith(
              color: context.colors.textSecondary,
            ),
          ),
        if (bought.isNotEmpty) ...[
          const SizedBox(height: Dimens.sectionGap),
          _BoughtToggle(
            count: bought.length,
            open: _showBought,
            onTap: () => setState(() => _showBought = !_showBought),
          ),
          ExpandableSection(
            expanded: _showBought,
            child: Padding(
              padding: const EdgeInsets.only(top: Dimens.gapS),
              child: ListCard(
                children: [
                  for (final item in bought)
                    BoughtRow(
                      key: ValueKey(item.id),
                      item: item,
                      onTap: () => showWishItemSheet(
                        context,
                        viewModel: _vm,
                        item: item,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// The total wanted, and savings: set it up, unlock it, or what it holds.
class _SavingsStrip extends StatelessWidget {
  const _SavingsStrip({required this.viewModel});

  final WishlistViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final error = switch (viewModel.unlock.result) {
      Error(:final error) => WishlistViewModel.unlockMessageFor(error),
      _ => null,
    };
    final String detail;
    final Widget? action;
    if (!viewModel.hasSavings) {
      detail = 'Set up a savings wallet to see how close you are.';
      action = TextButton(
        onPressed: () => context.push(Routes.savings),
        child: const Text('Set up'),
      );
    } else if (!viewModel.isUnlocked) {
      detail = error ?? 'Unlock savings to see how close you are.';
      action = TextButton.icon(
        onPressed: viewModel.unlock.running ? null : viewModel.unlock.execute,
        icon: const Icon(
          Icons.lock_outline_rounded,
          size: Dimens.iconSizeSmall,
        ),
        label: const Text('Unlock'),
      );
    } else {
      detail = '${formatZmw(viewModel.saved)} in savings';
      action = null;
    }
    return Container(
      padding: const EdgeInsets.fromLTRB(
        Dimens.gapL,
        Dimens.gapM,
        Dimens.gapS,
        Dimens.gapM,
      ),
      decoration: BoxDecoration(
        color: colors.surfaceMuted,
        borderRadius: BorderRadius.circular(Dimens.radiusTile),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'WANTED · ${formatZmw(viewModel.total)}',
                  style: context.text.overline,
                ),
                const SizedBox(height: 2),
                AnimatedSwitcher(
                  duration: AppMotion.medium,
                  child: Text(
                    detail,
                    key: ValueKey(detail),
                    style: context.text.caption.copyWith(
                      color: error == null ? null : colors.error,
                    ),
                  ),
                ),
              ],
            ),
          ),
          ?action,
        ],
      ),
    );
  }
}

class _BoughtToggle extends StatelessWidget {
  const _BoughtToggle({
    required this.count,
    required this.open,
    required this.onTap,
  });

  final int count;
  final bool open;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(Dimens.radiusInput),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: Dimens.minTouchTarget),
        child: Row(
          children: [
            Expanded(
              child: Text('Bought ($count)', style: context.text.sectionTitle),
            ),
            AnimatedRotation(
              turns: open ? 0.5 : 0,
              duration: AppMotion.expand,
              curve: AppMotion.expandCurve,
              child: Icon(
                Icons.expand_more_rounded,
                color: context.colors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
