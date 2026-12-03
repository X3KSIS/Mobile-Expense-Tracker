import 'package:flutter/material.dart';

import '../../../domain/models/grocery.dart';
import '../../../utils/result.dart';
import '../../core/themes/colors.dart';
import '../../core/themes/dimens.dart';
import '../../core/themes/theme.dart';
import '../../core/ui/labeled_text_field.dart';
import '../../core/ui/primary_button.dart';
import '../view_models/grocery_list_view_model.dart';

/// Opens the new list sheet, or the rename sheet for [list].
Future<void> showShoppingListSheet(
  BuildContext context, {
  required GroceryListViewModel viewModel,
  ShoppingList? list,
}) {
  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    builder: (_) => ShoppingListSheet(viewModel: viewModel, list: list),
  );
}

/// Names a new shopping list, or renames or deletes one.
class ShoppingListSheet extends StatefulWidget {
  const ShoppingListSheet({super.key, required this.viewModel, this.list});

  final GroceryListViewModel viewModel;
  final ShoppingList? list;

  @override
  State<ShoppingListSheet> createState() => _ShoppingListSheetState();
}

class _ShoppingListSheetState extends State<ShoppingListSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name = TextEditingController(
    text: widget.list?.name ?? '',
  );
  String? _error;

  bool get _isEditing => widget.list != null;

  @override
  void initState() {
    super.initState();
    widget.viewModel.saveList.addListener(_onDone);
    widget.viewModel.deleteList.addListener(_onDone);
  }

  @override
  void dispose() {
    widget.viewModel.saveList.removeListener(_onDone);
    widget.viewModel.deleteList.removeListener(_onDone);
    _name.dispose();
    super.dispose();
  }

  void _onDone() {
    final vm = widget.viewModel;
    if (!mounted) return;
    final failed = [
      vm.saveList.result,
      vm.deleteList.result,
    ].whereType<Error>();
    if (failed.isNotEmpty) {
      setState(
        () => _error = GroceryListViewModel.listMessageFor(failed.first.error),
      );
      vm.saveList.clearResult();
      vm.deleteList.clearResult();
      return;
    }
    if (vm.saveList.completed || vm.deleteList.completed) {
      final message = vm.deleteList.completed
          ? 'List deleted'
          : (_isEditing ? 'List renamed' : 'List added');
      vm.saveList.clearResult();
      vm.deleteList.clearResult();
      final messenger = ScaffoldMessenger.of(context);
      Navigator.of(context).pop();
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(message)));
    } else {
      setState(() {});
    }
  }

  void _submit() {
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _error = null);
    widget.viewModel.saveList.execute((list: widget.list, name: _name.text));
  }

  Future<void> _confirmDelete() async {
    final list = widget.list!;
    final count = widget.viewModel.toBuyCountOn(list.id);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Delete ${list.name}?'),
        content: Text(
          count == 0
              ? 'The list goes. Prices you recorded stay in the price '
                    'tracker.'
              : 'The list and the $count '
                    '${count == 1 ? 'item' : 'items'} on it go. Prices you '
                    'recorded stay in the price tracker.',
        ),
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
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed ?? false) widget.viewModel.deleteList.execute(list.id);
  }

  @override
  Widget build(BuildContext context) {
    final vm = widget.viewModel;
    final busy = vm.saveList.running || vm.deleteList.running;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            Dimens.screenPadding,
            0,
            Dimens.screenPadding,
            Dimens.screenPadding,
          ),
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  _isEditing ? 'Rename list' : 'New list',
                  style: context.text.sectionTitle,
                ),
                const SizedBox(height: Dimens.gapXs),
                Text(
                  'Keep separate lists for different trips, e.g. the monthly '
                  'shop and a weekly top-up.',
                  style: context.text.caption,
                ),
                const SizedBox(height: Dimens.gapL),
                LabeledTextField(
                  label: 'Name',
                  controller: _name,
                  hint: 'e.g. Monthly shop',
                  prefixIcon: Icons.edit_outlined,
                  textCapitalization: TextCapitalization.sentences,
                  validator: vm.validateListName,
                  onChanged: (_) => setState(() => _error = null),
                  onFieldSubmitted: (_) => _submit(),
                ),
                if (_error case final error?) ...[
                  const SizedBox(height: Dimens.gapM),
                  Text(
                    error,
                    style: context.text.caption.copyWith(
                      color: context.colors.error,
                    ),
                  ),
                ],
                const SizedBox(height: Dimens.sectionGap + 4),
                PrimaryButton(
                  label: _isEditing ? 'Save list' : 'Add list',
                  loading: vm.saveList.running,
                  onPressed: busy ? null : _submit,
                ),
                if (_isEditing) ...[
                  const SizedBox(height: Dimens.gapM),
                  TextButton(
                    onPressed: busy ? null : _confirmDelete,
                    child: const Text('Delete list'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
