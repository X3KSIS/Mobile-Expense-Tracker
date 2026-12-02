import 'package:flutter/material.dart';

import '../../../domain/models/wish_item.dart';
import '../../../utils/currency.dart';
import '../../core/themes/colors.dart';
import '../../core/themes/dimens.dart';
import '../../core/themes/theme.dart';
import '../../core/ui/icon_field.dart';
import '../../core/ui/labeled_text_field.dart';
import '../../core/ui/primary_button.dart';
import '../view_models/wishlist_view_model.dart';
import 'purchase_sheet.dart';

/// Opens the sheet to add a wishlist item (when [item] is null) or edit
/// one.
Future<void> showWishItemSheet(
  BuildContext context, {
  required WishlistViewModel viewModel,
  WishItem? item,
}) {
  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    builder: (_) => WishItemSheet(viewModel: viewModel, item: item),
  );
}

/// Name, price, icon and a note. Editing also offers "I bought it" and
/// Delete.
class WishItemSheet extends StatefulWidget {
  const WishItemSheet({super.key, required this.viewModel, this.item});

  final WishlistViewModel viewModel;
  final WishItem? item;

  @override
  State<WishItemSheet> createState() => _WishItemSheetState();
}

class _WishItemSheetState extends State<WishItemSheet> {
  final _formKey = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.item?.name ?? '');
  late final _price = TextEditingController(
    text: widget.item == null ? '' : formatWhole(widget.item!.price),
  );
  late final _note = TextEditingController(text: widget.item?.note ?? '');
  late String _icon = widget.item?.icon ?? 'wish';

  bool get _isEditing => widget.item != null;

  @override
  void initState() {
    super.initState();
    widget.viewModel.save.addListener(_onDone);
    widget.viewModel.delete.addListener(_onDone);
  }

  @override
  void dispose() {
    widget.viewModel.save.removeListener(_onDone);
    widget.viewModel.delete.removeListener(_onDone);
    _name.dispose();
    _price.dispose();
    _note.dispose();
    super.dispose();
  }

  void _onDone() {
    final vm = widget.viewModel;
    if (!mounted) return;
    if (vm.save.completed || vm.delete.completed) {
      final message = vm.delete.completed
          ? 'Taken off your wishlist'
          : (_isEditing ? 'Saved' : 'Added to your wishlist');
      vm.save.clearResult();
      vm.delete.clearResult();
      _close(message);
    } else {
      setState(() {});
    }
  }

  void _close(String message) {
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pop();
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  void _submit() {
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;
    widget.viewModel.save.execute((
      item: widget.item,
      name: _name.text,
      price: _price.text,
      icon: _icon,
      note: _note.text,
    ));
  }

  Future<void> _bought() async {
    final item = widget.item!;
    final navigator = Navigator.of(context);
    navigator.pop();
    await showPurchaseSheet(
      navigator.context,
      viewModel: widget.viewModel,
      item: item,
    );
  }

  Future<void> _confirmDelete() async {
    final item = widget.item!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Remove ${item.name}?'),
        content: const Text('It comes off your wishlist.'),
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
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirmed ?? false) widget.viewModel.delete.execute(item.id);
  }

  @override
  Widget build(BuildContext context) {
    final vm = widget.viewModel;
    final busy = vm.save.running || vm.delete.running;
    final bought = widget.item?.isBought ?? false;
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
                  _isEditing ? 'Edit wish' : 'Add to your wishlist',
                  style: context.text.sectionTitle,
                ),
                const SizedBox(height: Dimens.gapL),
                LabeledTextField(
                  label: 'What is it?',
                  controller: _name,
                  hint: 'e.g. New phone',
                  prefixIcon: Icons.edit_outlined,
                  textCapitalization: TextCapitalization.sentences,
                  validator: vm.validateName,
                ),
                const SizedBox(height: Dimens.gapL),
                LabeledTextField(
                  label: 'Price (ZMW)',
                  controller: _price,
                  hint: 'e.g. 4,500',
                  prefixIcon: Icons.payments_outlined,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  validator: vm.validatePrice,
                ),
                const SizedBox(height: Dimens.gapL),
                LabeledTextField(
                  label: 'Note (optional)',
                  controller: _note,
                  hint: 'e.g. Which shop or model',
                  prefixIcon: Icons.notes_rounded,
                  onFieldSubmitted: (_) => _submit(),
                ),
                const SizedBox(height: Dimens.gapL),
                IconField(
                  selected: _icon,
                  onSelected: (key) => setState(() => _icon = key),
                ),
                const SizedBox(height: Dimens.sectionGap + 4),
                PrimaryButton(
                  label: _isEditing ? 'Save' : 'Add to wishlist',
                  loading: vm.save.running,
                  onPressed: busy ? null : _submit,
                ),
                if (_isEditing && !bought) ...[
                  const SizedBox(height: Dimens.gapM),
                  OutlinedButton.icon(
                    onPressed: busy ? null : _bought,
                    icon: const Icon(Icons.check_rounded),
                    label: const Text('I bought it'),
                  ),
                ],
                if (_isEditing) ...[
                  const SizedBox(height: Dimens.gapS),
                  TextButton(
                    onPressed: busy ? null : _confirmDelete,
                    child: const Text('Remove from wishlist'),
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
