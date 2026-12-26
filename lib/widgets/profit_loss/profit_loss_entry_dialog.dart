import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../../constants/app_strings.dart';
import '../../models/challan_entry.dart';
import '../../models/income_expense_entry.dart';
import '../../models/ledger_category_item.dart';
import '../../providers/challan_provider.dart';
import '../../theme/app_colors.dart';
import '../../utils/app_shortcuts.dart';
import '../../utils/formatters.dart';
import '../common/app_ui.dart';
import '../password_confirmation_dialog.dart';
import '../../widgets/app_snack_bar.dart';

part 'profit_loss_entry_filter_part.dart';

/// Reusable Add / Edit dialog for Net Profit & Loss (Expense / Income)
/// with full Windows (Ctrl) & macOS (Cmd) shortcuts.
class ProfitLossEntryDialog extends StatefulWidget {
  final EntryType type;
  final IncomeExpenseEntry? entryToEdit;

  const ProfitLossEntryDialog({
    super.key,
    required this.type,
    this.entryToEdit,
  });

  static Future<void> show(
    BuildContext context, {
    required EntryType type,
    IncomeExpenseEntry? entryToEdit,
  }) {
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => ProfitLossEntryDialog(
        type: type,
        entryToEdit: entryToEdit,
      ),
    );
  }

  @override
  State<ProfitLossEntryDialog> createState() => _ProfitLossEntryDialogState();
}

class _ProfitLossEntryDialogState extends State<ProfitLossEntryDialog> {
  final _formKey = GlobalKey<FormState>();
  final _dateFormat = DateFormat('dd MMM yyyy');
  late EntryType _type;
  late DateTime _selectedDate;
  late String _paymentMode;
  late final TextEditingController _particularController;
  late final TextEditingController _amountController;
  late final TextEditingController _categoryController;
  late final TextEditingController _notesController;
  bool _isChallanLocked = false;
  TextEditingController? _particularTextController;
  final Set<String> _selectedParties = {};
  String _incomeFilterMode = 'all'; // 'all' | 'month' | 'range' | 'single'
  String? _selectedMonthKey;
  DateTimeRange? _selectedDateRange;
  DateTime? _selectedSingleDate;

  bool get _isEdit => widget.entryToEdit != null;

  @override
  void initState() {
    super.initState();
    final e = widget.entryToEdit;
    _type = e?.type ?? widget.type;
    _selectedDate = e?.date ?? DateTime.now();
    _paymentMode = e?.paymentMode ?? 'Cash';
    _particularController = TextEditingController(text: e?.particular ?? '');
    _amountController = TextEditingController(
      text: e != null ? e.amount.toStringAsFixed(2) : '',
    );
    _categoryController = TextEditingController(
      text: e?.category ?? (_type == EntryType.expense ? 'Utility & Bills' : 'Party Sales'),
    );
    _notesController = TextEditingController(text: e?.notes ?? '');
    _isChallanLocked = e != null &&
        (e.category == 'Challan Pending' || e.category == 'Challan Income');
  }

  @override
  void dispose() {
    _particularController.dispose();
    _amountController.dispose();
    _categoryController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _submitEntry({bool addNext = false}) async {
    if (!_formKey.currentState!.validate()) return;
    final provider = context.read<ChallanProvider>();
    final isExpense = _type == EntryType.expense;
    final accentColor = isExpense ? AppColors.warningAccent : AppColors.cashInGreen;
    final part = _particularController.text.trim();
    final amt = double.tryParse(_amountController.text.trim()) ?? 0.0;
    final cat = _categoryController.text.trim().isNotEmpty
        ? _categoryController.text.trim()
        : (isExpense ? 'Utility & Bills' : 'Party Sales');

    final duplicate = provider.incomeExpenseEntries.any(
      (e) =>
          e.id != widget.entryToEdit?.id &&
          e.type == _type &&
          e.date.year == _selectedDate.year &&
          e.date.month == _selectedDate.month &&
          e.date.day == _selectedDate.day &&
          e.particular.trim().toLowerCase() == part.toLowerCase() &&
          (e.amount - amt).abs() < 0.01,
    );

    if (duplicate) {
      final proceed = await showDialog<bool>(
        context: context,
        builder: (dCtx) => AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.warning_amber_rounded, color: AppColors.amberAccent),
              SizedBox(width: 8),
              Expanded(child: Text('Duplicate Entry')),
            ],
          ),
          content: Text(
            'An entry for "$part" (${Formatters.currency(amt)}) on ${_dateFormat.format(_selectedDate)} already exists.\n\n'
            'Do you still want to save this entry?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dCtx).pop(false),
              child: const Text(AppStrings.cancel),
            ),
            AppPrimaryButton(
              label: 'Save Anyway',
              backgroundColor: accentColor,
              onPressed: () => Navigator.of(dCtx).pop(true),
            ),
          ],
        ),
      );
      if (proceed != true || !mounted) return;
    }

    if (_isEdit) {
      final confirmed = await promptPasswordConfirmation(
        context,
        title: isExpense ? 'Confirm Edit Expense' : 'Confirm Edit Income',
        message: 'Enter password to confirm updating "$part" (${Formatters.currency(amt)}).',
        actionLabel: AppStrings.saveChanges,
        icon: isExpense ? Icons.arrow_upward : Icons.arrow_downward,
        iconColor: accentColor,
      );
      if (!confirmed || !mounted) return;

      final updated = widget.entryToEdit!.copyWith(
        particular: part,
        amount: amt,
        date: _selectedDate,
        category: cat,
        paymentMode: _paymentMode,
        notes: _notesController.text.trim(),
      );
      await provider.updateIncomeExpenseEntry(updated);
      if (mounted) Navigator.of(context).pop();
      return;
    }

    final newEntry = IncomeExpenseEntry(
      id: 'entry_${DateTime.now().millisecondsSinceEpoch}',
      type: _type,
      date: _selectedDate,
      particular: part,
      amount: amt,
      category: cat,
      paymentMode: _paymentMode,
      notes: _notesController.text.trim(),
      createdAt: DateTime.now(),
      createdBy: 'OM MAVTAR',
    );
    await provider.addIncomeExpenseEntry(newEntry);
    if (!mounted) return;

    if (addNext) {
      setState(() {
        _particularController.clear();
        _particularTextController?.clear();
        _amountController.clear();
        _notesController.clear();
        _isChallanLocked = false;
      });
      AppSnackBar.showRaw(context, 
        SnackBar(
          content: Text('Saved "$part" (${Formatters.currency(amt)}). Ready for next entry.'),
          backgroundColor: accentColor,
          duration: const Duration(seconds: 2),
        ),
      );
    } else {
      Navigator.of(context).pop();
    }
  }

  List<ChallanEntry> _filteredIncomeChallans(ChallanProvider provider) {
    return provider.challans.where((c) {
      if (_selectedParties.isNotEmpty) {
        final norm = c.partyName.trim().toLowerCase();
        if (!_selectedParties.contains(norm)) return false;
      }
      if (_incomeFilterMode == 'month' && _selectedMonthKey != null) {
        final key = '${c.date.year}-${c.date.month.toString().padLeft(2, '0')}';
        if (key != _selectedMonthKey) return false;
      } else if (_incomeFilterMode == 'range' && _selectedDateRange != null) {
        final d = DateTime(c.date.year, c.date.month, c.date.day);
        final start = DateTime(
          _selectedDateRange!.start.year,
          _selectedDateRange!.start.month,
          _selectedDateRange!.start.day,
        );
        final end = DateTime(
          _selectedDateRange!.end.year,
          _selectedDateRange!.end.month,
          _selectedDateRange!.end.day,
        );
        if (d.isBefore(start) || d.isAfter(end)) return false;
      } else if (_incomeFilterMode == 'single' && _selectedSingleDate != null) {
        final d = DateTime(c.date.year, c.date.month, c.date.day);
        final target = DateTime(
          _selectedSingleDate!.year,
          _selectedSingleDate!.month,
          _selectedSingleDate!.day,
        );
        if (d != target) return false;
      }
      return true;
    }).toList(growable: false);
  }

  String _activeFilterSummaryLabel() {
    final partyPart = _selectedParties.isEmpty
        ? 'All Parties'
        : '${_selectedParties.length} ${_selectedParties.length == 1 ? 'Party' : 'Parties'}';
    final datePart = switch (_incomeFilterMode) {
      'month' when _selectedMonthKey != null => _selectedMonthKey!,
      'range' when _selectedDateRange != null =>
        '${DateFormat('dd/MM/yy').format(_selectedDateRange!.start)}-${DateFormat('dd/MM/yy').format(_selectedDateRange!.end)}',
      'single' when _selectedSingleDate != null =>
        DateFormat('dd/MM/yyyy').format(_selectedSingleDate!),
      _ => 'All Dates',
    };
    return '$partyPart • $datePart';
  }

  void _applyAutoFetchedChallanAmount({
    required String label,
    required String category,
    required double amount,
  }) {
    if (amount <= 0) return;
    setState(() {
      _particularController.text = label;
      _particularTextController?.value = TextEditingValue(
        text: label,
        selection: TextSelection.collapsed(offset: label.length),
      );
      _categoryController.text = category;
      _amountController.text = amount.toStringAsFixed(2);
      _isChallanLocked = true;
    });
  }

  Future<void> _openMultiPartyPicker(ChallanProvider provider) async {
    final allPartyNames = <String, String>{};
    for (final p in provider.parties) {
      final n = p.name.trim();
      if (n.isNotEmpty) allPartyNames[n.toLowerCase()] = n;
    }
    for (final c in provider.challans) {
      final n = c.partyName.trim();
      if (n.isNotEmpty) allPartyNames.putIfAbsent(n.toLowerCase(), () => n);
    }
    final sorted = allPartyNames.entries.toList()
      ..sort((a, b) => a.value.toLowerCase().compareTo(b.value.toLowerCase()));

    final temp = Set<String>.from(_selectedParties);
    final searchCtrl = TextEditingController();

    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (dCtx, setDState) {
          final q = searchCtrl.text.trim().toLowerCase();
          final visible = q.isEmpty
              ? sorted
              : sorted.where((e) => e.value.toLowerCase().contains(q)).toList();
          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            title: const Row(
              children: [
                Icon(Icons.groups_rounded, size: 20),
                SizedBox(width: 8),
                Text('Select Multi Parties', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              ],
            ),
            content: SizedBox(
              width: 420,
              height: 400,
              child: Column(
                children: [
                  TextField(
                    controller: searchCtrl,
                    decoration: const InputDecoration(
                      hintText: 'Search party...',
                      prefixIcon: Icon(Icons.search, size: 18),
                      isDense: true,
                    ),
                    onChanged: (_) => setDState(() {}),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      TextButton(
                        onPressed: () => setDState(() {
                          for (final e in visible) {
                            temp.add(e.key);
                          }
                        }),
                        child: const Text('Select All'),
                      ),
                      TextButton(
                        onPressed: () => setDState(temp.clear),
                        child: const Text('Clear'),
                      ),
                      const Spacer(),
                      Text(
                        '${temp.length} selected',
                        style: const TextStyle(fontSize: 12, color: AppColors.grey),
                      ),
                    ],
                  ),
                  const Divider(height: 1),
                  Expanded(
                    child: ListView.builder(
                      itemCount: visible.length,
                      itemBuilder: (_, idx) {
                        final entry = visible[idx];
                        final checked = temp.contains(entry.key);
                        return CheckboxListTile(
                          dense: true,
                          value: checked,
                          title: Text(entry.value, style: const TextStyle(fontSize: 13)),
                          onChanged: (v) => setDState(() {
                            if (v == true) {
                              temp.add(entry.key);
                            } else {
                              temp.remove(entry.key);
                            }
                          }),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text(AppStrings.cancel),
              ),
              AppPrimaryButton(
                label: AppStrings.applyFilter,
                onPressed: () {
                  Navigator.of(ctx).pop();
                  setState(() {
                    _selectedParties
                      ..clear()
                      ..addAll(temp);
                  });
                },
              ),
            ],
          );
        },
      ),
    );
    searchCtrl.dispose();
  }

  void _updateState(VoidCallback fn) => setState(fn);

  Widget _buildParticularField(
    List<LedgerCategoryItem> dynamicCategoryItems,
    Color accentColor,
    bool isExpense,
  ) {
    final provider = context.read<ChallanProvider>();
    final suggestions = isExpense
        ? dynamicCategoryItems
        : _buildIncomeSuggestions(provider, dynamicCategoryItems);

    return Autocomplete<LedgerCategoryItem>(
      initialValue: TextEditingValue(text: _particularController.text),
      displayStringForOption: (item) => item.name,
      optionsBuilder: (textVal) {
        final q = textVal.text.trim().toLowerCase();
        if (q.isEmpty) return suggestions;
        return suggestions.where(
          (i) => i.name.toLowerCase().contains(q) || i.category.toLowerCase().contains(q),
        );
      },
      onSelected: (item) {
        final isChallanItem =
            item.category == 'Challan Pending' || item.category == 'Challan Income';
        setState(() {
          _particularController.text = item.name;
          _particularTextController?.text = item.name;
          _categoryController.text = item.category;
          _isChallanLocked = isChallanItem;
          if (item.defaultAmount > 0) {
            _amountController.text = item.defaultAmount.toStringAsFixed(2);
          }
        });
      },
      optionsViewBuilder: (context, onSelected, options) {
        return Align(
          alignment: Alignment.topLeft,
          child: Material(
            elevation: 6,
            borderRadius: BorderRadius.circular(10),
            color: Theme.of(context).cardColor,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 240, maxWidth: 360),
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: List.generate(options.length, (index) {
                    final item = options.elementAt(index);
                    return Builder(
                      builder: (optCtx) {
                        final isHighlighted =
                            AutocompleteHighlightedOption.of(optCtx) == index;
                        return Container(
                          margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                          decoration: BoxDecoration(
                            color: isHighlighted ? accentColor.withValues(alpha: 0.14) : AppColors.transparent,
                            borderRadius: BorderRadius.circular(8),
                            border: isHighlighted ? Border.all(color: accentColor, width: 1.2) : null,
                          ),
                          child: Material(
                            type: MaterialType.transparency,
                            child: ListTile(
                              dense: true,
                              title: Text(
                                item.name,
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13,
                                  color: isHighlighted ? accentColor : null,
                                ),
                              ),
                              subtitle: Text(
                                item.defaultAmount > 0
                                    ? '${item.category} • ${Formatters.currency(item.defaultAmount)}'
                                    : item.category,
                                style: const TextStyle(fontSize: 11),
                              ),
                              onTap: () => onSelected(item),
                            ),
                          ),
                        );
                      },
                    );
                  }),
                ),
              ),
            ),
          ),
        );
      },
      fieldViewBuilder: (context, controller, focusNode, onEditingComplete) {
        _particularTextController = controller;
        return TextFormField(
          controller: controller,
          focusNode: focusNode,
          readOnly: _isChallanLocked,
          autofocus: !_isEdit,
          textInputAction: TextInputAction.next,
          onFieldSubmitted: (_) {
            onEditingComplete();
            FocusScope.of(context).nextFocus();
          },
          onChanged: (val) => _particularController.text = val,
          validator: (v) => v == null || v.trim().isEmpty ? 'Required' : null,
          decoration: InputDecoration(
            labelText: isExpense ? 'Expense Item / Particular *' : 'Income Item / Particular *',
            hintText: 'Select or type item...',
            helperText: _isChallanLocked
                ? 'Auto-fetched from Challan (Locked)'
                : null,
            isDense: true,
            prefixIcon: Icon(
              _isChallanLocked ? Icons.lock_outline : Icons.category_outlined,
              size: 18,
            ),
            suffixIcon: controller.text.isNotEmpty
                ? IconButton(
                    tooltip: _isChallanLocked ? 'Unlock & Clear' : 'Clear',
                    icon: const Icon(Icons.close, size: 16),
                    onPressed: () {
                      controller.clear();
                      _particularController.clear();
                      if (_isChallanLocked) {
                        _amountController.clear();
                      }
                      setState(() => _isChallanLocked = false);
                    },
                  )
                : null,
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
          ),
        );
      },
    );
  }

  Widget _buildAmountField() => TextFormField(
        controller: _amountController,
        readOnly: _isChallanLocked,
        enableInteractiveSelection: !_isChallanLocked,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        textInputAction: TextInputAction.next,
        onFieldSubmitted: (_) => FocusScope.of(context).nextFocus(),
        validator: (v) {
          if (v == null || v.trim().isEmpty) return 'Required';
          final n = double.tryParse(v.trim());
          if (n == null || n <= 0) return 'Must be > 0';
          return null;
        },
        decoration: InputDecoration(
          labelText: _isChallanLocked ? 'Amount (Auto ₹)' : 'Amount (₹) *',
          hintText: '0.00',
          helperText: _isChallanLocked ? 'Auto-fetched (Locked)' : null,
          isDense: true,
          prefixIcon: _isChallanLocked
              ? const Icon(Icons.lock_outline, size: 16)
              : null,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
        ),
      );

  Widget _buildDateField(Color accentColor) => AppDateInputField(
        labelText: 'Date (DD/MM/YYYY)',
        selectedDate: _selectedDate,
        onDateChanged: (d) {
          if (d != null) setState(() => _selectedDate = d);
        },
      );

  Widget _buildPaymentModeField() => DropdownButtonFormField<String>(
        initialValue: _paymentMode,
        isExpanded: true,
        decoration: InputDecoration(
          labelText: 'Mode',
          isDense: true,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
        ),
        items: const [
          DropdownMenuItem(value: 'Cash', child: Text('Cash')),
          DropdownMenuItem(value: 'Cheque', child: Text('Cheque')),
          DropdownMenuItem(value: 'Online / UPI', child: Text('UPI / Online')),
          DropdownMenuItem(value: 'Bank Transfer', child: Text('Bank Transfer')),
        ],
        onChanged: (val) {
          if (val != null) setState(() => _paymentMode = val);
        },
      );

  Widget _buildCategoryField(bool isExpense) => TextFormField(
        controller: _categoryController,
        validator: (_) => null,
        textInputAction: TextInputAction.next,
        onFieldSubmitted: (_) => FocusScope.of(context).nextFocus(),
        decoration: InputDecoration(
          labelText: 'Category',
          hintText: isExpense ? 'Utility & Bills' : 'Party Sales',
          isDense: true,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ChallanProvider>();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isExpense = _type == EntryType.expense;
    final accentColor = isExpense ? AppColors.warningAccent : AppColors.cashInGreen;
    final dynamicCategoryItems =
        isExpense ? provider.expenseCategoryItems : provider.incomeCategoryItems;
    final isDesktop = MediaQuery.of(context).size.width >= 820;

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): () => Navigator.of(context).pop(),
        ...AppShortcuts.bothModifiers(LogicalKeyboardKey.keyS, () => _submitEntry()),
        if (!_isEdit)
          ...AppShortcuts.bothModifiers(
            LogicalKeyboardKey.keyS,
            () => _submitEntry(addNext: true),
            shift: true,
          ),
        ...AppShortcuts.bothModifiers(LogicalKeyboardKey.enter, () => _submitEntry()),
        if (!_isEdit) ...{
          const SingleActivator(LogicalKeyboardKey.digit1, alt: true): () =>
              setState(() => _type = EntryType.expense),
          const SingleActivator(LogicalKeyboardKey.digit2, alt: true): () =>
              setState(() => _type = EntryType.income),
        },
      },
      child: FocusScope(
        autofocus: true,
        child: Dialog.fullscreen(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        child: Scaffold(
          appBar: AppBar(
            leading: IconButton(
              icon: const Icon(Icons.arrow_back),
              onPressed: () => Navigator.of(context).pop(),
            ),
            title: Row(
              children: [
                Icon(
                  isExpense ? Icons.arrow_upward : Icons.arrow_downward,
                  color: accentColor,
                  size: 20,
                ),
                const SizedBox(width: 10),
                Text(
                  _isEdit
                      ? (isExpense ? 'Edit Expense' : 'Edit Income')
                      : (isExpense ? 'Add New Expense' : 'Add New Income'),
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text(AppStrings.cancel),
              ),
              if (!_isEdit) ...[
                const SizedBox(width: 8),
                AppSecondaryButton(
                  label: AppStrings.saveAndAddNext,
                  icon: Icons.playlist_add,
                  iconColor: accentColor,
                  foregroundColor: accentColor,
                  borderColor: accentColor.withValues(alpha: 0.45),
                  onPressed: () => _submitEntry(addNext: true),
                ),
              ],
              const SizedBox(width: 8),
              Padding(
                padding: const EdgeInsets.only(right: 16),
                child: AppPrimaryButton(
                  label: _isEdit
                      ? AppStrings.saveChanges
                      : (isExpense ? 'Save Expense' : 'Save Income'),
                  icon: Icons.check,
                  backgroundColor: accentColor,
                  onPressed: () => _submitEntry(),
                ),
              ),
            ],
          ),
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: AppCard(
              padding: const EdgeInsets.all(20),
                  child: FocusTraversalGroup(
                    policy: OrderedTraversalPolicy(),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (!isExpense)
                            _buildIncomeChallanFilterBar(
                              provider,
                              accentColor,
                              isDark,
                            ),
                          Text(
                            'EXCEL ROW ENTRY (Tab / Enter move • Ctrl/⌘+S save • Ctrl/⌘+Shift+S save & next)',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.4,
                              color: AppColors.mutedBodyText(context),
                            ),
                          ),
                          const SizedBox(height: 12),
                          if (isDesktop)
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  flex: 3,
                                  child: _buildParticularField(
                                    dynamicCategoryItems,
                                    accentColor,
                                    isExpense,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(flex: 2, child: _buildAmountField()),
                                const SizedBox(width: 8),
                                Expanded(flex: 2, child: _buildDateField(accentColor)),
                                const SizedBox(width: 8),
                                Expanded(flex: 2, child: _buildPaymentModeField()),
                                const SizedBox(width: 8),
                                Expanded(flex: 2, child: _buildCategoryField(isExpense)),
                              ],
                            )
                          else ...[
                            _buildParticularField(dynamicCategoryItems, accentColor, isExpense),
                            const SizedBox(height: 10),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(child: _buildAmountField()),
                                const SizedBox(width: 8),
                                Expanded(child: _buildDateField(accentColor)),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(child: _buildPaymentModeField()),
                                const SizedBox(width: 8),
                                Expanded(child: _buildCategoryField(isExpense)),
                              ],
                            ),
                          ],
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _notesController,
                            validator: (_) => null,
                            maxLines: 2,
                            minLines: 1,
                            textInputAction: TextInputAction.done,
                            onFieldSubmitted: (_) => _submitEntry(),
                            decoration: InputDecoration(
                              labelText: 'Notes / Remarks (Breakdown, Ref)',
                              hintText: 'e.g. BEADS=571140/400=370598, vendor ref...',
                              isDense: true,
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                              filled: true,
                              fillColor: isDark
                                  ? AppColors.white.withValues(alpha: 0.03)
                                  : AppColors.tableRowOddLight,
                            ),
                          ),
                          const SizedBox(height: 12),
                          ValueListenableBuilder<TextEditingValue>(
                            valueListenable: _amountController,
                            builder: (ctx, val, _) {
                              final amt =
                                  double.tryParse(val.text.trim()) ?? 0.0;
                              final matches = ctx
                                  .read<ChallanProvider>()
                                  .findIncomeExpenseDateAmountMatches(
                                    _selectedDate,
                                    amt,
                                    excludeId: widget.entryToEdit?.id,
                                  );
                              if (matches.isEmpty) {
                                return const SizedBox.shrink();
                              }
                              final preview = matches
                                  .take(2)
                                  .map((m) =>
                                      '${m.particular} (${m.category})')
                                  .join(', ');
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: AppAlertBanner(
                                  icon: Icons.warning_amber_rounded,
                                  title:
                                      'Duplicate Match Alert (${Formatters.shortDate(_selectedDate)} • ${Formatters.currency(amt)}): Already exists in $preview',
                                  color: AppColors.amberAccent,
                                  backgroundColor: AppColors.amberAccent
                                      .withValues(alpha: 0.12),
                                  borderColor: AppColors.amberAccent,
                                ),
                              );
                            },
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            alignment: WrapAlignment.end,
                            spacing: 10,
                            runSpacing: 8,
                            children: [
                              TextButton(
                                onPressed: () => Navigator.of(context).pop(),
                                child: const Text(AppStrings.cancel),
                              ),
                              if (!_isEdit)
                                AppSecondaryButton(
                                  label: AppStrings.saveAndAddNext,
                                  icon: Icons.playlist_add,
                                  iconColor: accentColor,
                                  foregroundColor: accentColor,
                                  borderColor: accentColor.withValues(alpha: 0.45),
                                  onPressed: () => _submitEntry(addNext: true),
                                ),
                              AppPrimaryButton(
                                label: _isEdit
                                    ? AppStrings.saveChanges
                                    : (isExpense ? 'Save Expense' : 'Save Income'),
                                icon: Icons.check,
                                backgroundColor: accentColor,
                                onPressed: () => _submitEntry(),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
  }
}

