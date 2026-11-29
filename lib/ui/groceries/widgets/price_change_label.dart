import 'package:flutter/material.dart';

import '../../core/themes/colors.dart';
import '../../core/themes/dimens.dart';
import '../../core/themes/theme.dart';

/// "↑ 12%" when a price went up (coral, it costs more), "↓ 5%" when it
/// came down (green), "Same price" when it didn't move, or nothing
/// without an earlier price. The arrow and words carry it, not colour
/// alone.
class PriceChangeLabel extends StatelessWidget {
  const PriceChangeLabel({super.key, required this.change, this.since});

  /// As a fraction (0.12 is 12% more), or null.
  final double? change;

  /// e.g. "since 1 Nov", added for screen readers and when given.
  final String? since;

  @override
  Widget build(BuildContext context) {
    final change = this.change;
    if (change == null) return const SizedBox.shrink();
    final colors = context.colors;
    final percent = (change.abs() * 100).round();
    final suffix = since == null ? '' : ' $since';
    if (percent == 0) {
      return Text('Same price$suffix', style: context.text.caption);
    }
    final up = change > 0;
    final color = up ? colors.accentText : colors.success;
    return Semantics(
      label: '${up ? 'Up' : 'Down'} $percent%$suffix',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            up ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded,
            size: Dimens.iconSizeSmall - 4,
            color: color,
          ),
          const SizedBox(width: 2),
          Text(
            '$percent%$suffix',
            style: context.text.caption.copyWith(
              color: color,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
