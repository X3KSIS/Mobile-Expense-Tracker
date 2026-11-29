import 'package:flutter/material.dart';

import '../../core/themes/colors.dart';
import '../../core/themes/dimens.dart';
import '../../core/themes/theme.dart';
import '../../core/ui/category_tile.dart';
import '../../core/ui/pressable.dart';

/// Where the receipt photo comes from.
enum ReceiptSource { camera, gallery }

/// Asks whether to take a photo of the receipt or pick one already on the
/// phone. Resolves to null when dismissed.
Future<ReceiptSource?> showReceiptSourceSheet(BuildContext context) {
  return showModalBottomSheet<ReceiptSource>(
    context: context,
    useRootNavigator: true,
    builder: (_) => const ReceiptSourceSheet(),
  );
}

class ReceiptSourceSheet extends StatelessWidget {
  const ReceiptSourceSheet({super.key});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          Dimens.screenPadding,
          0,
          Dimens.screenPadding,
          Dimens.screenPadding,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Scan a receipt', style: context.text.sectionTitle),
            const SizedBox(height: Dimens.gapXs),
            Text(
              'The total, shop and date are read on your phone. The photo '
              "isn't kept.",
              style: context.text.caption,
            ),
            const SizedBox(height: Dimens.gapL),
            const _Option(
              source: ReceiptSource.camera,
              icon: Icons.photo_camera_outlined,
              title: 'Take a photo',
              subtitle: 'Lay the receipt flat in good light',
            ),
            const SizedBox(height: Dimens.gapS),
            const _Option(
              source: ReceiptSource.gallery,
              icon: Icons.photo_library_outlined,
              title: 'Choose a photo',
              subtitle: 'A receipt or invoice already on your phone',
            ),
          ],
        ),
      ),
    );
  }
}

class _Option extends StatelessWidget {
  const _Option({
    required this.source,
    required this.icon,
    required this.title,
    required this.subtitle,
  });

  final ReceiptSource source;
  final IconData icon;
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final radius = BorderRadius.circular(Dimens.radiusTile);
    return Semantics(
      button: true,
      label: title,
      hint: subtitle,
      excludeSemantics: true,
      child: Pressable(
        child: Material(
          color: colors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: radius,
            side: BorderSide(color: colors.border),
          ),
          child: InkWell(
            onTap: () => Navigator.of(context).pop(source),
            borderRadius: radius,
            child: Padding(
              padding: const EdgeInsets.all(Dimens.gapM),
              child: Row(
                children: [
                  IconTile(icon: icon),
                  const SizedBox(width: Dimens.gapM),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title, style: context.text.listTitle),
                        Text(subtitle, style: context.text.caption),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.chevron_right_rounded,
                    color: colors.textSecondary,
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
