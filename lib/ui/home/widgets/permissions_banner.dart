import 'package:flutter/material.dart';

import '../../core/themes/colors.dart';
import '../../core/themes/dimens.dart';
import '../../core/themes/theme.dart';
import '../../core/ui/pressable.dart';
import '../../core/ui/status_badge.dart';

/// "Allow 2 phone permissions", opening Phone permissions. Shows until
/// everything is allowed.
class PermissionsBanner extends StatelessWidget {
  const PermissionsBanner({
    super.key,
    required this.count,
    required this.onOpen,
  });

  final int count;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final radius = BorderRadius.circular(Dimens.radiusTile);
    final label = 'Allow $count phone permission${count == 1 ? '' : 's'}';
    return Semantics(
      button: true,
      label: '$label. Open phone permissions',
      excludeSemantics: true,
      child: Pressable(
        child: Material(
          color: colors.warningSoft,
          borderRadius: radius,
          child: InkWell(
            onTap: onOpen,
            borderRadius: radius,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: Dimens.gapL,
                vertical: Dimens.gapM,
              ),
              child: Row(
                children: [
                  const StatusMark(tone: StatusTone.warning, size: 18),
                  const SizedBox(width: Dimens.gapM),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          label,
                          style: context.text.listTitle.copyWith(
                            color: colors.warning,
                          ),
                        ),
                        Text(
                          'So payment messages and reminders work',
                          style: context.text.caption.copyWith(
                            color: colors.warning,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    'Allow',
                    style: context.text.button.copyWith(color: colors.warning),
                  ),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: Dimens.iconSize,
                    color: colors.warning,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
