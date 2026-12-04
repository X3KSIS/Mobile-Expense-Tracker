import 'package:flutter/material.dart';

import '../../../domain/models/budget.dart';
import '../../../domain/models/transaction_category.dart';
import '../../../utils/currency.dart';
import '../../../utils/result.dart';
import '../../core/themes/colors.dart';
import '../../core/themes/dimens.dart';
import '../../core/themes/theme.dart';
import '../../core/ui/category_picker.dart';
import '../../core/ui/expandable_section.dart';
import '../../core/ui/icon_field.dart';
import '../../core/ui/labeled_text_field.dart';
import '../../core/ui/primary_button.dart';
import '../view_models/budgets_view_model.dart';
import 'option_switch.dart';

/// Opens the add (when [budget] is null) or edit budget sheet.
Future<void> showBudgetSheet(
  BuildContext context, {
  required BudgetsViewModel viewModel,
  Budget? budget,
  TransactionCategory? category,
  double? limit,
}) {
  return showModalBottomSheet<void>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    builder: (_) => BudgetSheet(
      viewModel: viewModel,
      budget: budget,
      initialCategory: category,
      initialLimit: limit,
    ),
  );
}

/// Name, icon and monthly limit of a budget. A new budget can start from
/// a category without one, or take any name. Editing can also delete the
/// budget, once nothing was spent against it this cycle.
class BudgetSheet extends StatefulWidget {
  const BudgetSheet({
    super.key,
    required this.viewModel,
    this.budget,
    this.initialCategory,
    this.initialLimit,
  });

  final BudgetsViewModel viewModel;
  final Budget? budget;

  /// For a new budget: the category picked first, e.g. from a suggestion.
  final TransactionCategory? initialCategory;

  /// For a new budget: the limit filled in, e.g. a suggested one.
  final double? initialLimit;

  @override
  State<BudgetSheet> createState() => _BudgetSheetState();
}

class _BudgetSheetState extends State<BudgetSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name = TextEditingController(
    text: widget.budget?.categoryName ?? widget.initialCategory?.name ?? '',
  );
  late final TextEditingController _limit = TextEditingController(
    text: switch ((widget.budget, widget.initialLimit)) {
      (final budget?, _) => formatWhole(budget.limit),
      (null, final limit?) => formatWhole(limit),
      _ => '',
    },
  );
  late bool _rollover = widget.budget?.rollsOver ?? false;
  late bool _fixed = widget.budget?.fixed ?? false;
  late String _icon =
      widget.budget?.categoryIcon ?? widget.initialCategory?.icon ?? 'other';
  late final List<TransactionCategory> _categories =
      widget.viewModel.availableCategories;
  String? _error;

  bool get _isEditing => widget.budget != null;

  @override
  void initState() {
    super.initState();
    widget.viewModel.save.addListener(_onDone);
    widget.viewModel.delete.addListener(_onDone);
  }

  @override
  void dispose() {
    widget.viewModel.save.removeListener(_onDone);
    widget.viewModel.delete.removeListener(_onDone);
    _name.dispose();
    _limit.dispose();
    super.dispose();
  }

  void _onDone() {
    final vm = widget.viewModel;
    if (!mounted) return;
    final failed = [vm.save.result, vm.delete.result].whereType<Error>();
    if (failed.isNotEmpty) {
      setState(() => _error = BudgetsViewModel.messageFor(failed.first.error));
      vm.save.clearResult();
      vm.delete.clearResult();
      return;
    }
    if (vm.save.completed || vm.delete.completed) {
      final message = vm.delete.completed
          ? 'Budget deleted'
          : (_isEditing ? 'Budget updated' : 'Budget added');
      vm.save.clearResult();
      vm.delete.clearResult();
      final messenger = ScaffoldMessenger.of(context);
      Navigator.of(context).pop();
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(message)));
    } else {
      setState(() {});
    }
  }

  void _pickCategory(TransactionCategory category) => setState(() {
    _name.text = category.name;
    _icon = category.icon;
    _error = null;
  });

  void _submit() {
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _error = null);
    widget.viewModel.save.execute((
      budget: widget.budget,
      name: _name.text,
      icon: _icon,
      limit: _limit.text,
      rollover: _rollover && !_fixed,
      fixed: _fixed,
    ));
  }

  Future<void> _confirmDelete() async {
    final budget = widget.budget!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete budget?'),
        content: Text(
          'Your ${budget.categoryName} transactions stay; only the limit is '
          'removed.',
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
    if (confirmed ?? false) widget.viewModel.delete.execute(budget.id);
  }

  @override
  Widget build(BuildContext context) {
    final vm = widget.viewModel;
    final busy = vm.save.running || vm.delete.running;
    final picked = vm.categoryNamed(_name.text);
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
                  _isEditing ? 'Edit budget' : 'New budget',
                  style: context.text.sectionTitle,
                ),
                const SizedBox(height: Dimens.gapL),
                if (!_isEditing && _categories.isNotEmpty) ...[
                  Text('Start from a category', style: context.text.fieldLabel),
                  const SizedBox(height: Dimens.gapXs),
                  Text(
                    'Or type your own name below.',
                    style: context.text.caption,
                  ),
                  const SizedBox(height: Dimens.gapM),
                  CategoryPicker(
                    categories: _categories,
                    selected: _categories.contains(picked) ? picked : null,
                    onSelected: _pickCategory,
                  ),
                  const SizedBox(height: Dimens.gapL),
                ],
                LabeledTextField(
                  label: 'Name',
                  controller: _name,
                  hint: 'e.g. Pocket money',
                  prefixIcon: Icons.edit_outlined,
                  textCapitalization: TextCapitalization.sentences,
                  validator: vm.validateName,
                  onChanged: (_) => setState(() => _error = null),
                ),
                const SizedBox(height: Dimens.gapL),
                LabeledTextField(
                  label: _fixed
                      ? 'Amount each pay cycle (ZMW)'
                      : 'Limit per pay cycle (ZMW)',
                  controller: _limit,
                  hint: 'e.g. 1,500',
                  prefixIcon: Icons.payments_outlined,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  validator: vm.validateLimit,
                  onFieldSubmitted: (_) => _submit(),
                ),
                const SizedBox(height: Dimens.gapM),
                OptionSwitch(
                  icon: Icons.event_available_outlined,
                  title: 'Paid in one go',
                  subtitle: _fixed
                      ? 'Like rent or Netflix: shows as paid or not paid, '
                            'never per day'
                      : 'Spent bit by bit through the cycle',
                  value: _fixed,
                  onChanged: (on) => setState(() => _fixed = on),
                ),
                // A fixed cost is paid in full each cycle: nothing to carry.
                ExpandableSection(
                  expanded: !_fixed,
                  child: Padding(
                    padding: const EdgeInsets.only(top: Dimens.gapM),
                    child: OptionSwitch(
                      icon: Icons.redo_rounded,
                      title: "Carry over what's left",
                      subtitle: _rollover
                          ? 'Money left at payday adds to the next limit; '
                                'going over takes from it'
                          : 'The limit starts fresh every payday',
                      value: _rollover,
                      onChanged: (on) => setState(() => _rollover = on),
                    ),
                  ),
                ),
                const SizedBox(height: Dimens.gapL),
                IconField(
                  selected: _icon,
                  onSelected: (key) => setState(() => _icon = key),
                ),
                if (_error case final error?) ...[
                  const SizedBox(height: Dimens.gapM),
                  Text(
                    error,
                    style: context.text.caption.copyWith(
                      color: context.colors.error,
                    ),
                  ),
                ],
                const SizedBox(height: Dimens.sectionGap + 4),
                PrimaryButton(
                  label: _isEditing ? 'Save budget' : 'Add budget',
                  loading: vm.save.running,
                  onPressed: busy ? null : _submit,
                ),
                if (_isEditing)
                  _DeleteAction(
                    viewModel: vm,
                    budget: widget.budget!,
                    busy: busy,
                    onDelete: _confirmDelete,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Delete, or why it can't be deleted yet.
class _DeleteAction extends StatelessWidget {
  const _DeleteAction({
    required this.viewModel,
    required this.budget,
    required this.busy,
    required this.onDelete,
  });

  final BudgetsViewModel viewModel;
  final Budget budget;
  final bool busy;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final progress = viewModel.progressOf(budget.id);
    final allowed = progress == null || viewModel.canDelete(progress);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: Dimens.gapM),
        TextButton(
          onPressed: busy || !allowed ? null : onDelete,
          child: const Text('Delete budget'),
        ),
        if (!allowed)
          Text(
            '${formatZmw(progress.spent)} was spent on it this cycle, so it '
            "can't be deleted until a new cycle starts with nothing spent.",
            style: context.text.caption,
            textAlign: TextAlign.center,
          ),
      ],
    );
  }
}
