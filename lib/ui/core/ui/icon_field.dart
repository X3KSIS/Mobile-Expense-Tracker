import 'package:flutter/material.dart';

import '../themes/colors.dart';
import '../themes/dimens.dart';
import '../themes/motion.dart';
import '../themes/theme.dart';
import 'category_icon.dart';
import 'category_tile.dart';
import 'expandable_section.dart';
import 'icon_picker.dart';

/// A form field for an icon: the chosen icon with a Change button that
/// unfolds every icon to pick from, so a sheet stays short until needed.
class IconField extends StatefulWidget {
  const IconField({
    super.key,
    required this.selected,
    required this.onSelected,
    this.label = 'Icon',
    this.initiallyOpen = false,
  });

  final String selected;
  final ValueChanged<String> onSelected;
  final String label;

  /// Start with the icons showing, e.g. when the user is creating
  /// something new and has not picked yet.
  final bool initiallyOpen;

  @override
  State<IconField> createState() => _IconFieldState();
}

class _IconFieldState extends State<IconField> {
  late bool _open = widget.initiallyOpen;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            CategoryTile(icon: widget.selected, emphasized: true),
            const SizedBox(width: Dimens.gapM),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(widget.label, style: context.text.fieldLabel),
                  Text(
                    _capitalised(CategoryIcons.labelOf(widget.selected)),
                    style: context.text.caption,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            TextButton.icon(
              onPressed: () => setState(() => _open = !_open),
              style: TextButton.styleFrom(
                foregroundColor: colors.accentText,
                minimumSize: const Size(
                  Dimens.minTouchTarget,
                  Dimens.minTouchTarget,
                ),
              ),
              icon: AnimatedRotation(
                turns: _open ? 0.5 : 0,
                duration: AppMotion.expand,
                curve: AppMotion.expandCurve,
                child: const Icon(
                  Icons.expand_more_rounded,
                  size: Dimens.iconSizeSmall,
                ),
              ),
              label: Text(_open ? 'Done' : 'Change'),
            ),
          ],
        ),
        ExpandableSection(
          expanded: _open,
          child: IconPicker(
            selected: widget.selected,
            onSelected: widget.onSelected,
          ),
        ),
      ],
    );
  }

  static String _capitalised(String text) =>
      text.isEmpty ? text : text[0].toUpperCase() + text.substring(1);
}
