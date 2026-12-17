import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../constants/app_strings.dart';
import '../models/cash_book_entry.dart';
import '../providers/challan_provider.dart';
import '../services/export_service.dart';
import '../theme/app_colors.dart';
import '../utils/formatters.dart';
import '../widgets/cash_book/cash_book_column_card.dart';
import '../widgets/cash_book/cash_book_entry_dialog.dart';
import '../widgets/common/app_ui.dart';
import '../widgets/password_confirmation_dialog.dart';
import '../widgets/report_pdf_preview_dialog.dart';

class CashBookView extends StatefulWidget {
  const CashBookView({super.key});

  @override
  State<CashBookView> createState() => _CashBookViewState();
}

class _CashBookViewState extends State<CashBookView> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  String _dateFilter = 'all';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<CashBookEntry> _applyFilters(List<CashBookEntry> entries) {
    final now = DateTime.now();
    final q = _searchQuery.trim().toLowerCase();
    return entries.where((e) {
      if (_dateFilter == 'today') {
        if (e.date.year != now.year || e.date.month != now.month || e.date.day != now.day) {
          return false;
        }
      } else if (_dateFilter == 'month') {
        if (e.date.year != now.year || e.date.month != now.month) return false;
      }
      if (q.isNotEmpty) {
        final matchDesc = e.description.toLowerCase().contains(q);
        final matchNotes = e.notes.toLowerCase().contains(q);
        final matchAmt = e.amount.toString().contains(q);
        if (!matchDesc && !matchNotes && !matchAmt) return false;
      }
      return true;
    }).toList();
  }

  void _openViewDialog(BuildContext context, CashBookEntry entry) {
    final isIn = entry.isCashIn;
    final color = isIn ? AppColors.cashInGreen : AppColors.warningAccent;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            Icon(
              isIn ? Icons.arrow_downward_rounded : Icons.arrow_upward_rounded,
              color: color,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                isIn ? 'Cash In (Green) Details' : 'Cash Out (Red) Details',
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppInfoRow(label: 'Date', value: Formatters.date(entry.date), labelWidth: 90),
            AppInfoRow(label: 'Description', value: entry.description, labelWidth: 90),
            AppInfoRow(label: 'Amount', value: Formatters.currency(entry.amount), labelWidth: 90),
            if (entry.notes.trim().isNotEmpty)
              AppInfoRow(label: 'Notes', value: entry.notes, labelWidth: 90),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text(AppStrings.close),
          ),
          AppSecondaryButton(
            label: AppStrings.edit,
            icon: Icons.edit,
            onPressed: () {
              Navigator.of(ctx).pop();
              CashBookEntryDialog.show(
                context,
                initialType: entry.type,
                entryToEdit: entry,
              );
            },
          ),
          AppDangerButton(
            label: AppStrings.delete,
            icon: Icons.delete_outline,
            filled: true,
            onPressed: () {
              Navigator.of(ctx).pop();
              _confirmDelete(context, entry);
            },
          ),
        ],
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context, CashBookEntry entry) async {
    final confirmed = await promptPasswordConfirmation(
      context,
      title: 'Confirm Delete Entry',
      message:
          'Enter password to permanently delete "${entry.description}" (${Formatters.currency(entry.amount)}).',
      actionLabel: AppStrings.delete,
      icon: Icons.delete_forever,
      iconColor: AppColors.warningText,
    );
    if (!confirmed || !context.mounted) return;
    await context.read<ChallanProvider>().deleteCashBookEntry(entry.id);
  }

  void _openSetAlertLimitDialog(BuildContext context, ChallanProvider provider) {
    final ctrl = TextEditingController(
      text: provider.cashBookAlertLimit > 0
          ? provider.cashBookAlertLimit.toStringAsFixed(0)
          : '',
    );
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.notifications_active_outlined, color: AppColors.amberAccent),
            SizedBox(width: 8),
            Text('Set Low Balance Alert Limit'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'You will receive a Low Balance Alert whenever your Cash Balance drops to or below this amount (0 = alert off).',
              style: TextStyle(fontSize: 12.5),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: ctrl,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                labelText: 'Minimum Balance Limit (₹)',
                hintText: 'e.g. 1000',
                prefixText: '₹ ',
              ),
              onSubmitted: (_) async {
                final val = double.tryParse(ctrl.text.trim()) ?? 0.0;
                await provider.setCashBookAlertLimit(val);
                if (ctx.mounted) Navigator.of(ctx).pop();
              },
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text(AppStrings.cancel),
          ),
          AppPrimaryButton(
            label: 'Save Limit',
            onPressed: () async {
              final val = double.tryParse(ctrl.text.trim()) ?? 0.0;
              await provider.setCashBookAlertLimit(val);
              if (ctx.mounted) Navigator.of(ctx).pop();
            },
          ),
        ],
      ),
    ).then((_) => ctrl.dispose());
  }

  void _exportCashBookPdf(
    BuildContext context,
    ChallanProvider provider,
    List<CashBookEntry> inEntries,
    List<CashBookEntry> outEntries,
    double totalIn,
    double totalOut,
    double balance,
  ) {
    final filterLabel = _dateFilter == 'today'
        ? AppStrings.filterToday
        : (_dateFilter == 'month' ? 'This Month' : AppStrings.filterAllTime);
    final isLow = (provider.cashBookAlertLimit > 0 && balance <= provider.cashBookAlertLimit) ||
        balance < 0;

    showDialog(
      context: context,
      builder: (_) => ReportPdfPreviewDialog(
        dialogTitle: 'Cash Book (Green In | Red Out) PDF',
        fileNamePrefix: 'OM_Mavtar_CashBook',
        pdfBuilder: () => ExportService.generateCashBookPdfData(
          inEntries: inEntries,
          outEntries: outEntries,
          totalIn: totalIn,
          totalOut: totalOut,
          balance: balance,
          alertLimit: provider.cashBookAlertLimit,
          isLowBalance: isLow,
          companyName: provider.companyName,
          companyTagline: provider.companyTagline,
          filterLabel: filterLabel,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ChallanProvider>();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isDesktop = MediaQuery.of(context).size.width >= 900;

    final filteredIn = _applyFilters(provider.cashBookInEntries);
    final filteredOut = _applyFilters(provider.cashBookOutEntries);
    final totalIn = filteredIn.fold(0.0, (s, e) => s + e.amount);
    final totalOut = filteredOut.fold(0.0, (s, e) => s + e.amount);
    final balance = totalIn - totalOut;

    final overallBalance = provider.cashBookBalance;
    final alertLimit = provider.cashBookAlertLimit;
    final isLowOverall = provider.isCashBookLowBalance;
    final isLowFiltered = (alertLimit > 0 && balance <= alertLimit) || balance < 0;
    final balanceColor = isLowFiltered ? AppColors.warningAccent : AppColors.cashInGreen;

    return Scaffold(
      backgroundColor: AppColors.transparent,
      body: SingleChildScrollView(
        padding: EdgeInsets.all(isDesktop ? 24 : 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppSectionHeader(
              title: AppStrings.cashBookTitle,
              subtitle: 'Green (Cash In) vs Red (Cash Out) • Live In-Hand Balance',
              actions: [
                AppPrimaryButton(
                  label: '+ ${AppStrings.addCashIn} (Green)',
                  icon: Icons.add_circle_outline,
                  backgroundColor: AppColors.cashInGreen,
                  onPressed: () => CashBookEntryDialog.show(
                    context,
                    initialType: CashBookType.cashIn,
                  ),
                ),
                AppPrimaryButton(
                  label: '+ ${AppStrings.addCashOut} (Red)',
                  icon: Icons.remove_circle_outline,
                  backgroundColor: AppColors.warningAccent,
                  onPressed: () => CashBookEntryDialog.show(
                    context,
                    initialType: CashBookType.cashOut,
                  ),
                ),
                AppSecondaryButton(
                  label: alertLimit > 0
                      ? 'Limit: ${Formatters.currency(alertLimit)}'
                      : 'Set Alert Limit',
                  icon: Icons.notifications_active_outlined,
                  onPressed: () => _openSetAlertLimitDialog(context, provider),
                ),
                AppSecondaryButton(
                  label: 'Export PDF',
                  icon: Icons.picture_as_pdf_outlined,
                  onPressed: () => _exportCashBookPdf(
                    context,
                    provider,
                    filteredIn,
                    filteredOut,
                    totalIn,
                    totalOut,
                    balance,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            if (isLowOverall) ...[
              AppAlertBanner(
                icon: Icons.warning_amber_rounded,
                title:
                    'LOW CASH BALANCE ALERT: Current Cash Balance (${Formatters.currency(overallBalance)}) ${alertLimit > 0 ? 'is at or below your limit (${Formatters.currency(alertLimit)})' : 'is negative'}!',
                color: AppColors.warningAccent,
                backgroundColor: AppColors.warningAccent.withValues(alpha: isDark ? 0.18 : 0.10),
                borderColor: AppColors.warningAccent,
              ),
              const SizedBox(height: 16),
            ],

            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                AppKpiCard(
                  width: isDesktop ? 260 : null,
                  label: 'TOTAL CASH IN (GREEN)',
                  value: Formatters.currency(totalIn),
                  subtitle: '${filteredIn.length} entries',
                  icon: Icons.arrow_downward_rounded,
                  color: AppColors.cashInGreen,
                ),
                AppKpiCard(
                  width: isDesktop ? 260 : null,
                  label: 'TOTAL CASH OUT (RED)',
                  value: Formatters.currency(totalOut),
                  subtitle: '${filteredOut.length} entries',
                  icon: Icons.arrow_upward_rounded,
                  color: AppColors.warningAccent,
                ),
                AppKpiCard(
                  width: isDesktop ? 300 : null,
                  label: isLowFiltered ? 'TOTAL BALANCE (LOW ALERT)' : 'TOTAL BALANCE (IN HAND)',
                  value: Formatters.currency(balance),
                  subtitle: alertLimit > 0
                      ? 'Alert Limit: ${Formatters.currency(alertLimit)}'
                      : 'Green = Healthy Balance',
                  icon: Icons.account_balance_wallet,
                  color: balanceColor,
                ),
              ],
            ),
            const SizedBox(height: 16),

            AppCard(
              padding: const EdgeInsets.all(12),
              child: Wrap(
                spacing: 10,
                runSpacing: 10,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SizedBox(
                    width: isDesktop ? 320 : double.infinity,
                    child: AppSearchField(
                      controller: _searchController,
                      hintText: 'Search description, notes, or amount...',
                      currentQuery: _searchQuery,
                      onChanged: (v) => setState(() => _searchQuery = v),
                      onClear: () {
                        _searchController.clear();
                        setState(() => _searchQuery = '');
                      },
                    ),
                  ),
                  AppFilterChip(
                    label: AppStrings.filterAllTime,
                    selected: _dateFilter == 'all',
                    onSelected: (_) => setState(() => _dateFilter = 'all'),
                  ),
                  AppFilterChip(
                    label: AppStrings.filterToday,
                    selected: _dateFilter == 'today',
                    onSelected: (_) => setState(() => _dateFilter = 'today'),
                  ),
                  AppFilterChip(
                    label: 'This Month',
                    selected: _dateFilter == 'month',
                    onSelected: (_) => setState(() => _dateFilter = 'month'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            if (isDesktop)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: CashBookColumnCard(
                      title: 'GREEN — CASH IN (RECEIVED)',
                      color: AppColors.cashInGreen,
                      entries: filteredIn,
                      total: totalIn,
                      onView: (item) => _openViewDialog(context, item),
                      onEdit: (item) => CashBookEntryDialog.show(
                        context,
                        initialType: CashBookType.cashIn,
                        entryToEdit: item,
                      ),
                      onDelete: (item) => _confirmDelete(context, item),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: CashBookColumnCard(
                      title: 'RED — CASH OUT (EXPENSE / PAID)',
                      color: AppColors.warningAccent,
                      entries: filteredOut,
                      total: totalOut,
                      onView: (item) => _openViewDialog(context, item),
                      onEdit: (item) => CashBookEntryDialog.show(
                        context,
                        initialType: CashBookType.cashOut,
                        entryToEdit: item,
                      ),
                      onDelete: (item) => _confirmDelete(context, item),
                    ),
                  ),
                ],
              )
            else ...[
              CashBookColumnCard(
                title: 'GREEN — CASH IN (RECEIVED)',
                color: AppColors.cashInGreen,
                entries: filteredIn,
                total: totalIn,
                onView: (item) => _openViewDialog(context, item),
                onEdit: (item) => CashBookEntryDialog.show(
                  context,
                  initialType: CashBookType.cashIn,
                  entryToEdit: item,
                ),
                onDelete: (item) => _confirmDelete(context, item),
              ),
              const SizedBox(height: 14),
              CashBookColumnCard(
                title: 'RED — CASH OUT (EXPENSE / PAID)',
                color: AppColors.warningAccent,
                entries: filteredOut,
                total: totalOut,
                onView: (item) => _openViewDialog(context, item),
                onEdit: (item) => CashBookEntryDialog.show(
                  context,
                  initialType: CashBookType.cashOut,
                  entryToEdit: item,
                ),
                onDelete: (item) => _confirmDelete(context, item),
              ),
            ],
            const SizedBox(height: 16),

            AppCard(
              color: balanceColor.withValues(alpha: isDark ? 0.22 : 0.14),
              borderColor: balanceColor,
              borderWidth: 1.8,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    isLowFiltered ? 'TOTAL BALANCE (LOW ALERT!)' : 'TOTAL BALANCE',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: balanceColor,
                    ),
                  ),
                  Text(
                    Formatters.currency(balance),
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: balanceColor,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
