import 'package:flutter/material.dart';

import '../../core/themes/colors.dart';
import '../../core/themes/dimens.dart';
import '../../core/themes/theme.dart';

/// A budget option on a muted tile: an icon, a title, a line saying what
/// the current choice means, and a switch. Tapping anywhere toggles it.
class OptionSwitch extends StatelessWidget {
  const OptionSwitch({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final String title;

  /// What the current [value] means.
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return MergeSemantics(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onChanged(!value),
        child: Container(
          padding: const EdgeInsets.fromLTRB(
            Dimens.gapL,
            Dimens.gapS,
            Dimens.gapS,
            Dimens.gapS,
          ),
          decoration: BoxDecoration(
            color: colors.surfaceMuted,
            borderRadius: BorderRadius.circular(Dimens.radiusTile),
          ),
          child: Row(
            children: [
              Icon(icon, size: Dimens.iconSizeSmall, color: colors.accentText),
              const SizedBox(width: Dimens.gapM),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: context.text.listTitle),
                    const SizedBox(height: 2),
                    Text(subtitle, style: context.text.caption),
                  ],
                ),
              ),
              Switch(value: value, onChanged: onChanged),
            ],
          ),
        ),
      ),
    );
  }
}
