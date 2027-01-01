import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../constants/app_strings.dart';
import '../models/income_expense_entry.dart';
import '../models/ledger_category_item.dart';
import '../providers/challan_provider.dart';
import '../services/export_service.dart';
import '../theme/app_colors.dart';
import '../utils/formatters.dart';
import '../widgets/add_edit_ledger_item_dialog.dart';
import '../widgets/common/app_ui.dart';
import '../widgets/app_snack_bar.dart';

class LedgerCategoriesView extends StatefulWidget {
  const LedgerCategoriesView({super.key});

  @override
  State<LedgerCategoriesView> createState() => _LedgerCategoriesViewState();
}

class _LedgerCategoriesViewState extends State<LedgerCategoriesView> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  EntryType _selectedTab = EntryType.expense;
  int _selectedIndex = -1;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _openAddItem(BuildContext context, EntryType type) {
    showDialog(
      context: context,
      builder: (_) => AddEditLedgerItemDialog(defaultType: type),
    );
  }

  Future<void> _shareCategoriesPdf(BuildContext context) async {
    final provider = context.read<ChallanProvider>();
    final items = [...provider.expenseCategoryItems, ...provider.incomeCategoryItems];
    final rows = <List<String>>[];
    for (int i = 0; i < items.length; i++) {
      final item = items[i];
      rows.add([
        '${i + 1}',
        item.type == EntryType.expense ? 'Expense' : 'Income',
        item.name,
        item.category,
        item.defaultAmount > 0 ? 'Rs. ${Formatters.currencyPdf(item.defaultAmount)}' : '-',
      ]);
    }
    await ExportService.shareGenericTablePdf(
      title: 'EXPENSE & INCOME CATEGORIES',
      subtitle: '${items.length} Presets',
      headers: ['#', 'Type', 'Item Name', 'Group / Category', 'Default Amount'],
      rows: rows,
      filename: 'OM_Mavtar_Categories_${DateTime.now().millisecondsSinceEpoch}.pdf',
      companyName: provider.companyName,
      companyTagline: provider.companyTagline,
    );
  }

  void _openEditItem(BuildContext context, LedgerCategoryItem item) {
    showDialog(
      context: context,
      builder: (_) => AddEditLedgerItemDialog(itemToEdit: item),
    );
  }

  Future<void> _confirmDeleteItem(BuildContext context, LedgerCategoryItem item) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: const Text('Delete Category Item?'),
        content: Text(
          'Are you sure you want to remove "${item.name}" from presets? Existing ledger records will not be affected.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text(AppStrings.cancel),
          ),
          AppDangerButton(
            label: AppStrings.delete,
            filled: true,
            onPressed: () => Navigator.of(ctx).pop(true),
          ),
        ],
      ),
    );

    if (confirmed == true && context.mounted) {
      context.read<ChallanProvider>().deleteLedgerCategoryItem(item.id);
      AppSnackBar.showRaw(context, 
        SnackBar(
          content: Text('Item "${item.name}" deleted.'),
          duration: const Duration(seconds: 3),
        ),
      );
    }
  }

  Future<void> _confirmResetDefaults(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: const Text('Reset to Default Presets?'),
        content: const Text(
          'This will reset your ledger category items to the initial business defaults.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text(AppStrings.cancel),
          ),
          AppPrimaryButton(
            label: 'Reset Defaults',
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            onPressed: () => Navigator.of(ctx).pop(true),
          ),
        ],
      ),
    );

    if (confirmed == true && context.mounted) {
      await context.read<ChallanProvider>().resetDefaultLedgerCategoryItems();
      if (!context.mounted) return;
      AppSnackBar.showRaw(context, 
        const SnackBar(content: Text('Reset to default ledger categories.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ChallanProvider>();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isMobile = MediaQuery.of(context).size.width < 768;

    final expenseItems = provider.expenseCategoryItems;
    final incomeItems = provider.incomeCategoryItems;
    final currentItems =
        _selectedTab == EntryType.expense ? expenseItems : incomeItems;

    final filtered = currentItems.where((item) {
      if (_searchQuery.isEmpty) return true;
      final q = _searchQuery.toLowerCase();
      return item.name.toLowerCase().contains(q) ||
          item.category.toLowerCase().contains(q);
    }).toList();

    return Scaffold(
      body: Padding(
        padding: EdgeInsets.all(isMobile ? 12 : 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildHeader(context, isMobile, expenseItems.length, incomeItems.length),
            const SizedBox(height: 16),
            _buildToolbar(context, isMobile, expenseItems.length, incomeItems.length),
            const SizedBox(height: 16),
            Expanded(
              child: filtered.isEmpty
                  ? _buildEmptyState(context)
                  : _buildItemsList(context, filtered, isDark, isMobile),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(
    BuildContext context,
    bool isMobile,
    int totalExpenses,
    int totalIncomes,
  ) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: AppColors.primary.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(Icons.category_rounded, color: AppColors.primary, size: 24),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Flexible(
                    child: Text(
                      AppStrings.categoriesTitle,
                      style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  AppStatusBadge(
                    label: '${totalExpenses + totalIncomes} Presets',
                    color: AppColors.primary,
                    backgroundColor: AppColors.primary.withValues(alpha: 0.12),
                  ),
                ],
              ),
              const SizedBox(height: 2),
              Text(
                AppStrings.categoriesPresetsSubtitle,
                style: TextStyle(fontSize: 12, color: AppColors.mutedBodyText(context)),
              ),
            ],
          ),
        ),
        IconButton(
          onPressed: () => _shareCategoriesPdf(context),
          icon: Icon(Icons.picture_as_pdf, color: AppColors.primary, size: 20),
          tooltip: AppStrings.sharePdf,
        ),
        if (!isMobile) ...[
          AppSecondaryButton(
            icon: Icons.add,
            label: AppStrings.addExpenseItem,
            iconColor: AppColors.warningAccent,
            foregroundColor: AppColors.warningAccent,
            borderColor: AppColors.warningAccent,
            onPressed: () => _openAddItem(context, EntryType.expense),
          ),
          const SizedBox(width: 10),
          AppPrimaryButton(
            icon: Icons.add,
            label: AppStrings.addIncomeItem,
            backgroundColor: AppColors.cashInGreen,
            onPressed: () => _openAddItem(context, EntryType.income),
          ),
          const SizedBox(width: 6),
          PopupMenuButton<String>(
            icon: const Icon(Icons.more_vert),
            tooltip: 'More options',
            onSelected: (val) {
              if (val == 'reset') _confirmResetDefaults(context);
            },
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: 'reset',
                child: Row(
                  children: [
                    Icon(Icons.restart_alt, size: 18),
                    SizedBox(width: 8),
                    Text(AppStrings.restoreDefaultPresets),
                  ],
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  Widget _buildToolbar(
    BuildContext context,
    bool isMobile,
    int totalExpenses,
    int totalIncomes,
  ) {
    return Column(
      children: [
        if (isMobile) ...[
          Row(
            children: [
              Expanded(
                child: AppSecondaryButton(
                  icon: Icons.add,
                  label: 'Expense Item',
                  fontSize: 12,
                  iconColor: AppColors.warningAccent,
                  foregroundColor: AppColors.warningAccent,
                  borderColor: AppColors.warningAccent,
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  onPressed: () => _openAddItem(context, EntryType.expense),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: AppPrimaryButton(
                  icon: Icons.add,
                  label: 'Income Item',
                  fontSize: 12,
                  backgroundColor: AppColors.cashInGreen,
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  onPressed: () => _openAddItem(context, EntryType.income),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
        ],
        Row(
          children: [
            Expanded(
              child: AppSearchField(
                controller: _searchController,
                hintText: AppStrings.searchCategoriesHint,
                currentQuery: _searchQuery,
                onChanged: (val) => setState(() => _searchQuery = val),
                onClear: () {
                  _searchController.clear();
                  setState(() => _searchQuery = '');
                },
              ),
            ),
            const SizedBox(width: 12),
            SegmentedButton<EntryType>(
              segments: [
                ButtonSegment(
                  value: EntryType.expense,
                  label: Text('Expenses ($totalExpenses)'),
                  icon: const Icon(
                    Icons.arrow_upward_rounded,
                    size: 16,
                    color: AppColors.warningAccent,
                  ),
                ),
                ButtonSegment(
                  value: EntryType.income,
                  label: Text('Income ($totalIncomes)'),
                  icon: const Icon(
                    Icons.arrow_downward_rounded,
                    size: 16,
                    color: AppColors.cashInGreen,
                  ),
                ),
              ],
              selected: {_selectedTab},
              onSelectionChanged: (newSet) {
                setState(() => _selectedTab = newSet.first);
              },
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildItemsList(
    BuildContext context,
    List<LedgerCategoryItem> items,
    bool isDark,
    bool isMobile,
  ) {
    final accentColor = _selectedTab == EntryType.expense
        ? AppColors.warningAccent
        : AppColors.cashInGreen;

    return AppExcelDataGrid<LedgerCategoryItem>(
      persistenceKey: 'ledger_categories_v1',
      fitToWidth: true,
      items: items,
      minWidth: 640,
      selectedIndex: _selectedIndex,
      onSelectIndex: (idx) => setState(() => _selectedIndex = idx),
      onActivate: (item) => _openEditItem(context, item),
      onEdit: (item) => _openEditItem(context, item),
      onDelete: (item) => _confirmDeleteItem(context, item),
      emptyMessage: _searchQuery.isNotEmpty
          ? 'No items match "$_searchQuery"'
          : AppStrings.noCategoryItemsTitle,
      columns: [
        AppExcelColumn<LedgerCategoryItem>(
          label: '#',
          fixedWidth: 36,
          cellBuilder: (ctx, _, idx) => Text(
            '${idx + 1}',
            style: TextStyle(
              fontSize: 11,
              color: AppColors.mutedBodyText(ctx),
            ),
          ),
        ),
        AppExcelColumn<LedgerCategoryItem>(
          label: 'Item Name',
          flex: 4,
          cellBuilder: (_, item, _) => Row(
            children: [
              Icon(
                item.isExpense
                    ? Icons.arrow_upward_rounded
                    : Icons.arrow_downward_rounded,
                size: 14,
                color: accentColor,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  item.name,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        ),
        AppExcelColumn<LedgerCategoryItem>(
          label: 'Group / Category',
          flex: 3,
          cellBuilder: (ctx, item, _) => AppStatusBadge(
            label: item.category,
            color: AppColors.mutedBodyText(ctx) ?? AppColors.slateText,
            backgroundColor: isDark
                ? AppColors.white.withValues(alpha: 0.06)
                : AppColors.lightGradientTop,
            borderColor: isDark
                ? AppColors.white.withValues(alpha: 0.1)
                : AppColors.lightBorder,
          ),
        ),
        AppExcelColumn<LedgerCategoryItem>(
          label: 'Default Amt',
          flex: 2,
          align: TextAlign.right,
          cellBuilder: (ctx, item, _) => Text(
            item.defaultAmount > 0
                ? Formatters.currency(item.defaultAmount)
                : '-',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: item.defaultAmount > 0
                  ? accentColor
                  : AppColors.mutedBodyText(ctx),
            ),
          ),
        ),
        AppExcelColumn<LedgerCategoryItem>(
          label: 'Actions',
          fixedWidth: 100,
          align: TextAlign.right,
          cellBuilder: (ctx, item, _) => Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              IconButton(
                icon: const Icon(Icons.edit_outlined, size: 16),
                tooltip: 'Edit item',
                constraints: const BoxConstraints(),
                padding: const EdgeInsets.all(4),
                onPressed: () => _openEditItem(context, item),
              ),
              IconButton(
                icon: const Icon(
                  Icons.delete_outline,
                  size: 16,
                  color: AppColors.warningAccent,
                ),
                tooltip: 'Delete item',
                constraints: const BoxConstraints(),
                padding: const EdgeInsets.all(4),
                onPressed: () => _confirmDeleteItem(context, item),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    return Center(
      child: AppEmptyState(
        icon: Icons.category_outlined,
        title: _searchQuery.isNotEmpty
            ? 'No items match "$_searchQuery"'
            : AppStrings.noCategoryItemsTitle,
        subtitle: _searchQuery.isNotEmpty
            ? 'Try a different search term or add a new item.'
            : AppStrings.noCategoryItemsSubtitle,
        action: AppPrimaryButton(
          icon: Icons.add,
          label:
              'Add ${_selectedTab == EntryType.expense ? "Expense" : "Income"} Item',
          onPressed: () => _openAddItem(context, _selectedTab),
        ),
      ),
    );
  }
}
