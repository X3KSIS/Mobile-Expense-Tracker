import 'package:flutter/material.dart';

import '../../../domain/models/transaction_category.dart';
import '../../../domain/models/wish_item.dart';
import '../../../utils/currency.dart';
import '../../../utils/result.dart';
import '../../core/themes/colors.dart';
import '../../core/themes/dimens.dart';
import '../../core/themes/theme.dart';
import '../../core/ui/category_picker.dart';
import '../../core/ui/labeled_text_field.dart';
import '../../core/ui/primary_button.dart';
import '../../core/ui/wallet_tile.dart';
import '../view_models/wishlist_view_model.dart';

/// Opens the sheet that records buying [item].
Future<void> showPurchaseSheet(
  BuildContext context, {
  required WishlistViewModel viewModel,
  required WishItem item,
}) {
  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    builder: (_) => PurchaseSheet(viewModel: viewModel, item: item),
  );
}

/// What was paid, from which wallet (Savings too) and under which
/// category. Saving records the expense and ticks the item off.
class PurchaseSheet extends StatefulWidget {
  const PurchaseSheet({super.key, required this.viewModel, required this.item});

  final WishlistViewModel viewModel;
  final WishItem item;

  @override
  State<PurchaseSheet> createState() => _PurchaseSheetState();
}

class _PurchaseSheetState extends State<PurchaseSheet> {
  final _formKey = GlobalKey<FormState>();
  late final _amount = TextEditingController(
    text: formatAmountInput(widget.item.price),
  );
  late String? _walletId =
      widget.viewModel.savingsId ?? widget.viewModel.wallets.firstOrNull?.id;
  late TransactionCategory? _category = widget.viewModel.defaultCategoryFor(
    widget.item,
  );
  String? _error;

  @override
  void initState() {
    super.initState();
    widget.viewModel.buy.addListener(_onDone);
  }

  @override
  void dispose() {
    widget.viewModel.buy.removeListener(_onDone);
    _amount.dispose();
    super.dispose();
  }

  void _onDone() {
    final buy = widget.viewModel.buy;
    if (!mounted) return;
    switch (buy.result) {
      case Ok():
        buy.clearResult();
        final messenger = ScaffoldMessenger.of(context);
        Navigator.of(context).pop();
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(content: Text('${widget.item.name} recorded as spent')),
          );
      case Error(:final error):
        buy.clearResult();
        setState(
          () => _error =
              WishlistViewModel.unlockMessageFor(error) ??
              'Savings stayed locked, so nothing was recorded.',
        );
      case null:
        setState(() {});
    }
  }

  void _submit() {
    FocusScope.of(context).unfocus();
    final walletId = _walletId;
    final category = _category;
    if (walletId == null || category == null) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _error = null);
    widget.viewModel.buy.execute((
      item: widget.item,
      amount: _amount.text,
      walletId: walletId,
      category: category,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final vm = widget.viewModel;
    final ready = _walletId != null && _category != null;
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
                  'You bought ${widget.item.name}',
                  style: context.text.sectionTitle,
                ),
                const SizedBox(height: Dimens.gapXs),
                Text(
                  "It's recorded as an expense, so it counts in your spending.",
                  style: context.text.caption,
                ),
                const SizedBox(height: Dimens.gapL),
                LabeledTextField(
                  label: 'Paid (ZMW)',
                  controller: _amount,
                  prefixIcon: Icons.payments_outlined,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  validator: vm.validatePrice,
                ),
                const SizedBox(height: Dimens.gapL),
                Text('Paid from', style: context.text.fieldLabel),
                const SizedBox(height: Dimens.gapS),
                WalletPicker(
                  wallets: vm.wallets,
                  selectedId: _walletId,
                  onSelected: (w) => setState(() => _walletId = w.id),
                ),
                const SizedBox(height: Dimens.gapL),
                Text('Category', style: context.text.fieldLabel),
                const SizedBox(height: Dimens.gapS),
                CategoryPicker(
                  categories: vm.categories,
                  selected: _category,
                  onSelected: (c) => setState(() => _category = c),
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
                  label: 'Record purchase',
                  loading: vm.buy.running,
                  onPressed: ready ? _submit : null,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
