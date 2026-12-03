import 'package:flutter/material.dart';

import '../../../domain/models/debt.dart';
import '../../../utils/currency.dart';
import '../../../utils/dates.dart';
import '../../core/themes/dimens.dart';
import '../../core/themes/theme.dart';
import '../../core/ui/choice_pill.dart';
import '../../core/ui/labeled_text_field.dart';
import '../../core/ui/primary_button.dart';
import '../view_models/debts_view_model.dart';

/// Opens the sheet to record a repayment towards [standing].
Future<void> showDebtPaymentSheet(
  BuildContext context, {
  required DebtsViewModel viewModel,
  required DebtStanding standing,
}) {
  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    builder: (_) => DebtPaymentSheet(viewModel: viewModel, standing: standing),
  );
}

/// How much was paid (what is left, to start), when, and a note.
class DebtPaymentSheet extends StatefulWidget {
  const DebtPaymentSheet({
    super.key,
    required this.viewModel,
    required this.standing,
  });

  final DebtsViewModel viewModel;
  final DebtStanding standing;

  @override
  State<DebtPaymentSheet> createState() => _DebtPaymentSheetState();
}

class _DebtPaymentSheetState extends State<DebtPaymentSheet> {
  final _formKey = GlobalKey<FormState>();
  late final _amount = TextEditingController(
    text: widget.standing.remaining > 0
        ? formatAmountInput(widget.standing.remaining)
        : '',
  );
  final _note = TextEditingController();
  late DateTime _date = widget.viewModel.now;

  DebtsViewModel get _vm => widget.viewModel;

  @override
  void initState() {
    super.initState();
    _vm.pay.addListener(_onDone);
  }

  @override
  void dispose() {
    _vm.pay.removeListener(_onDone);
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  void _onDone() {
    if (!mounted) return;
    final pay = _vm.pay;
    if (pay.completed || pay.error) {
      final done = pay.completed;
      pay.clearResult();
      final messenger = ScaffoldMessenger.of(context);
      if (done) Navigator.of(context).pop();
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              done
                  ? 'Payment recorded'
                  : "Couldn't record that. Please try again.",
            ),
          ),
        );
    } else {
      setState(() {});
    }
  }

  Future<void> _pickDate() async {
    final now = _vm.now;
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(now.year - 10),
      lastDate: now,
      helpText: 'Paid on',
    );
    if (picked != null) setState(() => _date = picked);
  }

  void _submit() {
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;
    _vm.pay.execute((
      debtId: widget.standing.debt.id,
      amount: _amount.text,
      date: _date,
      note: _note.text,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.standing;
    final iOwe = s.debt.iOwe;
    final date = formatPickerDate(_date, now: _vm.now);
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
                  iOwe
                      ? 'Paid ${s.debt.person}'
                      : 'Money back from ${s.debt.person}',
                  style: context.text.sectionTitle,
                ),
                const SizedBox(height: Dimens.gapXs),
                Text(
                  '${formatZmw(s.remaining)} left of '
                  '${formatZmw(s.debt.amount)}',
                  style: context.text.caption,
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
                  validator: _vm.validateAmount,
                ),
                const SizedBox(height: Dimens.gapL),
                Text('Paid on', style: context.text.fieldLabel),
                const SizedBox(height: Dimens.gapS),
                Align(
                  alignment: Alignment.centerLeft,
                  child: ChoicePill(
                    icon: Icons.calendar_today_outlined,
                    label: date,
                    semanticLabel: 'Paid $date. Change date',
                    onTap: _pickDate,
                  ),
                ),
                const SizedBox(height: Dimens.gapL),
                LabeledTextField(
                  label: 'Note (optional)',
                  controller: _note,
                  hint: 'e.g. Sent by MoMo',
                  prefixIcon: Icons.notes_rounded,
                  textCapitalization: TextCapitalization.sentences,
                  onFieldSubmitted: (_) => _submit(),
                ),
                const SizedBox(height: Dimens.sectionGap + 4),
                PrimaryButton(
                  label: 'Record payment',
                  loading: _vm.pay.running,
                  onPressed: _vm.pay.running ? null : _submit,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
