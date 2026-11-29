import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../domain/models/grocery.dart';
import '../../../utils/currency.dart';
import '../../core/themes/colors.dart';
import '../../core/themes/dimens.dart';
import '../../core/themes/motion.dart';
import '../../core/themes/theme.dart';
import '../../core/ui/pressable.dart';

/// A round tick: empty while to buy, filled once in the basket. 44px to
/// tap.
class TickButton extends StatelessWidget {
  const TickButton({
    super.key,
    required this.checked,
    required this.label,
    required this.onTap,
  });

  final bool checked;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Semantics(
      container: true,
      button: true,
      checked: checked,
      label: label,
      excludeSemantics: true,
      child: Pressable(
        child: InkResponse(
          onTap: onTap,
          radius: 24,
          child: SizedBox.square(
            dimension: 44,
            child: Center(
              child: AnimatedContainer(
                duration: AppMotion.short,
                curve: AppMotion.enter,
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: checked ? colors.accentStrong : Colors.transparent,
                  border: Border.all(
                    color: checked ? colors.accentStrong : colors.textSecondary,
                    width: 1.8,
                  ),
                ),
                child: AnimatedOpacity(
                  duration: AppMotion.short,
                  opacity: checked ? 1 : 0,
                  child: Icon(
                    Icons.check_rounded,
                    size: 18,
                    color: colors.onAccentStrong,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// An item still to buy: tick, name and amount, the last price paid, and
/// a remove button.
class ToBuyRow extends StatelessWidget {
  const ToBuyRow({
    super.key,
    required this.item,
    required this.lastPrice,
    required this.onTick,
    required this.onRemove,
  });

  final GroceryItem item;
  final PriceRecord? lastPrice;
  final VoidCallback onTick;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final last = lastPrice;
    final details = [
      if (item.quantityLabel.isNotEmpty) item.quantityLabel,
      if (last != null)
        'last ${formatZmw(last.price)}'
            '${last.shop.trim().isEmpty ? '' : ' at ${last.shop.trim()}'}',
    ].join(' · ');
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        Dimens.gapXs,
        Dimens.gapXs,
        Dimens.gapXs,
        Dimens.gapXs,
      ),
      child: Row(
        children: [
          TickButton(
            checked: false,
            label: 'Put ${item.name} in the basket',
            onTap: onTick,
          ),
          const SizedBox(width: Dimens.gapXs),
          Expanded(
            child: _NameAndDetails(name: item.name, details: details),
          ),
          IconButton(
            tooltip: 'Remove ${item.name}',
            onPressed: onRemove,
            icon: Icon(
              Icons.close_rounded,
              size: Dimens.iconSizeSmall,
              color: context.colors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

/// An item in the basket: filled tick (tap to put it back), name and
/// amount, and a box for what it cost.
class BasketRow extends StatelessWidget {
  const BasketRow({
    super.key,
    required this.item,
    required this.lastPrice,
    required this.onUntick,
    required this.onPrice,
  });

  final GroceryItem item;
  final PriceRecord? lastPrice;
  final VoidCallback onUntick;
  final ValueChanged<String> onPrice;

  @override
  Widget build(BuildContext context) {
    final last = lastPrice;
    final details = [
      if (item.quantityLabel.isNotEmpty) item.quantityLabel,
      if (last != null) 'last ${formatZmw(last.price)}',
    ].join(' · ');
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        Dimens.gapXs,
        Dimens.gapXs,
        Dimens.gapL,
        Dimens.gapXs,
      ),
      child: Row(
        children: [
          TickButton(
            checked: true,
            label: 'Put ${item.name} back on the list',
            onTap: onUntick,
          ),
          const SizedBox(width: Dimens.gapXs),
          Expanded(
            child: _NameAndDetails(name: item.name, details: details),
          ),
          const SizedBox(width: Dimens.gapS),
          _PriceBox(item: item, onPrice: onPrice),
        ],
      ),
    );
  }
}

class _NameAndDetails extends StatelessWidget {
  const _NameAndDetails({required this.name, required this.details});

  final String name;
  final String details;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          name,
          style: context.text.listTitle,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        if (details.isNotEmpty) ...[
          const SizedBox(height: 2),
          Text(
            details,
            style: context.text.caption,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ],
    );
  }
}

/// What the line cost, saved when the box loses focus or Done is tapped.
class _PriceBox extends StatefulWidget {
  const _PriceBox({required this.item, required this.onPrice});

  final GroceryItem item;
  final ValueChanged<String> onPrice;

  @override
  State<_PriceBox> createState() => _PriceBoxState();
}

class _PriceBoxState extends State<_PriceBox> {
  late final TextEditingController _controller = TextEditingController(
    text: _text(widget.item.price),
  );
  final _focus = FocusNode();

  static String _text(double? price) => switch (price) {
    null => '',
    final p when p == p.roundToDouble() => p.round().toString(),
    final p => p.toStringAsFixed(2),
  };

  @override
  void initState() {
    super.initState();
    _focus.addListener(() {
      if (!_focus.hasFocus) widget.onPrice(_controller.text);
    });
  }

  @override
  void didUpdateWidget(covariant _PriceBox oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_focus.hasFocus && oldWidget.item.price != widget.item.price) {
      _controller.text = _text(widget.item.price);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 112,
      child: TextField(
        controller: _controller,
        focusNode: _focus,
        textAlign: TextAlign.end,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [
          FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
        ],
        textInputAction: TextInputAction.done,
        onSubmitted: widget.onPrice,
        style: context.text.listAmount,
        decoration: InputDecoration(
          isDense: true,
          hintText: 'Price',
          prefixText: '$currencyCode ',
          prefixStyle: context.text.caption,
        ),
      ),
    );
  }
}
