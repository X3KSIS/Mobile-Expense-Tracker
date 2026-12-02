import 'package:flutter/material.dart';

import '../../core/themes/colors.dart';
import '../../core/themes/dimens.dart';
import '../../core/themes/theme.dart';
import '../../core/ui/category_tile.dart';
import '../../core/ui/labeled_text_field.dart';
import '../../core/ui/primary_button.dart';

/// White card with an icon, a title and a message, above [children].
class _GateCard extends StatelessWidget {
  const _GateCard({
    required this.icon,
    required this.title,
    required this.message,
    required this.children,
  });

  final IconData icon;
  final String title;
  final String message;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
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
          Align(
            alignment: Alignment.centerLeft,
            child: IconTile(icon: icon, size: Dimens.emptyStateTileSize),
          ),
          const SizedBox(height: Dimens.gapL),
          Text(title, style: context.text.sectionTitle),
          const SizedBox(height: Dimens.gapS),
          Text(
            message,
            style: context.text.body.copyWith(color: colors.textSecondary),
          ),
          const SizedBox(height: Dimens.sectionGap),
          ...children,
        ],
      ),
    );
  }
}

/// Error text under a gate card's button, or nothing.
class _GateError extends StatelessWidget {
  const _GateError({required this.message});

  final String? message;

  @override
  Widget build(BuildContext context) {
    final text = message;
    if (text == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: Dimens.gapM),
      child: Text(
        text,
        style: context.text.caption.copyWith(color: context.colors.error),
        textAlign: TextAlign.center,
      ),
    );
  }
}

/// Shown until the user sets up savings: what it is, an opening balance
/// and the button that checks the phone's lock and creates it.
class SavingsSetupCard extends StatefulWidget {
  const SavingsSetupCard({
    super.key,
    required this.loading,
    required this.error,
    required this.validateOpening,
    required this.onSetUp,
  });

  final bool loading;
  final String? error;
  final FormFieldValidator<String> validateOpening;
  final ValueChanged<String> onSetUp;

  @override
  State<SavingsSetupCard> createState() => _SavingsSetupCardState();
}

class _SavingsSetupCardState extends State<SavingsSetupCard> {
  final _formKey = GlobalKey<FormState>();
  final _opening = TextEditingController();

  @override
  void dispose() {
    _opening.dispose();
    super.dispose();
  }

  void _submit() {
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;
    widget.onSetUp(_opening.text);
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: _GateCard(
        icon: Icons.savings_outlined,
        title: 'A locked place for savings',
        message:
            'Money you put here is kept out of your wallet totals and safe '
            'to spend, and only opens with your fingerprint or phone PIN. '
            'Your wishlist shows how close it gets you.',
        children: [
          LabeledTextField(
            label: 'Already saved (ZMW, optional)',
            controller: _opening,
            hint: 'e.g. 2,000',
            prefixIcon: Icons.savings_outlined,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            validator: widget.validateOpening,
            onFieldSubmitted: (_) => _submit(),
          ),
          const SizedBox(height: Dimens.sectionGap),
          PrimaryButton(
            label: 'Set up savings',
            loading: widget.loading,
            onPressed: _submit,
          ),
          _GateError(message: widget.error),
        ],
      ),
    );
  }
}

/// Shown while savings is locked: one button to unlock.
class SavingsLockedCard extends StatelessWidget {
  const SavingsLockedCard({
    super.key,
    required this.loading,
    required this.error,
    required this.onUnlock,
  });

  final bool loading;
  final String? error;
  final VoidCallback onUnlock;

  @override
  Widget build(BuildContext context) {
    return _GateCard(
      icon: Icons.lock_outline_rounded,
      title: 'Savings is locked',
      message: 'Use your fingerprint or phone PIN to see what you have saved.',
      children: [
        PrimaryButton(label: 'Unlock', loading: loading, onPressed: onUnlock),
        _GateError(message: error),
      ],
    );
  }
}
