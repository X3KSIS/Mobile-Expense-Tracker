import 'package:flutter/material.dart';

import '../themes/dimens.dart';
import '../themes/theme.dart';
import 'category_icon.dart';
import 'category_tile.dart';
import 'pressable.dart';

/// Every icon in [CategoryIcons], in titled groups. The selected icon
/// turns solid coral.
class IconPicker extends StatelessWidget {
  const IconPicker({
    super.key,
    required this.selected,
    required this.onSelected,
  });

  final String selected;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final group in CategoryIcons.groups) ...[
          Padding(
            padding: const EdgeInsets.only(
              top: Dimens.gapM,
              bottom: Dimens.gapS,
            ),
            child: Text(
              group.title.toUpperCase(),
              style: context.text.overline,
            ),
          ),
          Wrap(
            spacing: Dimens.gapS,
            runSpacing: Dimens.gapS,
            children: [
              for (final key in group.keys)
                _IconChoice(
                  iconKey: key,
                  selected: key == selected,
                  onTap: () => onSelected(key),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _IconChoice extends StatelessWidget {
  const _IconChoice({
    required this.iconKey,
    required this.selected,
    required this.onTap,
  });

  final String iconKey;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: CategoryIcons.labelOf(iconKey),
      excludeSemantics: true,
      child: Pressable(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: IconTile(
            icon: CategoryIcons.resolve(iconKey),
            emphasized: selected,
          ),
        ),
      ),
    );
  }
}
