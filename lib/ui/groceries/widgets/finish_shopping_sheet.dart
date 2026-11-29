import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../utils/currency.dart';
import '../../core/themes/dimens.dart';
import '../../core/themes/theme.dart';
import '../../core/ui/choice_pill.dart';
import '../../core/ui/labeled_text_field.dart';
import '../../core/ui/primary_button.dart';
import '../../core/ui/wallet_tile.dart';
import '../view_models/grocery_list_view_model.dart';

/// Where the shopping was and how it was paid, then records it as one
/// Groceries expense. The total starts as the prices entered and can be
/// changed to the receipt's.
Future<void> showFinishShoppingSheet(
  BuildContext context, {
  required GroceryListViewModel viewModel,
}) => showModalBottomSheet<void>(
  context: context,
  useRootNavigator: true,
  isScrollControlled: true,
  builder: (_) => _FinishSheet(viewModel: viewModel),
);

class _FinishSheet extends StatefulWidget {
  const _FinishSheet({required this.viewModel});

  final GroceryListViewModel viewModel;

  @override
  State<_FinishSheet> createState() => _FinishSheetState();
}

class _FinishSheetState extends State<_FinishSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _shop = TextEditingController(
    text: widget.viewModel.shops.firstOrNull ?? '',
  );
  late final TextEditingController _total = TextEditingController(
    text: widget.viewModel.basketTotal > 0
        ? _plain(widget.viewModel.basketTotal)
        : '',
  );
  late String? _walletId = widget.viewModel.defaultWalletId;

  static String _plain(double v) =>
      v == v.roundToDouble() ? v.round().toString() : v.toStringAsFixed(2);

  @override
  void initState() {
    super.initState();
    widget.viewModel.finish.addListener(_onFinished);
    _shop.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    widget.viewModel.finish.removeListener(_onFinished);
    _shop.dispose();
    _total.dispose();
    super.dispose();
  }

  void _onFinished() {
    final finish = widget.viewModel.finish;
    if (!mounted || finish.running || finish.result == null) return;
    final messenger = ScaffoldMessenger.of(context);
    final String text;
    if (finish.completed) {
      final trip = widget.viewModel.takeLastTrip();
      text = trip == null
          ? 'Shopping recorded'
          : 'Recorded ${formatZmw(trip.total)}'
                '${trip.shop.isEmpty ? '' : ' at ${trip.shop}'}'
                '${trip.prices == 0 ? '' : '. ${trip.prices} price${trip.prices == 1 ? '' : 's'} saved'}.';
      Navigator.of(context).pop();
    } else {
      text = "Couldn't record the shopping. Please try again.";
    }
    finish.clearResult();
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  void _submit() {
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;
    widget.viewModel.finish.execute((
      shop: _shop.text,
      walletId: _walletId,
      total: _total.text,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final vm = widget.viewModel;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        Dimens.screenPadding,
        Dimens.gapL,
        Dimens.screenPadding,
        MediaQuery.viewInsetsOf(context).bottom + Dimens.screenPadding,
      ),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Finish shopping', style: context.text.sectionTitle),
              const SizedBox(height: 2),
              Text(
                '${vm.inBasket.length} item${vm.inBasket.length == 1 ? '' : 's'} '
                'go down as one Groceries expense.',
                style: context.text.caption,
              ),
              const SizedBox(height: Dimens.sectionGap),
              _ShopField(controller: _shop, shops: vm.shops),
              if (vm.wallets.isNotEmpty) ...[
                const SizedBox(height: Dimens.gapL),
                _WalletChoice(
                  viewModel: vm,
                  selected: _walletId,
                  onSelected: (id) => setState(() => _walletId = id),
                ),
              ],
              const SizedBox(height: Dimens.gapL),
              LabeledTextField(
                label: 'Total paid',
                controller: _total,
                hint: 'From the receipt',
                helper: vm.pricedCount > 0
                    ? 'The prices you entered add up to '
                          '${formatZmw(vm.basketTotal)}.'
                    : null,
                prefixIcon: Icons.receipt_long_outlined,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                ],
                validator: vm.validateTotal,
                onFieldSubmitted: (_) => _submit(),
              ),
              const SizedBox(height: Dimens.sectionGap),
              PrimaryButton(
                label: 'Record shopping',
                loading: vm.finish.running,
                onPressed: _submit,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ShopField extends StatelessWidget {
  const _ShopField({required this.controller, required this.shops});

  final TextEditingController controller;
  final List<String> shops;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LabeledTextField(
          label: 'Shop',
          controller: controller,
          hint: 'e.g. Shoprite',
          prefixIcon: Icons.storefront_outlined,
          textCapitalization: TextCapitalization.words,
          textInputAction: TextInputAction.next,
        ),
        if (shops.isNotEmpty) ...[
          const SizedBox(height: Dimens.gapS),
          Wrap(
            spacing: Dimens.gapS,
            runSpacing: Dimens.gapS,
            children: [
              for (final shop in shops)
                ChoicePill(
                  label: shop,
                  selected:
                      controller.text.trim().toLowerCase() ==
                      shop.toLowerCase(),
                  onTap: () => controller.text = shop,
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _WalletChoice extends StatelessWidget {
  const _WalletChoice({
    required this.viewModel,
    required this.selected,
    required this.onSelected,
  });

  final GroceryListViewModel viewModel;
  final String? selected;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Paid from', style: context.text.label),
        const SizedBox(height: Dimens.gapS),
        Wrap(
          spacing: Dimens.gapS,
          runSpacing: Dimens.gapS,
          children: [
            for (final w in viewModel.wallets)
              ChoicePill(
                label: w.name,
                icon: walletIcon(w.kind),
                selected: w.id == selected,
                onTap: () => onSelected(w.id),
              ),
          ],
        ),
      ],
    );
  }
}
