import 'package:flutter/material.dart';

import '../../../domain/models/debt.dart';
import '../../../utils/currency.dart';
import '../../../utils/dates.dart';
import '../../core/themes/colors.dart';
import '../../core/themes/dimens.dart';
import '../../core/themes/theme.dart';
import '../../core/ui/choice_pill.dart';
import '../../core/ui/labeled_text_field.dart';
import '../../core/ui/primary_button.dart';
import '../../core/ui/segmented_toggle.dart';
import '../view_models/debts_view_model.dart';

/// Opens the sheet to add a debt (when [debt] is null) or edit one.
Future<void> showDebtSheet(
  BuildContext context, {
  required DebtsViewModel viewModel,
  Debt? debt,
}) {
  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    builder: (_) => DebtSheet(viewModel: viewModel, debt: debt),
  );
}

/// Which way, who, how much, when, when it is due, and a note. Editing
/// also offers Delete.
class DebtSheet extends StatefulWidget {
  const DebtSheet({super.key, required this.viewModel, this.debt});

  final DebtsViewModel viewModel;
  final Debt? debt;

  @override
  State<DebtSheet> createState() => _DebtSheetState();
}

class _DebtSheetState extends State<DebtSheet> {
  final _formKey = GlobalKey<FormState>();
  late final _person = TextEditingController(text: widget.debt?.person ?? '');
  late final _amount = TextEditingController(
    text: widget.debt == null ? '' : formatAmountInput(widget.debt!.amount),
  );
  late final _note = TextEditingController(text: widget.debt?.note ?? '');
  late DebtDirection _direction = widget.debt?.direction ?? DebtDirection.iOwe;
  late DateTime _startedAt = widget.debt?.startedAt ?? widget.viewModel.now;
  late DateTime? _dueDate = widget.debt?.dueDate;

  bool get _isEditing => widget.debt != null;

  DebtsViewModel get _vm => widget.viewModel;

  @override
  void initState() {
    super.initState();
    _vm.save.addListener(_onDone);
    _vm.delete.addListener(_onDone);
  }

  @override
  void dispose() {
    _vm.save.removeListener(_onDone);
    _vm.delete.removeListener(_onDone);
    _person.dispose();
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  void _onDone() {
    if (!mounted) return;
    final save = _vm.save;
    final delete = _vm.delete;
    if (save.completed || delete.completed || save.error || delete.error) {
      final String message;
      if (save.error || delete.error) {
        message = "Couldn't save that. Please try again.";
      } else if (delete.completed) {
        message = 'Debt deleted';
      } else {
        message = _isEditing ? 'Debt updated' : 'Debt added';
      }
      final close = save.completed || delete.completed;
      save.clearResult();
      delete.clearResult();
      final messenger = ScaffoldMessenger.of(context);
      if (close) Navigator.of(context).pop();
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(message)));
    } else {
      setState(() {});
    }
  }

  Future<void> _pickStarted() async {
    final now = _vm.now;
    final picked = await showDatePicker(
      context: context,
      initialDate: _startedAt,
      firstDate: DateTime(now.year - 10),
      lastDate: now,
      helpText: _direction == DebtDirection.iOwe ? 'Borrowed on' : 'Lent on',
    );
    if (picked != null) setState(() => _startedAt = picked);
  }

  Future<void> _pickDue() async {
    final now = _vm.now;
    final picked = await showDatePicker(
      context: context,
      initialDate: _dueDate ?? now.add(const Duration(days: 30)),
      firstDate: DateTime(now.year - 10),
      lastDate: DateTime(now.year + 10),
      helpText: 'Pay back by',
    );
    if (picked != null) setState(() => _dueDate = picked);
  }

  void _submit() {
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;
    _vm.save.execute((
      debt: widget.debt,
      direction: _direction,
      person: _person.text,
      amount: _amount.text,
      startedAt: _startedAt,
      dueDate: _dueDate,
      note: _note.text,
    ));
  }

  Future<void> _confirmDelete() async {
    final debt = widget.debt!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Delete the debt with ${debt.person}?'),
        content: const Text(
          'It goes, with every repayment recorded on it. To keep it for '
          'the record, mark it settled instead.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            style: TextButton.styleFrom(
              foregroundColor: context.colors.textPrimary,
            ),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed ?? false) _vm.delete.execute(debt.id);
  }

  @override
  Widget build(BuildContext context) {
    final busy = _vm.save.running || _vm.delete.running;
    final iOwe = _direction == DebtDirection.iOwe;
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
                  _isEditing ? 'Edit debt' : 'Add a debt',
                  style: context.text.sectionTitle,
                ),
                const SizedBox(height: Dimens.gapL),
                SegmentedToggle<DebtDirection>(
                  options: const [
                    ToggleOption(value: DebtDirection.iOwe, label: 'I owe'),
                    ToggleOption(
                      value: DebtDirection.owedToMe,
                      label: 'Owed to me',
                    ),
                  ],
                  selected: _direction,
                  onChanged: (d) => setState(() => _direction = d),
                ),
                const SizedBox(height: Dimens.gapL),
                LabeledTextField(
                  label: iOwe ? 'Who do you owe?' : 'Who owes you?',
                  controller: _person,
                  hint: 'e.g. Chanda, or Salary advance',
                  prefixIcon: Icons.person_outline_rounded,
                  textCapitalization: TextCapitalization.words,
                  validator: _vm.validatePerson,
                ),
                const SizedBox(height: Dimens.gapL),
                LabeledTextField(
                  label: iOwe ? 'Amount borrowed (ZMW)' : 'Amount lent (ZMW)',
                  controller: _amount,
                  hint: 'e.g. 1,500',
                  prefixIcon: Icons.payments_outlined,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  validator: _vm.validateAmount,
                ),
                const SizedBox(height: Dimens.gapL),
                ..._dates(context, iOwe: iOwe),
                const SizedBox(height: Dimens.gapL),
                LabeledTextField(
                  label: 'Note (optional)',
                  controller: _note,
                  hint: 'e.g. For school fees, 10% interest',
                  prefixIcon: Icons.notes_rounded,
                  textCapitalization: TextCapitalization.sentences,
                  onFieldSubmitted: (_) => _submit(),
                ),
                const SizedBox(height: Dimens.sectionGap + 4),
                PrimaryButton(
                  label: _isEditing ? 'Save' : 'Add debt',
                  loading: _vm.save.running,
                  onPressed: busy ? null : _submit,
                ),
                if (_isEditing) ...[
                  const SizedBox(height: Dimens.gapM),
                  TextButton(
                    onPressed: busy ? null : _confirmDelete,
                    child: const Text('Delete debt'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _dates(BuildContext context, {required bool iOwe}) {
    final now = _vm.now;
    final started = formatPickerDate(_startedAt, now: now);
    final due = _dueDate;
    return [
      Text(iOwe ? 'Borrowed on' : 'Lent on', style: context.text.fieldLabel),
      const SizedBox(height: Dimens.gapS),
      Align(
        alignment: Alignment.centerLeft,
        child: ChoicePill(
          icon: Icons.calendar_today_outlined,
          label: started,
          semanticLabel: '${iOwe ? 'Borrowed' : 'Lent'} $started. Change date',
          onTap: _pickStarted,
        ),
      ),
      const SizedBox(height: Dimens.gapL),
      Text('Pay back by (optional)', style: context.text.fieldLabel),
      const SizedBox(height: Dimens.gapS),
      Wrap(
        spacing: Dimens.gapS,
        runSpacing: Dimens.gapS,
        children: [
          ChoicePill(
            icon: Icons.event_outlined,
            label: due == null ? 'Add a date' : formatPickerDate(due, now: now),
            selected: due != null,
            semanticLabel: due == null
                ? 'Add a pay back date'
                : 'Pay back by ${formatPickerDate(due, now: now)}. Change date',
            onTap: _pickDue,
          ),
          if (due != null)
            ChoicePill(
              icon: Icons.close_rounded,
              label: 'No date',
              semanticLabel: 'Remove the pay back date',
              onTap: () => setState(() => _dueDate = null),
            ),
        ],
      ),
    ];
  }
}
