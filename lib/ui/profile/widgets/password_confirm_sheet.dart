import 'package:flutter/material.dart';

import '../../../utils/command.dart';
import '../../../utils/validators.dart';
import '../../core/themes/colors.dart';
import '../../core/themes/dimens.dart';
import '../../core/themes/theme.dart';
import '../../core/ui/form_error_slot.dart';
import '../../core/ui/labeled_text_field.dart';
import '../../core/ui/primary_button.dart';

/// Opens a sheet that asks for the password before something that can't
/// be undone. Resolves to true once [command] has completed with it.
Future<bool> showPasswordConfirmSheet(
  BuildContext context, {
  required String title,
  required String message,
  required String actionLabel,
  required Command1<void, String> command,
  required String? Function() errorMessage,
}) async {
  command.clearResult();
  final done = await showModalBottomSheet<bool>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    builder: (_) => PasswordConfirmSheet(
      title: title,
      message: message,
      actionLabel: actionLabel,
      command: command,
      errorMessage: errorMessage,
    ),
  );
  return done ?? false;
}

/// What will be lost, the password, and a danger button that runs
/// [command] with the password. Closes itself when the command completes.
class PasswordConfirmSheet extends StatefulWidget {
  const PasswordConfirmSheet({
    super.key,
    required this.title,
    required this.message,
    required this.actionLabel,
    required this.command,
    required this.errorMessage,
  });

  final String title;
  final String message;
  final String actionLabel;
  final Command1<void, String> command;
  final String? Function() errorMessage;

  @override
  State<PasswordConfirmSheet> createState() => _PasswordConfirmSheetState();
}

class _PasswordConfirmSheetState extends State<PasswordConfirmSheet> {
  final _formKey = GlobalKey<FormState>();
  final _password = TextEditingController();

  @override
  void initState() {
    super.initState();
    widget.command.addListener(_onCommandChanged);
  }

  @override
  void dispose() {
    widget.command.removeListener(_onCommandChanged);
    _password.dispose();
    super.dispose();
  }

  void _onCommandChanged() {
    if (mounted && widget.command.completed) Navigator.of(context).pop(true);
  }

  void _submit() {
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;
    widget.command.execute(_password.text);
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            Dimens.screenPadding,
            0,
            Dimens.screenPadding,
            Dimens.screenPadding,
          ),
          child: ListenableBuilder(
            listenable: widget.command,
            builder: (context, _) => Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(widget.title, style: context.text.sectionTitle),
                const SizedBox(height: Dimens.gapXs),
                Text(
                  widget.message,
                  style: context.text.body.copyWith(
                    color: context.colors.textSecondary,
                  ),
                ),
                const SizedBox(height: Dimens.gapL),
                FormErrorSlot(message: widget.errorMessage()),
                Form(
                  key: _formKey,
                  child: PasswordTextField(
                    controller: _password,
                    label: 'Your password',
                    textInputAction: TextInputAction.done,
                    validator: Validators.existingPassword,
                    onChanged: (_) => widget.command.clearResult(),
                    onFieldSubmitted: (_) => _submit(),
                  ),
                ),
                const SizedBox(height: Dimens.sectionGap),
                PrimaryButton(
                  label: widget.actionLabel,
                  danger: true,
                  loading: widget.command.running,
                  onPressed: _submit,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
