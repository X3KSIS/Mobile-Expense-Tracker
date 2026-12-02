import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../domain/models/transaction.dart';
import '../../../routing/routes.dart';
import '../../../utils/currency.dart';
import '../../../utils/dates.dart';
import '../../../utils/result.dart';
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
import 'fill_button.dart';
import 'quick_picks.dart';
import 'message_sheet.dart';
import 'receipt_source_sheet.dart';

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

  /// Takes or picks a photo of a receipt, reads it, and fills the fields
  /// that were found.
  Future<void> _scanReceipt() async {
    final source = await showReceiptSourceSheet(context);
    if (source == null || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    void tell(String text) => messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));

    final XFile? file;
    try {
      // Large enough for small print, small enough to read quickly.
      file = await ImagePicker().pickImage(
        source: source == ReceiptSource.camera
            ? ImageSource.camera
            : ImageSource.gallery,
        maxWidth: 2000,
        maxHeight: 2000,
        imageQuality: 90,
      );
    } on Exception {
      tell(
        source == ReceiptSource.camera
            ? "Couldn't open the camera."
            : "Couldn't open your photos.",
      );
      return;
    }
    if (file == null || !mounted) return;

    final scan = widget.viewModel.scanReceipt;
    await scan.execute(file.path);
    if (!mounted) return;
    final result = scan.result;
    scan.clearResult();
    switch (result) {
      case Ok(value: final prefill?):
        final amount = prefill.amount;
        final title = prefill.title;
        if (amount != null) _amount.text = amount;
        if (title != null) _title.text = title;
      case Ok():
        tell(
          "Couldn't read that receipt. Try a sharper photo, flat and in "
          'good light.',
        );
      case Error():
        tell("Couldn't read the photo. Please try again.");
      case null:
        break;
    }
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
          listenable: Listenable.merge([
            viewModel,
            viewModel.save,
            viewModel.scanReceipt,
          ]),
          builder: (context, _) => Form(
            key: _formKey,
            // Not a lazy ListView: every field has to stay built, or the
            // form can't check the ones scrolled far out of view (an empty
            // amount would slip past "Enter an amount").
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(
                Dimens.screenPadding,
                Dimens.gapL,
                Dimens.screenPadding,
                Dimens.screenPadding,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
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
                    _FillOptions(
                      viewModel: viewModel,
                      onPasteMessage: _fillFromMessage,
                      onScanReceipt: _scanReceipt,
                    ),
                  ],
                  FadeSwitcher(
                    child: viewModel.receiptNote == null
                        ? const SizedBox(
                            key: ValueKey('no-receipt-note'),
                            width: double.infinity,
                          )
                        : Padding(
                            key: ValueKey(viewModel.receiptNote),
                            padding: const EdgeInsets.only(top: Dimens.gapM),
                            child: _ReceiptNote(viewModel: viewModel),
                          ),
                  ),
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
        Row(
          children: [
            Expanded(child: Text('Category', style: textTheme.titleMedium)),
            TextButton.icon(
              onPressed: () => _editCategories(context),
              icon: const Icon(Icons.edit_outlined, size: Dimens.iconSizeSmall),
              label: const Text('Edit'),
            ),
          ],
        ),
        const SizedBox(height: Dimens.gapS),
        FadeSwitcher(child: _categoryBody(textTheme)),
      ],
    );
  }

  /// Opens Categories to rename, re-icon or add one, then picks up the
  /// changes.
  Future<void> _editCategories(BuildContext context) async {
    await context.push(Routes.categories);
    viewModel.refreshCategories.execute();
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

/// Quicker ways to fill the form: paste an SMS, and scan a receipt when
/// the phone can.
class _FillOptions extends StatelessWidget {
  const _FillOptions({
    required this.viewModel,
    required this.onPasteMessage,
    required this.onScanReceipt,
  });

  final AddTransactionViewModel viewModel;
  final VoidCallback onPasteMessage;
  final VoidCallback onScanReceipt;

  @override
  Widget build(BuildContext context) {
    final paste = FillButton(
      icon: Icons.sms_outlined,
      label: viewModel.canScanReceipts
          ? 'Paste SMS'
          : 'Paste a MoMo or bank SMS',
      semanticLabel: 'Fill from a MoMo or bank message',
      onTap: onPasteMessage,
    );
    if (!viewModel.canScanReceipts) return paste;
    return Row(
      children: [
        Expanded(child: paste),
        const SizedBox(width: Dimens.gapS),
        Expanded(
          child: FillButton(
            icon: Icons.document_scanner_outlined,
            label: 'Scan receipt',
            busyLabel: 'Reading…',
            semanticLabel: 'Fill from a photo of a receipt',
            busy: viewModel.scanReceipt.running,
            onTap: onScanReceipt,
          ),
        ),
      ],
    );
  }
}

/// Says the form was filled from a receipt and what it couldn't find,
/// with a way to close it.
class _ReceiptNote extends StatelessWidget {
  const _ReceiptNote({required this.viewModel});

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
            Icons.document_scanner_outlined,
            size: Dimens.iconSizeSmall,
            color: colors.textSecondary,
          ),
          const SizedBox(width: Dimens.gapS),
          Expanded(
            child: Text(
              viewModel.receiptNote ?? '',
              style: context.text.caption.copyWith(color: colors.textPrimary),
            ),
          ),
          IconButton(
            tooltip: 'Close',
            onPressed: viewModel.dismissReceiptNote,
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
