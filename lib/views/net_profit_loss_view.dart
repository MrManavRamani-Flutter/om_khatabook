import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../constants/app_strings.dart';
import '../models/challan_entry.dart';
import '../models/income_expense_entry.dart';
import '../providers/challan_provider.dart';
import '../services/export_service.dart';
import '../services/whatsapp_share_service.dart';
import '../theme/app_colors.dart';
import '../utils/formatters.dart';
import '../widgets/common/app_ui.dart';
import '../widgets/password_confirmation_dialog.dart';
import '../widgets/profit_loss/profit_loss_entry_dialog.dart';
import '../widgets/profit_loss/profit_loss_ledger_card.dart';
import '../widgets/profit_loss/profit_loss_summary_cards.dart';
import '../widgets/view_challan_dialog.dart';
import '../widgets/app_snack_bar.dart';
import 'ledger_categories_view.dart';

part 'net_profit_loss_summary_part.dart';

class NetProfitLossView extends StatefulWidget {
  const NetProfitLossView({super.key});

  @override
  State<NetProfitLossView> createState() => _NetProfitLossViewState();
}

class _NetProfitLossViewState extends State<NetProfitLossView> {
  final TextEditingController _searchController = TextEditingController();
  final DateFormat _dateFormat = DateFormat('dd MMM yyyy');
  final DateFormat _monthFormat = DateFormat('MMM yyyy');

  Set<String> _selectedMonthKeys = {};
  String _activePreset = 'all';
  String? _selectedParticularFilter;
  int _activeTab = 0; // 0 = P&L Ledger, 1 = Categories & Presets
  int? _selectedExpenseIndex;
  int? _selectedIncomeIndex;
  int _expensePage = 0;
  int _expensePageSize = 50;
  int _incomePage = 0;
  int _incomePageSize = 50;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _setPreset(String preset, ChallanProvider provider) {
    final available = provider.availableProfitLossMonths;
    setState(() {
      _activePreset = preset;
      if (preset == 'all') {
        _selectedMonthKeys.clear();
      } else if (preset == 'current') {
        final now = DateTime.now();
        _selectedMonthKeys = {'${now.year}-${now.month.toString().padLeft(2, '0')}'};
      } else if (preset == 'last_2') {
        _selectedMonthKeys = available.take(2).toSet();
      } else if (preset == 'last_3') {
        _selectedMonthKeys = available.take(3).toSet();
      }
    });
  }

  String _formatMonthKey(String key) {
    try {
      final parts = key.split('-');
      if (parts.length == 2) {
        return _monthFormat.format(DateTime(int.parse(parts[0]), int.parse(parts[1]), 1));
      }
    } catch (e) {
      debugPrint('Month key parse fallback for "$key": $e');
    }
    return key;
  }

  void _showMultiMonthPickerDialog(BuildContext context, ChallanProvider provider) {
    final available = provider.availableProfitLossMonths;
    final tempSelection = Set<String>.from(_selectedMonthKeys);

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (dialogCtx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            children: [
              Icon(Icons.calendar_month, color: AppColors.primary),
              const SizedBox(width: 10),
              const Text('Select Months (Filter)'),
            ],
          ),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420, maxHeight: 380),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Select 1, 2, 3 or more months to analyze Income, Expenses, and Net Profit / Loss.',
                  style: TextStyle(fontSize: 12.5, color: AppColors.grey),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    TextButton.icon(
                      icon: const Icon(Icons.select_all, size: 16),
                      label: const Text('Select All'),
                      onPressed: () => setDialogState(() {
                        tempSelection.clear();
                        tempSelection.addAll(available);
                      }),
                    ),
                    const SizedBox(width: 8),
                    TextButton.icon(
                      icon: const Icon(Icons.clear_all, size: 16),
                      label: const Text('Clear Selection'),
                      onPressed: () => setDialogState(tempSelection.clear),
                    ),
                  ],
                ),
                const Divider(),
                Flexible(
                  child: ListView.builder(
                    itemCount: available.length,
                    itemBuilder: (context, index) {
                      final key = available[index];
                      final isChecked = tempSelection.contains(key);
                      return CheckboxListTile(
                        dense: true,
                        title: Text(
                          _formatMonthKey(key),
                          style: TextStyle(
                            fontWeight: isChecked ? FontWeight.bold : FontWeight.normal,
                            color: isChecked ? AppColors.primary : null,
                          ),
                        ),
                        subtitle: Text(key, style: const TextStyle(fontSize: 11, color: AppColors.grey)),
                        value: isChecked,
                        activeColor: AppColors.primary,
                        onChanged: (val) => setDialogState(() {
                          if (val == true) {
                            tempSelection.add(key);
                          } else {
                            tempSelection.remove(key);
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
                  _selectedMonthKeys = tempSelection;
                  _activePreset = tempSelection.isEmpty ? 'all' : 'custom';
                });
              },
            ),
          ],
        ),
      ),
    );
  }

  void _openNoteDialog(BuildContext context, IncomeExpenseEntry entry) {
    final provider = context.read<ChallanProvider>();
    final isExpense = entry.isExpense;
    final accentColor = isExpense ? AppColors.warningAccent : AppColors.cashInGreen;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final noteController = TextEditingController(text: entry.notes);

    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => StatefulBuilder(
        builder: (dialogCtx, setDialogState) {
          final currentNote = noteController.text.trim();
          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: AppColors.amberHighlight.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(Icons.note_alt, size: 20, color: AppColors.amberHighlight),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('Entry Note & Remarks 📝', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                      Text(
                        '${entry.particular} • ${Formatters.currency(entry.amount)}',
                        style: TextStyle(fontSize: 12, color: accentColor, fontWeight: FontWeight.w600),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            content: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                      decoration: BoxDecoration(
                        color: AppColors.tableHeaderBg(isDark),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: AppColors.dividerLine(context, alpha: 0.1)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.calendar_today, size: 13, color: AppColors.grey),
                          const SizedBox(width: 5),
                          Text(_dateFormat.format(entry.date), style: const TextStyle(fontSize: 11.5)),
                          const SizedBox(width: 12),
                          const Icon(Icons.category_outlined, size: 14, color: AppColors.grey),
                          const SizedBox(width: 5),
                          Expanded(child: Text(entry.category, style: const TextStyle(fontSize: 11.5), overflow: TextOverflow.ellipsis)),
                          AppStatusBadge(label: entry.paymentMode, color: accentColor, compact: true),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        const Text('Note Content:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                        const Spacer(),
                        if (currentNote.isNotEmpty)
                          InkWell(
                            onTap: () {
                              Clipboard.setData(ClipboardData(text: noteController.text));
                              AppSnackBar.showRaw(context, 
                                const SnackBar(content: Text('Note copied to clipboard!'), duration: Duration(seconds: 1)),
                              );
                            },
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.copy, size: 13, color: AppColors.primary),
                                const SizedBox(width: 4),
                                Text('Copy', style: TextStyle(fontSize: 11, color: AppColors.primary, fontWeight: FontWeight.bold)),
                              ],
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: noteController,
                      maxLines: 5,
                      onChanged: (_) => setDialogState(() {}),
                      decoration: InputDecoration(
                        hintText: 'Enter note, calculation breakdown, or remarks here...',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text(AppStrings.close)),
              AppPrimaryButton(
                label: 'Save Note',
                icon: Icons.check,
                backgroundColor: accentColor,
                onPressed: () async {
                  await provider.updateIncomeExpenseEntry(entry.copyWith(notes: noteController.text.trim()));
                  if (ctx.mounted) {
                    Navigator.of(ctx).pop();
                    AppSnackBar.showRaw(context, 
                      SnackBar(
                        content: const Text('Note saved successfully!'),
                        backgroundColor: AppColors.primary,
                        duration: const Duration(seconds: 2),
                      ),
                    );
                  }
                },
              ),
            ],
          );
        },
      ),
    ).then((_) => noteController.dispose());
  }

  Future<void> _confirmDeleteEntry(BuildContext context, IncomeExpenseEntry entry) async {
    final confirmed = await promptPasswordConfirmation(
      context,
      title: 'Confirm Delete ${entry.isExpense ? "Expense" : "Income"}',
      message: 'Enter password to confirm deleting "${entry.particular}" (${Formatters.currency(entry.amount)}).',
      actionLabel: AppStrings.delete,
      icon: Icons.delete_outline,
      iconColor: AppColors.warningText,
    );
    if (!confirmed || !context.mounted) return;
    await context.read<ChallanProvider>().deleteIncomeExpenseEntry(entry.id);
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ChallanProvider>();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isMobile = MediaQuery.of(context).size.width < 850;

    final rawCalc = provider.computeProfitLoss(
      selectedMonthKeys: _selectedMonthKeys,
      searchQuery: _searchController.text,
    );

    final ProfitLossCalculation calc;
    if (_selectedParticularFilter != null && _selectedParticularFilter!.isNotEmpty) {
      final q = _selectedParticularFilter!.trim().toLowerCase();
      final filteredExp = rawCalc.expenses.where((e) => e.particular.trim().toLowerCase() == q).toList();
      final filteredInc = rawCalc.incomes.where((e) => e.particular.trim().toLowerCase() == q).toList();
      final totExp = filteredExp.fold(0.0, (s, e) => s + e.amount);
      final totInc = filteredInc.fold(0.0, (s, e) => s + e.amount);
      final net = totInc - totExp;
      calc = ProfitLossCalculation(
        expenses: filteredExp,
        incomes: filteredInc,
        totalExpenses: totExp,
        totalIncome: totInc,
        netAmount: net,
        isProfit: net >= 0,
        totalChallanReceived: rawCalc.totalChallanReceived,
        totalChallanPending: rawCalc.totalChallanPending,
        partyWiseSummary: rawCalc.partyWiseSummary
            .where((p) => p.partyName.trim().toLowerCase() == q)
            .toList(),
      );
    } else {
      calc = rawCalc;
    }

    return Scaffold(
      backgroundColor: AppColors.transparent,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(
              isMobile ? 12 : 20,
              isMobile ? 12 : 20,
              isMobile ? 12 : 20,
              12,
            ),
            child: AppSectionHeader(
              title: _activeTab == 0
                  ? AppStrings.profitLossTitle
                  : AppStrings.categoriesTitle,
              subtitle: _activeTab == 0
                  ? AppStrings.profitLossSubtitle
                  : AppStrings.categoriesSubtitle,
              actions: [
                SegmentedButton<int>(
                  segments: [
                    const ButtonSegment(
                      value: 0,
                      label: Text('P&L Ledger'),
                      icon: Icon(Icons.analytics_outlined, size: 16),
                    ),
                    ButtonSegment(
                      value: 1,
                      label: Text('Categories (${provider.ledgerCategoryItems.length})'),
                      icon: const Icon(Icons.category_outlined, size: 16),
                    ),
                  ],
                  selected: {_activeTab},
                  onSelectionChanged: (s) => setState(() => _activeTab = s.first),
                ),
              ],
            ),
          ),
          if (_activeTab == 1)
            const Expanded(child: LedgerCategoriesView())
          else
            Expanded(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  isMobile ? 12 : 20,
                  4,
                  isMobile ? 12 : 20,
                  isMobile ? 12 : 20,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildFilterToolbar(context, provider, calc, isDark, isMobile),
                    const SizedBox(height: 16),
                    ProfitLossSummaryCards(calc: calc),
                    const SizedBox(height: 20),
                    if (isMobile)
                      Column(
                        children: [
                          _buildExpensesColumn(context, calc),
                          const SizedBox(height: 16),
                          _buildIncomeColumn(context, calc),
                        ],
                      )
                    else
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: _buildExpensesColumn(context, calc)),
                          const SizedBox(width: 16),
                          Expanded(child: _buildIncomeColumn(context, calc)),
                        ],
                      ),
                    const SizedBox(height: 20),
                    _buildPartyWiseChallanSummaryCard(context, calc, isDark),
                    const SizedBox(height: 20),
                    _buildChallanRecordsCard(context, provider, isDark),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildExpensesColumn(BuildContext context, ProfitLossCalculation calc) {
    return ProfitLossLedgerCard(
      type: EntryType.expense,
      entries: calc.expenses,
      totalAmount: calc.totalExpenses,
      currentPage: _expensePage,
      pageSize: _expensePageSize,
      selectedIndex: _selectedExpenseIndex,
      onPageChanged: (p) => setState(() {
        _expensePage = p;
        _selectedExpenseIndex = null;
      }),
      onPageSizeChanged: (s) => setState(() {
        _expensePageSize = s;
        _expensePage = 0;
        _selectedExpenseIndex = null;
      }),
      onSelectIndex: (idx) => setState(() => _selectedExpenseIndex = idx),
      onAdd: () => ProfitLossEntryDialog.show(context, type: EntryType.expense),
      onEdit: (e) => ProfitLossEntryDialog.show(context, type: EntryType.expense, entryToEdit: e),
      onDelete: (e) => _confirmDeleteEntry(context, e),
      onOpenNote: (e) => _openNoteDialog(context, e),
    );
  }

  Widget _buildIncomeColumn(BuildContext context, ProfitLossCalculation calc) {
    return ProfitLossLedgerCard(
      type: EntryType.income,
      entries: calc.incomes,
      totalAmount: calc.totalIncome,
      currentPage: _incomePage,
      pageSize: _incomePageSize,
      selectedIndex: _selectedIncomeIndex,
      onPageChanged: (p) => setState(() {
        _incomePage = p;
        _selectedIncomeIndex = null;
      }),
      onPageSizeChanged: (s) => setState(() {
        _incomePageSize = s;
        _incomePage = 0;
        _selectedIncomeIndex = null;
      }),
      onSelectIndex: (idx) => setState(() => _selectedIncomeIndex = idx),
      onAdd: () => ProfitLossEntryDialog.show(context, type: EntryType.income),
      onEdit: (e) => ProfitLossEntryDialog.show(context, type: EntryType.income, entryToEdit: e),
      onDelete: (e) => _confirmDeleteEntry(context, e),
      onOpenNote: (e) => _openNoteDialog(context, e),
    );
  }

  Widget _buildFilterToolbar(
    BuildContext context,
    ChallanProvider provider,
    ProfitLossCalculation calc,
    bool isDark,
    bool isMobile,
  ) {
    final String filterLabel;
    if (_activePreset == 'all' || _selectedMonthKeys.isEmpty) {
      filterLabel = 'All Months (All Time)';
    } else if (_selectedMonthKeys.length == 1) {
      filterLabel = '1 Month: ${_formatMonthKey(_selectedMonthKeys.first)}';
    } else {
      filterLabel = '${_selectedMonthKeys.length} Months: ${_selectedMonthKeys.map(_formatMonthKey).join(', ')}';
    }

    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      elevation: isDark ? 0 : 1,
      child: Padding(
        padding: EdgeInsets.all(isMobile ? 12 : 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!isMobile) ...[
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  AppFilterChip(
                    label: 'All Months',
                    selected: _activePreset == 'all' || _selectedMonthKeys.isEmpty,
                    onSelected: (_) => _setPreset('all', provider),
                  ),
                  AppFilterChip(
                    label: 'Current Month',
                    selected: _activePreset == 'current',
                    onSelected: (_) => _setPreset('current', provider),
                  ),
                  AppFilterChip(
                    label: 'Last 2 Months',
                    selected: _activePreset == 'last_2',
                    onSelected: (_) => _setPreset('last_2', provider),
                  ),
                  AppFilterChip(
                    label: 'Last 3 Months (Quarter)',
                    selected: _activePreset == 'last_3',
                    onSelected: (_) => _setPreset('last_3', provider),
                  ),
                  ActionChip(
                    avatar: const Icon(Icons.date_range, size: 16),
                    label: const Text('Select Months...'),
                    backgroundColor: _activePreset == 'custom' ? AppColors.primary.withValues(alpha: 0.15) : null,
                    onPressed: () => _showMultiMonthPickerDialog(context, provider),
                  ),
                  ActionChip(
                    avatar: Icon(
                      Icons.filter_alt_outlined,
                      size: 16,
                      color: _selectedParticularFilter != null ? AppColors.primary : null,
                    ),
                    label: Text(
                      _selectedParticularFilter ?? 'All Items',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: _selectedParticularFilter != null ? FontWeight.bold : FontWeight.normal,
                        color: _selectedParticularFilter != null ? AppColors.primary : null,
                      ),
                    ),
                    backgroundColor: _selectedParticularFilter != null
                        ? AppColors.primary.withValues(alpha: 0.15)
                        : null,
                    onPressed: () => _showItemFilterDialog(context, provider),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              const Divider(height: 1),
              const SizedBox(height: 12),
            ],
            if (isMobile) ...[
              Row(
                children: [
                  Expanded(
                    child: AppSearchField(
                      controller: _searchController,
                      hintText: 'Search Particulars, Category...',
                      currentQuery: _searchController.text,
                      onChanged: (_) => setState(() {}),
                      onClear: () {
                        _searchController.clear();
                        setState(() {});
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton.tonalIcon(
                    onPressed: () => _showMobileMonthFilterSheet(context, provider),
                    icon: const Icon(Icons.tune_rounded, size: 17),
                    label: const Text('Filters', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: AppPrimaryButton(
                      label: 'Expense',
                      icon: Icons.add,
                      backgroundColor: AppColors.warningAccent,
                      onPressed: () => ProfitLossEntryDialog.show(context, type: EntryType.expense),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: AppPrimaryButton(
                      label: 'Income',
                      icon: Icons.add,
                      backgroundColor: AppColors.cashInGreen,
                      onPressed: () => ProfitLossEntryDialog.show(context, type: EntryType.income),
                    ),
                  ),
                  const SizedBox(width: 8),
                  AppPrimaryButton(
                    label: 'Share',
                    icon: Icons.share,
                    backgroundColor: AppColors.whatsappBorder,
                    onPressed: () => WhatsAppShareService.shareProfitLossStatement(context, calc, filterLabel),
                  ),
                ],
              ),
            ] else ...[
              Row(
                children: [
                  Expanded(
                    child: AppSearchField(
                      controller: _searchController,
                      hintText: 'Search Particulars, Category, or Party...',
                      currentQuery: _searchController.text,
                      onChanged: (_) => setState(() {}),
                      onClear: () {
                        _searchController.clear();
                        setState(() {});
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  AppPrimaryButton(
                    label: AppStrings.addExpense,
                    icon: Icons.add,
                    backgroundColor: AppColors.warningAccent,
                    onPressed: () => ProfitLossEntryDialog.show(context, type: EntryType.expense),
                  ),
                  const SizedBox(width: 8),
                  AppPrimaryButton(
                    label: AppStrings.addIncome,
                    icon: Icons.add,
                    backgroundColor: AppColors.cashInGreen,
                    onPressed: () => ProfitLossEntryDialog.show(context, type: EntryType.income),
                  ),
                  const SizedBox(width: 8),
                  AppPrimaryButton(
                    label: AppStrings.sharePdf,
                    icon: Icons.picture_as_pdf,
                    backgroundColor: AppColors.whatsappBorder,
                    onPressed: () => WhatsAppShareService.shareProfitLossStatement(context, calc, filterLabel),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 8),
            Row(
              children: [
                const Icon(Icons.info_outline, size: 14, color: AppColors.grey),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Period: $filterLabel',
                    style: const TextStyle(fontSize: 11.5, color: AppColors.grey, fontWeight: FontWeight.w500),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  List<String> _collectItemNames(ChallanProvider provider) {
    final Set<String> allItemNames = {};
    for (final item in provider.expenseCategoryItems) {
      allItemNames.add(item.name);
    }
    for (final item in provider.incomeCategoryItems) {
      allItemNames.add(item.name);
    }
    for (final e in provider.incomeExpenseEntries) {
      if (e.particular.trim().isNotEmpty) allItemNames.add(e.particular.trim());
    }
    return allItemNames.toList()..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
  }

  void _showItemFilterDialog(BuildContext context, ChallanProvider provider) {
    final sortedNames = _collectItemNames(provider);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Icon(Icons.filter_alt_outlined, color: AppColors.primary, size: 20),
            const SizedBox(width: 8),
            const Text('Filter by Expense / Income Item', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          ],
        ),
        content: SizedBox(
          width: 360,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  leading: const Icon(Icons.all_inclusive),
                  title: const Text('All Items (Show Everything)', style: TextStyle(fontWeight: FontWeight.bold)),
                  selected: _selectedParticularFilter == null,
                  onTap: () {
                    setState(() => _selectedParticularFilter = null);
                    Navigator.of(ctx).pop();
                  },
                ),
                const Divider(),
                ...sortedNames.map((name) {
                  final isSelected = _selectedParticularFilter?.toLowerCase() == name.toLowerCase();
                  return ListTile(
                    dense: true,
                    leading: Icon(
                      isSelected ? Icons.check_circle : Icons.label_outline,
                      size: 18,
                      color: isSelected ? AppColors.primary : AppColors.grey,
                    ),
                    title: Text(
                      name,
                      style: TextStyle(
                        fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                        color: isSelected ? AppColors.primary : null,
                      ),
                    ),
                    selected: isSelected,
                    onTap: () {
                      setState(() => _selectedParticularFilter = name);
                      Navigator.of(ctx).pop();
                    },
                  );
                }),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text(AppStrings.close)),
        ],
      ),
    );
  }

  void _showMobileMonthFilterSheet(BuildContext context, ChallanProvider provider) {
    final sortedNames = _collectItemNames(provider);
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) => Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: AppColors.grey.withValues(alpha: 0.4),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.tune_rounded, color: AppColors.primary, size: 20),
                        const SizedBox(width: 8),
                        const Text('Filter P & L Records', style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
                      ],
                    ),
                    TextButton.icon(
                      onPressed: () {
                        _setPreset('all', provider);
                        setState(() => _selectedParticularFilter = null);
                        setSheetState(() {});
                      },
                      icon: const Icon(Icons.refresh, size: 16),
                      label: const Text('Reset'),
                    ),
                  ],
                ),
                const Divider(),
                const SizedBox(height: 8),
                DropdownButtonFormField<String?>(
                  initialValue: sortedNames.contains(_selectedParticularFilter) ? _selectedParticularFilter : null,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Item Filter',
                    isDense: true,
                    prefixIcon: Icon(Icons.category_outlined, size: 18),
                  ),
                  items: [
                    const DropdownMenuItem(value: null, child: Text('All Items (Show Everything)')),
                    ...sortedNames.map((name) => DropdownMenuItem(value: name, child: Text(name, overflow: TextOverflow.ellipsis))),
                  ],
                  onChanged: (val) {
                    setState(() => _selectedParticularFilter = val);
                    setSheetState(() {});
                  },
                ),
                const SizedBox(height: 16),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    AppFilterChip(
                      label: 'All Months',
                      selected: _activePreset == 'all' || _selectedMonthKeys.isEmpty,
                      onSelected: (_) {
                        _setPreset('all', provider);
                        setSheetState(() {});
                      },
                    ),
                    AppFilterChip(
                      label: 'Current Month',
                      selected: _activePreset == 'current',
                      onSelected: (_) {
                        _setPreset('current', provider);
                        setSheetState(() {});
                      },
                    ),
                    AppFilterChip(
                      label: 'Last 2 Months',
                      selected: _activePreset == 'last_2',
                      onSelected: (_) {
                        _setPreset('last_2', provider);
                        setSheetState(() {});
                      },
                    ),
                    AppFilterChip(
                      label: 'Last 3 Months',
                      selected: _activePreset == 'last_3',
                      onSelected: (_) {
                        _setPreset('last_3', provider);
                        setSheetState(() {});
                      },
                    ),
                    ActionChip(
                      avatar: Icon(Icons.calendar_month, size: 16, color: AppColors.primary),
                      label: const Text('Select Custom Months...'),
                      onPressed: () {
                        Navigator.of(sheetCtx).pop();
                        _showMultiMonthPickerDialog(context, provider);
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  child: AppPrimaryButton(
                    label: 'Apply Filters',
                    onPressed: () => Navigator.of(sheetCtx).pop(),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
