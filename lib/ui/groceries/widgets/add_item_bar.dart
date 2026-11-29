import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/themes/colors.dart';
import '../../core/themes/dimens.dart';
import '../../core/themes/theme.dart';
import '../../core/ui/choice_pill.dart';
import '../../core/ui/expandable_section.dart';
import '../../core/ui/pressable.dart';
import '../view_models/grocery_list_view_model.dart';

/// "Add an item" with an optional amount and unit (shown once something
/// is typed), and items bought before as one-tap suggestions.
class AddItemBar extends StatefulWidget {
  const AddItemBar({super.key, required this.viewModel});

  final GroceryListViewModel viewModel;

  @override
  State<AddItemBar> createState() => _AddItemBarState();
}

class _AddItemBarState extends State<AddItemBar> {
  final _name = TextEditingController();
  final _quantity = TextEditingController();
  final _focus = FocusNode();
  String? _unit;

  @override
  void initState() {
    super.initState();
    _name.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _name.dispose();
    _quantity.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _submit() {
    if (widget.viewModel.validateName(_name.text) != null) return;
    widget.viewModel.add.execute((
      name: _name.text,
      quantity: _quantity.text,
      unit: _unit,
    ));
    _name.clear();
    _quantity.clear();
    setState(() => _unit = null);
    _focus.requestFocus();
  }

  /// Adds a suggestion as it was last bought (same amount and unit).
  void _addSuggestion(String name) {
    final last = widget.viewModel.lastPriceFor(name);
    widget.viewModel.add.execute((
      name: name,
      quantity: last == null ? '' : '${last.quantity}',
      unit: last?.unit,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final typing = _name.text.trim().isNotEmpty;
    final suggestions = widget.viewModel.suggestions(_name.text);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _NameField(
          controller: _name,
          focusNode: _focus,
          canAdd: typing,
          onSubmit: _submit,
        ),
        ExpandableSection(
          expanded: typing,
          child: Padding(
            padding: const EdgeInsets.only(top: Dimens.gapM),
            child: _AmountRow(
              controller: _quantity,
              unit: _unit,
              onUnit: (unit) =>
                  setState(() => _unit = unit == _unit ? null : unit),
              onSubmit: _submit,
            ),
          ),
        ),
        ExpandableSection(
          expanded: suggestions.isNotEmpty,
          child: Padding(
            padding: const EdgeInsets.only(top: Dimens.gapM),
            child: _Suggestions(
              names: suggestions,
              title: typing ? 'Bought before' : 'Buy again',
              onTap: _addSuggestion,
            ),
          ),
        ),
      ],
    );
  }
}

class _NameField extends StatelessWidget {
  const _NameField({
    required this.controller,
    required this.focusNode,
    required this.canAdd,
    required this.onSubmit,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool canAdd;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Row(
      children: [
        Expanded(
          child: TextField(
            controller: controller,
            focusNode: focusNode,
            textCapitalization: TextCapitalization.sentences,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => onSubmit(),
            decoration: const InputDecoration(
              hintText: 'Add an item, e.g. Cooking oil',
              prefixIcon: Icon(Icons.add_shopping_cart_rounded),
            ),
          ),
        ),
        const SizedBox(width: Dimens.gapS),
        Tooltip(
          message: 'Add to the list',
          child: Pressable(
            enabled: canAdd,
            child: Material(
              color: canAdd ? colors.accentStrong : colors.surfaceMuted,
              borderRadius: BorderRadius.circular(Dimens.radiusInput),
              child: InkWell(
                borderRadius: BorderRadius.circular(Dimens.radiusInput),
                onTap: canAdd ? onSubmit : null,
                child: SizedBox.square(
                  dimension: 52,
                  child: Icon(
                    Icons.add_rounded,
                    color: canAdd
                        ? colors.onAccentStrong
                        : colors.textSecondary,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _AmountRow extends StatelessWidget {
  const _AmountRow({
    required this.controller,
    required this.unit,
    required this.onUnit,
    required this.onSubmit,
  });

  final TextEditingController controller;
  final String? unit;
  final ValueChanged<String> onUnit;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        SizedBox(
          width: 84,
          child: TextField(
            controller: controller,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
            ],
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => onSubmit(),
            decoration: const InputDecoration(hintText: 'How many'),
          ),
        ),
        const SizedBox(width: Dimens.gapS),
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final u in GroceryListViewModel.units) ...[
                  ChoicePill(
                    label: u,
                    selected: unit == u,
                    onTap: () => onUnit(u),
                  ),
                  const SizedBox(width: Dimens.gapS),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _Suggestions extends StatelessWidget {
  const _Suggestions({
    required this.names,
    required this.title,
    required this.onTap,
  });

  final List<String> names;
  final String title;
  final ValueChanged<String> onTap;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(title.toUpperCase(), style: context.text.overline),
        const SizedBox(height: Dimens.gapS),
        Wrap(
          spacing: Dimens.gapS,
          runSpacing: Dimens.gapS,
          alignment: WrapAlignment.start,
          children: [
            for (final name in names)
              ChoicePill(
                label: name,
                icon: Icons.add_rounded,
                semanticLabel: 'Add $name',
                onTap: () => onTap(name),
              ),
          ],
        ),
      ],
    );
  }
}
