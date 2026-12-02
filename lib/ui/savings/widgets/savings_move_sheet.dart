import 'package:flutter/material.dart';

import '../../core/themes/dimens.dart';
import '../../core/themes/theme.dart';
import '../../core/ui/labeled_text_field.dart';
import '../../core/ui/primary_button.dart';
import '../../core/ui/wallet_tile.dart';
import '../view_models/savings_view_model.dart';

/// Opens the sheet to put money into savings ([into]) or take it out.
Future<void> showSavingsMoveSheet(
  BuildContext context, {
  required SavingsViewModel viewModel,
  required bool into,
}) {
  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    builder: (_) => SavingsMoveSheet(viewModel: viewModel, into: into),
  );
}

/// Which wallet the money comes from (or goes to), the amount and a note.
class SavingsMoveSheet extends StatefulWidget {
  const SavingsMoveSheet({
    super.key,
    required this.viewModel,
    required this.into,
  });

  final SavingsViewModel viewModel;
  final bool into;

  @override
  State<SavingsMoveSheet> createState() => _SavingsMoveSheetState();
}

class _SavingsMoveSheetState extends State<SavingsMoveSheet> {
  final _formKey = GlobalKey<FormState>();
  final _amount = TextEditingController();
  final _note = TextEditingController();
  late String? _walletId = widget.viewModel.wallets.firstOrNull?.id;

  @override
  void initState() {
    super.initState();
    widget.viewModel.move.addListener(_onSaved);
  }

  @override
  void dispose() {
    widget.viewModel.move.removeListener(_onSaved);
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  void _onSaved() {
    final move = widget.viewModel.move;
    if (!mounted) return;
    if (move.completed) {
      move.clearResult();
      final messenger = ScaffoldMessenger.of(context);
      Navigator.of(context).pop();
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              widget.into ? 'Added to savings' : 'Taken out of savings',
            ),
          ),
        );
    } else {
      setState(() {});
    }
  }

  void _submit() {
    FocusScope.of(context).unfocus();
    final walletId = _walletId;
    if (walletId == null) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;
    widget.viewModel.move.execute((
      into: widget.into,
      walletId: walletId,
      amount: _amount.text,
      note: _note.text,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final vm = widget.viewModel;
    final into = widget.into;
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
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  into ? 'Add to savings' : 'Take out of savings',
                  style: context.text.sectionTitle,
                ),
                const SizedBox(height: Dimens.gapL),
                Text(into ? 'From' : 'To', style: context.text.fieldLabel),
                const SizedBox(height: Dimens.gapS),
                WalletPicker(
                  wallets: vm.wallets,
                  selectedId: _walletId,
                  onSelected: (w) => setState(() => _walletId = w.id),
                ),
                const SizedBox(height: Dimens.gapL),
                LabeledTextField(
                  label: 'Amount (ZMW)',
                  controller: _amount,
                  hint: 'e.g. 500',
                  prefixIcon: Icons.payments_outlined,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  validator: vm.validateAmount,
                ),
                const SizedBox(height: Dimens.gapL),
                LabeledTextField(
                  label: 'Note (optional)',
                  controller: _note,
                  hint: into
                      ? 'e.g. Put aside from salary'
                      : 'e.g. School fees',
                  prefixIcon: Icons.notes_rounded,
                  onFieldSubmitted: (_) => _submit(),
                ),
                const SizedBox(height: Dimens.sectionGap + 4),
                PrimaryButton(
                  label: into ? 'Add to savings' : 'Take out',
                  loading: vm.move.running,
                  onPressed: _walletId == null ? null : _submit,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
