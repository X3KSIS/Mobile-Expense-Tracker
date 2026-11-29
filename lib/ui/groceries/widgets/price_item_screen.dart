import 'package:flutter/material.dart';

import '../../../domain/models/grocery.dart';
import '../../../domain/models/price_trends.dart';
import '../../../utils/currency.dart';
import '../../../utils/dates.dart';
import '../../core/themes/colors.dart';
import '../../core/themes/dimens.dart';
import '../../core/themes/theme.dart';
import '../../core/ui/empty_state.dart';
import '../../core/ui/fade_switcher.dart';
import '../../core/ui/list_card.dart';
import '../../core/ui/screen_header.dart';
import '../../core/ui/skeleton.dart';
import '../view_models/price_tracker_view_model.dart';
import 'price_change_label.dart';

/// One item's prices: the latest, how it moved, the cheapest shop, and
/// every price paid.
class PriceItemScreen extends StatelessWidget {
  const PriceItemScreen({super.key, required this.viewModel});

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
              ScreenHeader(title: viewModel.item?.name ?? 'Prices'),
              const SizedBox(height: Dimens.sectionGap),
              FadeSwitcher(child: _body()),
            ],
          ),
        ),
      ),
    );
  }

  Widget _body() {
    final vm = viewModel;
    if (vm.isLoading) {
      return const Shimmer(
        key: ValueKey('loading'),
        child: SkeletonListCard(rows: 3),
      );
    }
    final item = vm.item;
    if (item == null) {
      return const EmptyState(
        key: ValueKey('gone'),
        icon: Icons.query_stats_rounded,
        title: 'No prices for this item',
        message: 'Its prices may have been deleted.',
      );
    }
    return Column(
      key: const ValueKey('content'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Summary(trend: item),
        const SizedBox(height: Dimens.sectionGap),
        Builder(
          builder: (context) => Padding(
            padding: const EdgeInsets.only(
              left: Dimens.gapXs,
              bottom: Dimens.gapS,
            ),
            child: Semantics(
              header: true,
              child: Text('EVERY PRICE PAID', style: context.text.overline),
            ),
          ),
        ),
        ListCard(
          children: [
            for (final r in item.history)
              _RecordRow(
                key: ValueKey(r.id),
                record: r,
                onDelete: () => vm.deleteRecord.execute(r.id),
              ),
          ],
        ),
      ],
    );
  }
}

class _Summary extends StatelessWidget {
  const _Summary({required this.trend});

  final ItemTrend trend;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final latest = trend.latest;
    final previous = trend.previous;
    final cheapest = trend.cheapestShop;
    return Container(
      padding: const EdgeInsets.all(Dimens.cardPadding),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(Dimens.radiusCard),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('LATEST PRICE', style: context.text.overline),
          const SizedBox(height: Dimens.gapXs),
          Text(formatZmw(latest.unitPrice), style: context.text.amountMedium),
          const SizedBox(height: 2),
          Text(
            '${latest.unitLabel} · ${formatDayMonth(latest.date)}'
            '${latest.shop.trim().isEmpty ? '' : ' at ${latest.shop.trim()}'}',
            style: context.text.caption,
          ),
          if (previous != null) ...[
            const SizedBox(height: Dimens.gapS),
            PriceChangeLabel(
              change: trend.change,
              since: 'since ${formatDayMonth(previous.date)}',
            ),
          ],
          if (cheapest != null) ...[
            const SizedBox(height: Dimens.gapM),
            Row(
              children: [
                Icon(
                  Icons.storefront_outlined,
                  size: Dimens.iconSizeSmall,
                  color: colors.accentText,
                ),
                const SizedBox(width: Dimens.gapS),
                Expanded(
                  child: Text(
                    'Cheapest lately at $cheapest',
                    style: context.text.body,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _RecordRow extends StatelessWidget {
  const _RecordRow({super.key, required this.record, required this.onDelete});

  final PriceRecord record;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final shop = record.shop.trim();
    final amount = GroceryItem.formatQuantity(record.quantity, record.unit);
    final caption = [
      formatDayMonth(record.date),
      if (amount.isNotEmpty) amount,
      if (record.quantity != 1)
        '${formatZmw(record.unitPrice)} ${record.unitLabel}',
    ].join(' · ');
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        Dimens.gapL,
        Dimens.gapS,
        Dimens.gapXs,
        Dimens.gapS,
      ),
      child: Row(
        children: [
          Expanded(
            child: MergeSemantics(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    shop.isEmpty ? 'Shop not given' : shop,
                    style: context.text.listTitle,
                  ),
                  const SizedBox(height: 2),
                  Text(caption, style: context.text.caption),
                ],
              ),
            ),
          ),
          Text(formatZmw(record.price), style: context.text.listAmount),
          IconButton(
            tooltip: 'Delete this price',
            onPressed: onDelete,
            icon: Icon(
              Icons.delete_outline_rounded,
              size: Dimens.iconSizeSmall,
              color: context.colors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
