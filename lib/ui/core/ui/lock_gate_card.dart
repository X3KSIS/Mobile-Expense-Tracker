import 'package:flutter/material.dart';

import '../themes/colors.dart';
import '../themes/dimens.dart';
import '../themes/theme.dart';
import 'category_tile.dart';
import 'primary_button.dart';

/// White card shown over private pages until the fingerprint or screen
/// lock opens them: a lock icon, a title, a message and Unlock.
class LockGateCard extends StatelessWidget {
  const LockGateCard({
    super.key,
    required this.title,
    required this.message,
    required this.loading,
    required this.error,
    required this.onUnlock,
  });

  final String title;
  final String message;
  final bool loading;

  /// Why unlocking failed, or null.
  final String? error;
  final VoidCallback onUnlock;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final error = this.error;
    return Container(
      padding: const EdgeInsets.all(Dimens.cardPadding),
      decoration: BoxDecoration(
        color: colors.surface,
        borderRadius: BorderRadius.circular(Dimens.radiusCard),
        border: Border.all(color: colors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Align(
            alignment: Alignment.centerLeft,
            child: IconTile(
              icon: Icons.lock_outline_rounded,
              size: Dimens.emptyStateTileSize,
            ),
          ),
          const SizedBox(height: Dimens.gapL),
          Text(title, style: context.text.sectionTitle),
          const SizedBox(height: Dimens.gapS),
          Text(
            message,
            style: context.text.body.copyWith(color: colors.textSecondary),
          ),
          const SizedBox(height: Dimens.sectionGap),
          PrimaryButton(label: 'Unlock', loading: loading, onPressed: onUnlock),
          if (error != null)
            Padding(
              padding: const EdgeInsets.only(top: Dimens.gapM),
              child: Text(
                error,
                style: context.text.caption.copyWith(color: colors.error),
                textAlign: TextAlign.center,
              ),
            ),
        ],
      ),
    );
  }
}
