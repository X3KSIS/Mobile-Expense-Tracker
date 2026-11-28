import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../domain/models/transaction.dart';
import '../../../routing/routes.dart';
import '../../../utils/currency.dart';
import '../../../utils/dates.dart';
import '../../core/themes/colors.dart';
import '../../core/themes/theme.dart';
import '../../core/themes/dimens.dart';
import '../../core/ui/category_picker.dart';
import '../../core/ui/fade_switcher.dart';
import '../../core/ui/expandable_section.dart';
import '../../core/ui/labeled_text_field.dart';
import '../../core/ui/primary_button.dart';
import '../../core/ui/screen_header.dart';
import '../../core/ui/segmented_toggle.dart';
import '../../core/ui/wallet_tile.dart';
import '../../core/ui/skeleton_screens.dart';
import '../view_models/add_transaction_view_model.dart';
import 'amount_input.dart';
import 'bill_link.dart';
import 'date_chips.dart';
import 'message_button.dart';
import 'quick_picks.dart';
import 'message_sheet.dart';

/// Form to record an expense or income, or to edit one.
class AddTransactionScreen extends StatefulWidget {
  const AddTransactionScreen({super.key, required this.viewModel});

  final AddTransactionViewModel viewModel;

  @override
  State<AddTransactionScreen> createState() => _AddTransactionScreenState();
}

class _AddTransactionScreenState extends State<AddTransactionScreen> {
  final _formKey = GlobalKey<FormState>();
  final _amount = TextEditingController();
  final _title = TextEditingController();
  final _note = TextEditingController();

  @override
  void initState() {
    super.initState();
    widget.viewModel.save.addListener(_onSaveChanged);
    widget.viewModel.addListener(_fillInitial);
    _title.addListener(_onTitleChanged);
  }

  void _onTitleChanged() => widget.viewModel.titleChanged(_title.text);

  /// Fills the text fields when the form was opened from a message or to
  /// edit a transaction.
  void _fillInitial() {
    final prefill = widget.viewModel.takeInitialPrefill();
    if (prefill == null) return;
    _amount.text = prefill.amount;
    _title.text = prefill.title;
    _note.text = prefill.note;
  }

  @override
  void didUpdateWidget(covariant AddTransactionScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.viewModel != widget.viewModel) {
      oldWidget.viewModel.save.removeListener(_onSaveChanged);
      widget.viewModel.save.addListener(_onSaveChanged);
    }
  }

  @override
  void dispose() {
    widget.viewModel.save.removeListener(_onSaveChanged);
    widget.viewModel.removeListener(_fillInitial);
    _amount.dispose();
    _title.dispose();
    _note.dispose();
    super.dispose();
  }

  void _onSaveChanged() {
    final save = widget.viewModel.save;
    if (!mounted || save.running || save.result == null) return;
    final messenger = ScaffoldMessenger.of(context);
    if (save.completed) {
      final kind = widget.viewModel.isExpense ? 'Expense' : 'Income';
      final paid = widget.viewModel.paidBill;
      final text = widget.viewModel.isEditing
          ? 'Changes saved'
          : paid != null
          ? '$kind saved. ${paid.name} next due ${formatDayMonth(paid.nextDue)}.'
          : '$kind saved';
      // true tells whoever opened the form that it was saved.
      context.pop(true);
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(text)));
    } else {
      save.clearResult();
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(content: Text("Couldn't save. Please try again.")),
        );
    }
  }

  Future<void> _fillFromMessage() async {
    final viewModel = widget.viewModel;
    final router = GoRouter.of(context);
    final message = await showMessageSheet(
      context,
      read: viewModel.readMessage,
      onOpenWallets: () => router.push(Routes.wallets),
    );
    // The fields filling in is the feedback; a snackbar here would cover
    // the Save button.
    if (message == null || !mounted) return;
    final prefill = viewModel.applyMessage(message);
    _amount.text = prefill.amount;
    _title.text = prefill.title;
    _note.text = prefill.note;
  }

  void _applyQuickPick(QuickPick pick) {
    final filled = widget.viewModel.applyQuickPick(pick);
    _title.text = filled.title;
    final amount = filled.amount;
    if (amount != null) _amount.text = amount;
  }

  void _submit() {
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;
    widget.viewModel.save.execute((
      amount: _amount.text,
      title: _title.text,
      note: _note.text,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = widget.viewModel;
    return Scaffold(
      body: SafeArea(
        child: ListenableBuilder(
          listenable: Listenable.merge([viewModel, viewModel.save]),
          builder: (context, _) => Form(
            key: _formKey,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                Dimens.screenPadding,
                Dimens.gapL,
                Dimens.screenPadding,
                Dimens.screenPadding,
              ),
              children: [
                ScreenHeader(
                  title: viewModel.isEditing
                      ? 'Edit transaction'
                      : 'Add transaction',
                ),
                const SizedBox(height: Dimens.sectionGap),
                SegmentedToggle<TransactionType>(
                  options: const [
                    ToggleOption(
                      value: TransactionType.expense,
                      label: 'Expense',
                    ),
                    ToggleOption(
                      value: TransactionType.income,
                      label: 'Income',
                    ),
                  ],
                  selected: viewModel.type,
                  onChanged: viewModel.selectType,
                ),
                if (!viewModel.isEditing) ...[
                  const SizedBox(height: Dimens.gapM),
                  MessageButton(onTap: _fillFromMessage),
                ],
                const SizedBox(height: Dimens.gapL),
                AmountInput(
                  controller: _amount,
                  validator: viewModel.validateAmount,
                  label: viewModel.isExpense
                      ? 'Amount spent'
                      : 'Amount received',
                ),
                ExpandableSection(
                  expanded:
                      viewModel.offersQuickPicks &&
                      viewModel.quickPicks.isNotEmpty,
                  child: Padding(
                    padding: const EdgeInsets.only(top: Dimens.sectionGap),
                    child: QuickPicks(
                      picks: viewModel.quickPicks,
                      onPicked: _applyQuickPick,
                    ),
                  ),
                ),
                const SizedBox(height: Dimens.sectionGap),
                _CategorySection(viewModel: viewModel),
                if (viewModel.wallets.isNotEmpty) ...[
                  const SizedBox(height: Dimens.sectionGap),
                  _WalletSection(viewModel: viewModel),
                ],
                FadeSwitcher(
                  child: viewModel.pendingFee == null
                      ? const SizedBox(
                          key: ValueKey('no-fee'),
                          width: double.infinity,
                        )
                      : Padding(
                          key: const ValueKey('fee'),
                          padding: const EdgeInsets.only(top: Dimens.gapL),
                          child: _FeeNotice(viewModel: viewModel),
                        ),
                ),
                const SizedBox(height: Dimens.sectionGap),
                _DetailsSection(
                  viewModel: viewModel,
                  title: _title,
                  note: _note,
                ),
                const SizedBox(height: Dimens.sectionGap + 10),
                PrimaryButton(
                  label: viewModel.isEditing
                      ? 'Save changes'
                      : viewModel.isExpense
                      ? 'Save expense'
                      : 'Save income',
                  loading: viewModel.save.running,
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

class _CategorySection extends StatelessWidget {
  const _CategorySection({required this.viewModel});

  final AddTransactionViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Category', style: textTheme.titleMedium),
        const SizedBox(height: Dimens.gapM),
        FadeSwitcher(child: _categoryBody(textTheme)),
      ],
    );
  }

  Widget _categoryBody(TextTheme textTheme) {
    if (viewModel.loadCategories.running && viewModel.categories.isEmpty) {
      return const CategoryGridSkeleton(key: ValueKey('loading'));
    }
    if (viewModel.categories.isEmpty) {
      return Row(
        key: const ValueKey('error'),
        children: [
          Expanded(
            child: Text(
              "Couldn't load categories.",
              style: textTheme.bodySmall,
            ),
          ),
          TextButton(
            onPressed: viewModel.loadCategories.execute,
            child: const Text('Try again'),
          ),
        ],
      );
    }
    return CategoryPicker(
      key: ValueKey(viewModel.type),
      categories: viewModel.categories,
      selected: viewModel.selectedCategory,
      onSelected: viewModel.selectCategory,
    );
  }
}

/// "Paid from" or "Received into", with a chip per wallet.
class _WalletSection extends StatelessWidget {
  const _WalletSection({required this.viewModel});

  final AddTransactionViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          viewModel.isExpense ? 'Paid from' : 'Received into',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: Dimens.gapM),
        WalletPicker(
          wallets: viewModel.wallets,
          selectedId: viewModel.selectedWalletId,
          onSelected: viewModel.selectWallet,
        ),
      ],
    );
  }
}

/// A charge read from a message, saved as its own expense, with a way to
/// leave it out.
class _FeeNotice extends StatelessWidget {
  const _FeeNotice({required this.viewModel});

  final AddTransactionViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      padding: const EdgeInsets.only(left: Dimens.gapL),
      decoration: BoxDecoration(
        color: colors.surfaceMuted,
        borderRadius: BorderRadius.circular(Dimens.radiusTile),
      ),
      child: Row(
        children: [
          Icon(
            Icons.receipt_outlined,
            size: Dimens.iconSizeSmall,
            color: colors.textSecondary,
          ),
          const SizedBox(width: Dimens.gapS),
          Expanded(
            child: Text(
              'Also saves a ${formatZmw(viewModel.pendingFee!)} charge under '
              'Fees & charges',
              style: context.text.caption.copyWith(color: colors.textPrimary),
            ),
          ),
          IconButton(
            tooltip: "Don't save the charge",
            onPressed: viewModel.dropPendingFee,
            icon: Icon(
              Icons.close_rounded,
              size: Dimens.iconSizeSmall,
              color: colors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailsSection extends StatelessWidget {
  const _DetailsSection({
    required this.viewModel,
    required this.title,
    required this.note,
  });

  final AddTransactionViewModel viewModel;
  final TextEditingController title;
  final TextEditingController note;

  Widget _billLink() {
    final bill = viewModel.billMatch;
    if (bill == null) {
      return const SizedBox(key: ValueKey('no-bill'), width: double.infinity);
    }
    return Padding(
      key: ValueKey(bill.id),
      padding: const EdgeInsets.only(top: Dimens.gapM),
      child: BillLink(
        bill: bill,
        pays: viewModel.paysBill,
        onChanged: viewModel.setPaysBill,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LabeledTextField(
          label: 'Title (optional)',
          controller: title,
          hint: viewModel.isExpense ? 'e.g. Shoprite' : 'e.g. Salary',
          prefixIcon: Icons.edit_note_rounded,
          textCapitalization: TextCapitalization.sentences,
          textInputAction: TextInputAction.next,
        ),
        FadeSwitcher(child: _billLink()),
        const SizedBox(height: Dimens.gapL),
        DateChips(
          date: viewModel.date,
          daysAgo: viewModel.daysAgo,
          firstDate: viewModel.firstDate,
          lastDate: viewModel.lastDate,
          onDaysAgo: viewModel.selectDaysAgo,
          onPicked: viewModel.selectDate,
        ),
        const SizedBox(height: Dimens.gapL),
        LabeledTextField(
          label: 'Note (optional)',
          controller: note,
          hint: 'Anything to remember about this',
          textCapitalization: TextCapitalization.sentences,
          maxLines: 3,
        ),
      ],
    );
  }
}
