import 'package:flutter/material.dart';

import '../../core/themes/colors.dart';
import '../../core/themes/dimens.dart';
import '../../core/themes/theme.dart';
import '../../core/ui/fade_switcher.dart';
import '../../core/ui/pressable.dart';

/// A soft coral button offering a quicker way to fill the form (pasting
/// an SMS, scanning a receipt). While [busy] it shows [busyLabel] and
/// can't be tapped.
class FillButton extends StatelessWidget {
  const FillButton({
    super.key,
    required this.icon,
    required this.label,
    required this.semanticLabel,
    required this.onTap,
    this.busy = false,
    this.busyLabel,
  });

  final IconData icon;
  final String label;
  final String semanticLabel;
  final VoidCallback onTap;
  final bool busy;
  final String? busyLabel;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final radius = BorderRadius.circular(Dimens.radiusTile);
    final shown = busy ? (busyLabel ?? label) : label;
    return Semantics(
      button: true,
      enabled: !busy,
      label: busy ? shown : semanticLabel,
      excludeSemantics: true,
      child: Pressable(
        child: Material(
          color: colors.accentSoft,
          borderRadius: radius,
          child: InkWell(
            onTap: busy ? null : onTap,
            borderRadius: radius,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: Dimens.minTouchTarget + 4,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: Dimens.gapM,
                  vertical: Dimens.gapS,
                ),
                child: Row(
                  children: [
                    Icon(icon, size: Dimens.iconSize, color: colors.accentText),
                    const SizedBox(width: Dimens.gapS),
                    Expanded(
                      child: FadeSwitcher(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          shown,
                          key: ValueKey(shown),
                          style: context.text.button.copyWith(
                            color: colors.accentText,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
