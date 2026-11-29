import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../../routing/routes.dart';
import '../../../utils/validators.dart';
import '../../core/themes/dimens.dart';
import '../../core/ui/centered_scroll_body.dart';
import '../../core/ui/form_error_slot.dart';
import '../../core/ui/labeled_text_field.dart';
import '../../core/ui/primary_button.dart';
import '../view_models/auth_error_message.dart';
import '../view_models/reset_password_view_model.dart';
import '../view_models/verify_email_view_model.dart';
import 'auth_header.dart';
import 'auth_switch_prompt.dart';

/// Enter the code from the reset email and a new password. Success signs
/// in, and the router moves to Home.
class ResetPasswordScreen extends StatefulWidget {
  const ResetPasswordScreen({super.key, required this.viewModel});

  final ResetPasswordViewModel viewModel;

  @override
  State<ResetPasswordScreen> createState() => _ResetPasswordScreenState();
}

class _ResetPasswordScreenState extends State<ResetPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _code = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();

  @override
  void initState() {
    super.initState();
    widget.viewModel.resend.addListener(_onResendChanged);
  }

  @override
  void dispose() {
    widget.viewModel.resend.removeListener(_onResendChanged);
    _code.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  void _onResendChanged() {
    final command = widget.viewModel.resend;
    if (!mounted || command.running || command.result == null) return;
    final message = command.completed
        ? 'New code sent to ${widget.viewModel.email}.'
        : commandErrorMessage(command) ?? "Couldn't send a new code.";
    command.clearResult();
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  void _submit() {
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;
    widget.viewModel.reset.execute((
      code: _code.text.trim(),
      password: _password.text,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = widget.viewModel;
    return Scaffold(
      body: SafeArea(
        child: ListenableBuilder(
          listenable: Listenable.merge([
            viewModel,
            viewModel.reset,
            viewModel.resend,
          ]),
          builder: (context, _) {
            final busy = viewModel.reset.running;
            return CenteredScrollBody(
              padding: const EdgeInsets.all(Dimens.screenPadding),
              children: [
                AuthHeader(
                  title: 'Reset your password',
                  subtitle:
                      'If ${viewModel.email} has an account, we emailed it a '
                      'code. Enter it below with a new password.',
                ),
                const SizedBox(height: Dimens.sectionGap + 10),
                FormErrorSlot(message: viewModel.errorMessage),
                _ResetForm(
                  formKey: _formKey,
                  code: _code,
                  password: _password,
                  confirm: _confirm,
                  onChanged: (_) => viewModel.clearError(),
                  onSubmit: _submit,
                ),
                const SizedBox(height: Dimens.sectionGap + 6),
                PrimaryButton(
                  label: 'Set new password',
                  loading: busy,
                  onPressed: _submit,
                ),
                const SizedBox(height: Dimens.gapM),
                Center(
                  child: TextButton(
                    onPressed: viewModel.canResend && !busy
                        ? viewModel.resend.execute
                        : null,
                    child: Text(
                      viewModel.secondsUntilResend > 0
                          ? 'Send a new code in '
                                '${viewModel.secondsUntilResend}s'
                          : 'Send a new code',
                    ),
                  ),
                ),
                const SizedBox(height: Dimens.gapS),
                AuthSwitchPrompt(
                  question: 'Remembered it?',
                  actionLabel: 'Sign in',
                  onPressed: busy ? null : () => context.go(Routes.login),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _ResetForm extends StatelessWidget {
  const _ResetForm({
    required this.formKey,
    required this.code,
    required this.password,
    required this.confirm,
    required this.onChanged,
    required this.onSubmit,
  });

  final GlobalKey<FormState> formKey;
  final TextEditingController code;
  final TextEditingController password;
  final TextEditingController confirm;
  final ValueChanged<String> onChanged;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    return Form(
      key: formKey,
      child: AutofillGroup(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            LabeledTextField(
              label: 'Code',
              controller: code,
              hint: 'The code from the email',
              prefixIcon: Icons.pin_outlined,
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.oneTimeCode],
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(10),
              ],
              validator: VerifyEmailViewModel.validateCode,
              onChanged: onChanged,
            ),
            const SizedBox(height: Dimens.gapL),
            PasswordTextField(
              controller: password,
              label: 'New password',
              hint: 'At least 8 characters',
              helper: 'Use 8 or more characters with a letter and a number.',
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.newPassword],
              validator: Validators.newPassword,
              onChanged: onChanged,
            ),
            const SizedBox(height: Dimens.gapL),
            PasswordTextField(
              controller: confirm,
              label: 'Confirm new password',
              hint: 'Type it again',
              textInputAction: TextInputAction.done,
              autofillHints: const [AutofillHints.newPassword],
              validator: (value) =>
                  Validators.confirmPassword(value, password.text),
              onChanged: onChanged,
              onFieldSubmitted: (_) => onSubmit(),
            ),
          ],
        ),
      ),
    );
  }
}
