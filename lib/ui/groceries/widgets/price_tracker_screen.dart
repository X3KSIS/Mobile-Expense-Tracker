import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../domain/models/price_trends.dart';
import '../../../routing/routes.dart';
import '../../../utils/currency.dart';
import '../../../utils/dates.dart';
import '../../core/themes/colors.dart';
import '../../core/themes/dimens.dart';
import '../../core/themes/gradients.dart';
import '../../core/themes/theme.dart';
import '../../core/ui/category_tile.dart';
import '../../core/ui/empty_state.dart';
import '../../core/ui/fade_switcher.dart';
import '../../core/ui/list_card.dart';
import '../../core/ui/mesh_gradient_box.dart';
import '../../core/ui/screen_header.dart';
import '../../core/ui/skeleton.dart';
import '../view_models/price_tracker_view_model.dart';
import 'price_change_label.dart';

/// Every item bought, with its latest price and how it moved, and how
/// the basket compares with a few months ago.
class PriceTrackerScreen extends StatelessWidget {
  const PriceTrackerScreen({super.key, required this.viewModel});

  final PriceTrackerViewModel viewModel;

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
              const ScreenHeader(title: 'Price tracker'),
              const SizedBox(height: Dimens.sectionGap),
              FadeSwitcher(child: _body(context)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _body(BuildContext context) {
    final vm = viewModel;
    if (vm.isLoading) {
      return const Shimmer(
        key: ValueKey('loading'),
        child: Column(
          children: [
            SkeletonBox(height: 120, radius: Dimens.radiusCard),
            SizedBox(height: Dimens.sectionGap),
            SkeletonListCard(rows: 4),
          ],
        ),
      );
    }
    if (vm.hasError) {
      return EmptyState(
        key: const ValueKey('error'),
        icon: Icons.cloud_off_outlined,
        title: "Couldn't load your prices",
        message: 'Please try again.',
        actionLabel: 'Try again',
        onAction: vm.load.execute,
      );
    }
    if (vm.isEmpty) {
      return EmptyState(
        key: const ValueKey('empty'),
        icon: Icons.query_stats_rounded,
        title: 'No prices yet',
        message:
            'On your shopping list, tick items off and enter what you paid. '
            'Each price shows up here, so you can see what is going up.',
        actionLabel: 'Open shopping list',
        onAction: () => context.push(Routes.groceries),
      );
    }
    return Column(
      key: const ValueKey('content'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _BasketCard(change: vm.basketChange, items: vm.trends.length),
        const SizedBox(height: Dimens.sectionGap),
        Padding(
          padding: const EdgeInsets.only(
            left: Dimens.gapXs,
            bottom: Dimens.gapS,
          ),
          child: Semantics(
            header: true,
            child: Text('YOUR ITEMS', style: context.text.overline),
          ),
        ),
        ListCard(
          children: [
            for (final t in vm.trends)
              _TrendRow(
                key: ValueKey(t.latest.key),
                trend: t,
                onTap: () => context.push(Routes.priceItemFor(t.latest.key)),
              ),
          ],
        ),
      ],
    );
  }
}

/// Navy card: how the items bought lately cost against about three months
/// ago, or a note that it needs a few months of prices.
class _BasketCard extends StatelessWidget {
  const _BasketCard({required this.change, required this.items});

  final double? change;
  final int items;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final change = this.change;
    final percent = change == null ? 0 : (change.abs() * 100).round();
    final headline = change == null
        ? 'Not enough yet'
        : percent == 0
        ? 'No change'
        : '${change > 0 ? '+' : '−'}$percent%';
    final detail = change == null
        ? 'After a few months of prices on at least '
              '${PriceTrends.basketMinItems} items, this shows how your '
              'shopping costs compare with ${PriceTrends.basketDays ~/ 30} '
              'months ago.'
        : percent == 0
        ? 'Items you buy cost the same as about 3 months ago.'
        : 'Items you buy cost $percent% ${change > 0 ? 'more' : 'less'} '
              'than about 3 months ago.';
    return MeshGradientBox(
      mesh: context.gradients.navyMesh,
      padding: const EdgeInsets.all(Dimens.cardPadding + 2),
      borderRadius: BorderRadius.circular(Dimens.radiusCard),
      boxShadow: context.shadows.soft,
      child: Semantics(
        container: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'YOUR BASKET',
              style: context.text.overline.copyWith(
                color: colors.textOnNavyMuted,
              ),
            ),
            const SizedBox(height: Dimens.gapS),
            Text(
              headline,
              style:
                  (change == null
                          ? context.text.statValue
                          : context.text.amountLarge)
                      .copyWith(
                        color: change == null
                            ? colors.textOnNavy
                            : colors.accent,
                      ),
            ),
            const SizedBox(height: Dimens.gapXs),
            Text(
              detail,
              style: context.text.body.copyWith(color: colors.textOnNavyMuted),
            ),
            const SizedBox(height: Dimens.gapS),
            Text(
              '$items item${items == 1 ? '' : 's'} tracked',
              style: context.text.caption.copyWith(
                color: colors.textOnNavyMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TrendRow extends StatelessWidget {
  const _TrendRow({super.key, required this.trend, required this.onTap});

  final ItemTrend trend;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final latest = trend.latest;
    final shop = latest.shop.trim();
    final caption = [
      '${formatZmw(latest.unitPrice)} ${latest.unitLabel}',
      if (shop.isNotEmpty) shop,
      formatDayMonth(latest.date),
    ].join(' · ');
    return MergeSemantics(
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(Dimens.gapL),
          child: Row(
            children: [
              const IconTile(icon: Icons.shopping_basket_outlined),
              const SizedBox(width: Dimens.gapM),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      trend.name,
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
              PriceChangeLabel(change: trend.change),
            ],
          ),
        ),
      ),
    );
  }
}
