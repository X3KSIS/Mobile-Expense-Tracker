import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../routing/routes.dart';
import '../../../utils/currency.dart';
import '../../core/themes/colors.dart';
import '../../core/themes/dimens.dart';
import '../../core/themes/theme.dart';
import '../../core/ui/empty_state.dart';
import '../../core/ui/expandable_section.dart';
import '../../core/ui/fade_switcher.dart';
import '../../core/ui/header_icon_button.dart';
import '../../core/ui/list_card.dart';
import '../../core/ui/primary_button.dart';
import '../../core/ui/screen_header.dart';
import '../../core/ui/skeleton.dart';
import '../view_models/grocery_list_view_model.dart';
import 'add_item_bar.dart';
import 'finish_shopping_sheet.dart';
import 'grocery_rows.dart';
import 'list_switcher.dart';
import 'shopping_list_sheet.dart';

/// The shopping lists: pick a list, add what's needed, tick items off at
/// the shop with what they cost, then Finish shopping to record the trip.
class GroceryListScreen extends StatelessWidget {
  const GroceryListScreen({super.key, required this.viewModel});

  final GroceryListViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListenableBuilder(
          listenable: Listenable.merge([viewModel, viewModel.load]),
          builder: (context, _) => Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(
                    Dimens.screenPadding,
                    Dimens.gapL,
                    Dimens.screenPadding,
                    Dimens.screenPadding,
                  ),
                  children: [
                    ScreenHeader(
                      title: 'Shopping list',
                      trailing: HeaderIconButton(
                        icon: Icons.query_stats_rounded,
                        tooltip: 'Price tracker',
                        onPressed: () => context.push(Routes.prices),
                      ),
                    ),
                    const SizedBox(height: Dimens.gapL),
                    ListSwitcher(viewModel: viewModel),
                    _EditListAction(viewModel: viewModel),
                    const SizedBox(height: Dimens.sectionGap),
                    AddItemBar(viewModel: viewModel),
                    const SizedBox(height: Dimens.sectionGap),
                    FadeSwitcher(child: _body(context)),
                  ],
                ),
              ),
              ExpandableSection(
                expanded: viewModel.inBasket.isNotEmpty,
                child: _FinishBar(viewModel: viewModel),
              ),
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
        child: SkeletonListCard(rows: 4),
      );
    }
    if (vm.hasError) {
      return EmptyState(
        key: const ValueKey('error'),
        icon: Icons.cloud_off_outlined,
        title: "Couldn't load your list",
        message: 'Please try again.',
        actionLabel: 'Try again',
        onAction: vm.load.execute,
      );
    }
    if (vm.isEmpty) {
      return EmptyState(
        key: ValueKey('empty-${vm.selectedListId}'),
        icon: Icons.shopping_cart_outlined,
        title: '${vm.selectedName} is empty',
        message:
            'Add what you need. At the shop, tick items off and enter what '
            'they cost: the prices build your price tracker.',
      );
    }
    return Column(
      key: ValueKey('content-${vm.selectedListId}'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (vm.toBuy.isNotEmpty) ...[
          _Heading(title: 'To buy', count: vm.toBuy.length),
          ListCard(
            children: [
              for (final item in vm.toBuy)
                ToBuyRow(
                  key: ValueKey(item.id),
                  item: item,
                  lastPrice: vm.lastPriceFor(item.name),
                  onTick: () => vm.toggle(item),
                  onRemove: () => vm.remove(item),
                ),
            ],
          ),
        ],
        if (vm.inBasket.isNotEmpty) ...[
          if (vm.toBuy.isNotEmpty) const SizedBox(height: Dimens.sectionGap),
          _Heading(
            title: 'In the basket',
            count: vm.inBasket.length,
            caption: 'Enter what each cost to track its price',
          ),
          ListCard(
            children: [
              for (final item in vm.inBasket)
                BasketRow(
                  key: ValueKey(item.id),
                  item: item,
                  lastPrice: vm.lastPriceFor(item.name),
                  onUntick: () => vm.toggle(item),
                  onPrice: (text) => vm.setPrice(item, text),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

/// "Rename or delete" under the lists, for a list the user added.
class _EditListAction extends StatelessWidget {
  const _EditListAction({required this.viewModel});

  final GroceryListViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final list = viewModel.selectedList;
    return ExpandableSection(
      expanded: list != null,
      child: Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          onPressed: list == null
              ? null
              : () => showShoppingListSheet(
                  context,
                  viewModel: viewModel,
                  list: list,
                ),
          icon: const Icon(Icons.edit_outlined, size: Dimens.iconSizeSmall),
          label: const Text('Rename or delete this list'),
        ),
      ),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading({required this.title, required this.count, this.caption});

  final String title;
  final int count;
  final String? caption;

  @override
  Widget build(BuildContext context) {
    final caption = this.caption;
    return Padding(
      padding: const EdgeInsets.only(left: Dimens.gapXs, bottom: Dimens.gapS),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text(
              '${title.toUpperCase()} · $count',
              style: context.text.overline,
            ),
          ),
          if (caption != null) ...[
            const SizedBox(height: 2),
            Text(caption, style: context.text.caption),
          ],
        ],
      ),
    );
  }
}

/// What's in the basket and its total, with Finish shopping.
class _FinishBar extends StatelessWidget {
  const _FinishBar({required this.viewModel});

  final GroceryListViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final count = viewModel.inBasket.length;
    final total = viewModel.basketTotal;
    return Container(
      padding: const EdgeInsets.fromLTRB(
        Dimens.screenPadding,
        Dimens.gapM,
        Dimens.screenPadding,
        Dimens.gapL,
      ),
      decoration: BoxDecoration(
        color: colors.surface,
        border: Border(top: BorderSide(color: colors.border)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            liveRegion: true,
            child: Text(
              '$count in the basket'
              '${total > 0 ? ' · ${formatZmw(total)} so far' : ''}',
              style: context.text.label,
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: Dimens.gapS),
          PrimaryButton(
            label: 'Finish shopping',
            onPressed: () =>
                showFinishShoppingSheet(context, viewModel: viewModel),
          ),
        ],
      ),
    );
  }
}
