import 'package:flutter/material.dart';

import '../../core/themes/colors.dart';
import '../../core/themes/dimens.dart';
import '../../core/themes/theme.dart';

/// "Carry over what's left": when on, money left at payday (or what went
/// over) moves into the next pay cycle's limit.
class RolloverSwitch extends StatelessWidget {
  const RolloverSwitch({
    super.key,
    required this.value,
    required this.onChanged,
  });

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
              Icon(
                Icons.redo_rounded,
                size: Dimens.iconSizeSmall,
                color: colors.accentText,
              ),
              const SizedBox(width: Dimens.gapM),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      "Carry over what's left",
                      style: context.text.listTitle,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      value
                          ? 'Money left at payday adds to the next limit; '
                                'going over takes from it'
                          : 'The limit starts fresh every payday',
                      style: context.text.caption,
                    ),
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
