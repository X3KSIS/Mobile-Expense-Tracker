import 'package:flutter/material.dart';

import '../../../domain/models/grocery.dart';
import '../../core/themes/dimens.dart';
import '../../core/ui/choice_pill.dart';
import '../view_models/grocery_list_view_model.dart';
import 'shopping_list_sheet.dart';

/// The shopping lists side by side: the main one, any the user added
/// (each with what's still to buy) and "New list". Tapping the list
/// already shown opens it for renaming or deleting.
class ListSwitcher extends StatelessWidget {
  const ListSwitcher({super.key, required this.viewModel});

  final GroceryListViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final vm = viewModel;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      child: Row(
        children: [
          _pill(context, id: null, name: ShoppingList.mainName),
          for (final list in vm.lists) ...[
            const SizedBox(width: Dimens.gapS),
            _pill(context, id: list.id, name: list.name, list: list),
          ],
          const SizedBox(width: Dimens.gapS),
          ChoicePill(
            label: 'New list',
            icon: Icons.add_rounded,
            onTap: () => showShoppingListSheet(context, viewModel: vm),
          ),
        ],
      ),
    );
  }

  Widget _pill(
    BuildContext context, {
    required String? id,
    required String name,
    ShoppingList? list,
  }) {
    final vm = viewModel;
    final selected = vm.selectedListId == id;
    final count = vm.toBuyCountOn(id);
    return ChoicePill(
      label: name,
      detail: count > 0 ? '$count' : null,
      selected: selected,
      semanticLabel: [
        name,
        if (count > 0) '$count to buy',
        if (selected && list != null) 'tap to rename or delete',
      ].join(', '),
      onTap: () {
        if (!selected) {
          vm.selectList(id);
        } else if (list != null) {
          showShoppingListSheet(context, viewModel: vm, list: list);
        }
      },
    );
  }
}
