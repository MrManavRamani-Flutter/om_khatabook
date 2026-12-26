import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../constants/app_strings.dart';
import '../models/cash_book_entry.dart';
import '../models/challan_entry.dart';
import '../providers/challan_provider.dart';
import '../services/export_service.dart';
import '../services/whatsapp_share_service.dart';
import '../theme/app_colors.dart';
import '../utils/formatters.dart';
import '../widgets/app_snack_bar.dart';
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
  String? _selectedSection; // null = All Sections (Combined)
  bool _isDetailView = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  List<CashBookEntry> _applyFilters(List<CashBookEntry> entries) {
    final now = DateTime.now();
    final q = _searchQuery.trim().toLowerCase();
    return entries.where((e) {
      if (_selectedSection != null &&
          e.effectiveSection.toLowerCase() != _selectedSection!.toLowerCase()) {
        return false;
      }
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
        final matchSec = e.effectiveSection.toLowerCase().contains(q);
        if (!matchDesc && !matchNotes && !matchAmt && !matchSec) return false;
      }
      return true;
    }).toList();
  }

  Future<void> _openAddSectionDialog(
    BuildContext context,
    ChallanProvider provider,
  ) async {
    final ctrl = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        title: const Text('New Cash Book Section'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          inputFormatters: [
            DynamicCaseTextInputFormatter(provider.textCasingStyle),
          ],
          decoration: const InputDecoration(
            labelText: 'Section / Khata Name *',
            hintText: 'e.g. FACTORY, HOME, SHOP CASH',
            border: OutlineInputBorder(),
          ),
          onSubmitted: (v) => Navigator.of(ctx).pop(v.trim()),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text(AppStrings.cancel),
          ),
          AppPrimaryButton(
            label: 'Add Section',
            onPressed: () => Navigator.of(ctx).pop(ctrl.text.trim()),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (name != null && name.isNotEmpty) {
      await provider.addCashBookSection(name);
      if (mounted) {
        setState(() => _selectedSection = provider.formatCasedText(name));
      }
    }
  }

  void _openViewDialog(BuildContext context, CashBookEntry entry) {
    final isIn = entry.isCashIn;
    final color = isIn ? AppColors.cashInGreen : AppColors.warningAccent;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (ctx) => Scaffold(
          appBar: AppBar(
            leading: IconButton(
              icon: const Icon(Icons.arrow_back),
              onPressed: () => Navigator.of(ctx).pop(),
            ),
            title: Row(
              children: [
                Icon(
                  isIn ? Icons.arrow_downward_rounded : Icons.arrow_upward_rounded,
                  color: color,
                ),
                const SizedBox(width: 8),
                Text(
                  isIn ? 'Cash In (Green) Details' : 'Cash Out (Red) Details',
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            actions: [
              AppSecondaryButton(
                label: 'Share',
                icon: Icons.share_outlined,
                onPressed: () {
                  WhatsAppShareService.shareCashBookEntry(ctx, entry);
                },
              ),
              const SizedBox(width: 8),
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
              const SizedBox(width: 8),
              Padding(
                padding: const EdgeInsets.only(right: 16),
                child: AppDangerButton(
                  label: AppStrings.delete,
                  icon: Icons.delete_outline,
                  filled: true,
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    _confirmDelete(context, entry);
                  },
                ),
              ),
            ],
          ),
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 820),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AppCard(
                      padding: const EdgeInsets.all(20),
                      borderColor: color.withValues(alpha: 0.45),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: color.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: Icon(
                              isIn
                                  ? Icons.arrow_downward_rounded
                                  : Icons.arrow_upward_rounded,
                              color: color,
                              size: 28,
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  isIn ? 'CASH IN (RECEIVED)' : 'CASH OUT (EXPENSE / PAID)',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                    letterSpacing: 0.6,
                                    color: color,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  Formatters.currency(entry.amount),
                                  style: TextStyle(
                                    fontSize: 28,
                                    fontWeight: FontWeight.bold,
                                    color: color,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                Formatters.date(entry.date),
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.primary.withValues(alpha: 0.12),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  entry.effectiveSection,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.primary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    AppCard(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Transaction Information',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const Divider(height: 24),
                          AppInfoRow(
                            label: 'Date',
                            value: Formatters.date(entry.date),
                            labelWidth: 140,
                          ),
                          AppInfoRow(
                            label: 'Section / Khata',
                            value: entry.effectiveSection,
                            labelWidth: 140,
                          ),
                          AppInfoRow(
                            label: 'Description',
                            value: entry.description,
                            labelWidth: 140,
                          ),
                          AppInfoRow(
                            label: 'Amount',
                            value: Formatters.currency(entry.amount),
                            labelWidth: 140,
                          ),
                          AppInfoRow(
                            label: 'Notes / Remarks',
                            value: entry.notes.trim().isNotEmpty ? entry.notes : '-',
                            labelWidth: 140,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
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
              title: _isDetailView && _selectedSection != null
                  ? '${AppStrings.cashBookTitle} • $_selectedSection'
                  : AppStrings.cashBookTitle,
              subtitle: _isDetailView && _selectedSection != null
                  ? 'Section Detail View • Green (Cash In) vs Red (Cash Out)'
                  : 'Green (Cash In) vs Red (Cash Out) • Live In-Hand Balance',
              actions: [
                if (_isDetailView)
                  AppSecondaryButton(
                    label: 'All Sections',
                    icon: Icons.arrow_back,
                    onPressed: () => setState(() {
                      _isDetailView = false;
                      _selectedSection = null;
                    }),
                  ),
                AppPrimaryButton(
                  label: '+ ${AppStrings.addCashIn} (Green)',
                  icon: Icons.add_circle_outline,
                  backgroundColor: AppColors.cashInGreen,
                  onPressed: () => CashBookEntryDialog.show(
                    context,
                    initialType: CashBookType.cashIn,
                    initialSection: _selectedSection,
                  ),
                ),
                AppPrimaryButton(
                  label: '+ ${AppStrings.addCashOut} (Red)',
                  icon: Icons.remove_circle_outline,
                  backgroundColor: AppColors.warningAccent,
                  onPressed: () => CashBookEntryDialog.show(
                    context,
                    initialType: CashBookType.cashOut,
                    initialSection: _selectedSection,
                  ),
                ),
                AppSecondaryButton(
                  label: '+ Section',
                  icon: Icons.create_new_folder_outlined,
                  onPressed: () => _openAddSectionDialog(context, provider),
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

            // SECTION-WISE SEPARATE CASH SUMMARY (GREEN | RED | BLUE | + | VIEW)
            if (!_isDetailView) ...[
              _buildSectionSplitCard(context, provider, isDark),
              const SizedBox(height: 16),
            ],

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
                      onShare: (item) =>
                          WhatsAppShareService.shareCashBookEntry(context, item),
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
                      onShare: (item) =>
                          WhatsAppShareService.shareCashBookEntry(context, item),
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
                onShare: (item) =>
                    WhatsAppShareService.shareCashBookEntry(context, item),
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
                onShare: (item) =>
                    WhatsAppShareService.shareCashBookEntry(context, item),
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

  Widget _buildSectionSplitCard(
    BuildContext context,
    ChallanProvider provider,
    bool isDark,
  ) {
    final summaries = provider.cashBookSectionSummaries;
    final grandIn = summaries.fold<double>(0.0, (s, e) => s + e.totalIn);
    final grandOut = summaries.fold<double>(0.0, (s, e) => s + e.totalOut);
    final grandBal = grandIn - grandOut;

    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.account_tree_outlined, size: 17, color: AppColors.primary),
                  const SizedBox(width: 6),
                  const Text(
                    'Section-Wise Cash Split (Green | Red | Blue)',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                  ),
                ],
              ),
              AppFilterChip(
                label: 'All Sections (${summaries.length})',
                selected: _selectedSection == null,
                onSelected: (_) => setState(() => _selectedSection = null),
              ),
              for (final s in summaries)
                AppFilterChip(
                  label: '${s.sectionName} (${Formatters.currency(s.balance)})',
                  selected: _selectedSection?.toLowerCase() ==
                      s.sectionName.toLowerCase(),
                  onSelected: (_) => setState(() {
                    _selectedSection = _selectedSection?.toLowerCase() ==
                            s.sectionName.toLowerCase()
                        ? null
                        : s.sectionName;
                  }),
                ),
              if (provider.deletedCashBookSections.isNotEmpty)
                AppSecondaryButton(
                  label:
                      'Restore Sections (${provider.deletedCashBookSections.length})',
                  icon: Icons.restore_from_trash_outlined,
                  onPressed: () =>
                      _openDeletedSectionsDialog(context, provider),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(
              color: AppColors.tableHeaderBg(isDark),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                const Expanded(
                  flex: 2,
                  child: Text(
                    'SECTION / KHATA',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                  ),
                ),
                const Expanded(
                  flex: 3,
                  child: Text(
                    'GREEN (CASH IN • LAST)',
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: AppColors.cashInGreen,
                    ),
                  ),
                ),
                const Expanded(
                  flex: 3,
                  child: Text(
                    'RED (CASH OUT • LAST)',
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: AppColors.warningAccent,
                    ),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Text(
                    'BLUE (TOTAL BALANCE)',
                    textAlign: TextAlign.right,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: AppColors.primary,
                    ),
                  ),
                ),
                const SizedBox(width: 136),
              ],
            ),
          ),
          for (final s in summaries)
            InkWell(
              onTap: () => setState(() {
                _selectedSection = _selectedSection?.toLowerCase() ==
                        s.sectionName.toLowerCase()
                    ? null
                    : s.sectionName;
              }),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: _selectedSection?.toLowerCase() ==
                          s.sectionName.toLowerCase()
                      ? AppColors.primary.withValues(alpha: 0.08)
                      : null,
                  border: Border(
                    bottom: BorderSide(
                      color: AppColors.dividerLine(context, alpha: 0.14),
                    ),
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            s.sectionName,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            '${s.entryCount} entries',
                            style: TextStyle(
                              fontSize: 10.5,
                              color: AppColors.mutedBodyText(context),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      flex: 3,
                      child: Container(
                        margin: const EdgeInsets.symmetric(horizontal: 4),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 5),
                        decoration: BoxDecoration(
                          color: AppColors.cashInGreen
                              .withValues(alpha: isDark ? 0.14 : 0.08),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: AppColors.cashInGreen.withValues(alpha: 0.35),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              Formatters.currency(s.totalIn),
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.bold,
                                color: AppColors.cashInGreen,
                              ),
                            ),
                            Text(
                              s.lastInEntry != null
                                  ? 'Last: ${Formatters.shortDate(s.lastInEntry!.date)} • ${Formatters.currency(s.lastInEntry!.amount)} (${s.lastInEntry!.description})'
                                  : 'No Cash In yet',
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 10.5,
                                color: AppColors.mutedBodyText(context),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 3,
                      child: Container(
                        margin: const EdgeInsets.symmetric(horizontal: 4),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 5),
                        decoration: BoxDecoration(
                          color: AppColors.warningAccent
                              .withValues(alpha: isDark ? 0.14 : 0.08),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: AppColors.warningAccent
                                .withValues(alpha: 0.35),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              Formatters.currency(s.totalOut),
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.bold,
                                color: AppColors.warningAccent,
                              ),
                            ),
                            Text(
                              s.lastOutEntry != null
                                  ? 'Last: ${Formatters.shortDate(s.lastOutEntry!.date)} • ${Formatters.currency(s.lastOutEntry!.amount)} (${s.lastOutEntry!.description})'
                                  : 'No Cash Out yet',
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 10.5,
                                color: AppColors.mutedBodyText(context),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 2,
                      child: Container(
                        margin: const EdgeInsets.only(left: 4),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 8),
                        decoration: BoxDecoration(
                          color: AppColors.primary
                              .withValues(alpha: isDark ? 0.16 : 0.09),
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: AppColors.primary.withValues(alpha: 0.4),
                          ),
                        ),
                        child: Text(
                          Formatters.currency(s.balance),
                          textAlign: TextAlign.right,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 136,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          IconButton(
                            tooltip: 'Share ${s.sectionName} (WhatsApp / Telegram / SMS)',
                            icon: const Icon(
                              Icons.share_outlined,
                              size: 17,
                              color: AppColors.cashInGreen,
                            ),
                            style: IconButton.styleFrom(
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              minimumSize: const Size(28, 28),
                              padding: const EdgeInsets.all(4),
                            ),
                            onPressed: () => WhatsAppShareService.shareCashBookSection(
                              context,
                              sectionName: s.sectionName,
                              totalIn: s.totalIn,
                              totalOut: s.totalOut,
                              balance: s.balance,
                              lastDate: s.lastOutEntry?.date ?? s.lastInEntry?.date,
                            ),
                          ),
                          PopupMenuButton<CashBookType>(
                            tooltip: 'Add Green / Red Entry to ${s.sectionName}',
                            padding: EdgeInsets.zero,
                            icon: Icon(
                              Icons.add_box_outlined,
                              size: 18,
                              color: AppColors.primary,
                            ),
                            onSelected: (type) => CashBookEntryDialog.show(
                              context,
                              initialType: type,
                              initialSection: s.sectionName,
                            ),
                            itemBuilder: (_) => [
                              const PopupMenuItem(
                                value: CashBookType.cashIn,
                                child: Row(
                                  children: [
                                    Icon(Icons.add_circle_outline,
                                        size: 16,
                                        color: AppColors.cashInGreen),
                                    SizedBox(width: 8),
                                    Text('Add Cash In (Green)',
                                        style: TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w600,
                                            color: AppColors.cashInGreen)),
                                  ],
                                ),
                              ),
                              const PopupMenuItem(
                                value: CashBookType.cashOut,
                                child: Row(
                                  children: [
                                    Icon(Icons.remove_circle_outline,
                                        size: 16,
                                        color: AppColors.warningAccent),
                                    SizedBox(width: 8),
                                    Text('Add Cash Out (Red)',
                                        style: TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.w600,
                                            color: AppColors.warningAccent)),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          IconButton(
                            tooltip: 'View ${s.sectionName} Detail',
                            icon: const Icon(Icons.visibility_outlined, size: 17),
                            style: IconButton.styleFrom(
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              minimumSize: const Size(28, 28),
                              padding: const EdgeInsets.all(4),
                            ),
                            onPressed: () => setState(() {
                              _selectedSection = s.sectionName;
                              _isDetailView = true;
                            }),
                          ),
                          if (summaries.length > 1)
                            IconButton(
                              tooltip: 'Delete ${s.sectionName} Section',
                              icon: const Icon(
                                Icons.delete_outline,
                                size: 17,
                                color: AppColors.warningText,
                              ),
                              style: IconButton.styleFrom(
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                minimumSize: const Size(28, 28),
                                padding: const EdgeInsets.all(4),
                              ),
                              onPressed: () => _confirmDeleteSection(
                                context,
                                provider,
                                s.sectionName,
                                s.entryCount,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          if (summaries.length > 1)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              color: AppColors.primary.withValues(alpha: 0.06),
              child: Row(
                children: [
                  const Expanded(
                    flex: 2,
                    child: Text(
                      'ALL SECTIONS TOTAL',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                    ),
                  ),
                  Expanded(
                    flex: 3,
                    child: Text(
                      Formatters.currency(grandIn),
                      textAlign: TextAlign.right,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: AppColors.cashInGreen,
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 3,
                    child: Text(
                      Formatters.currency(grandOut),
                      textAlign: TextAlign.right,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: AppColors.warningAccent,
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 2,
                    child: Text(
                      Formatters.currency(grandBal),
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.bold,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 136),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _confirmDeleteSection(
    BuildContext context,
    ChallanProvider provider,
    String sectionName,
    int entryCount,
  ) async {
    final confirmed = await promptPasswordConfirmation(
      context,
      title: 'Delete Section "$sectionName"',
      message:
          'Enter password to delete section "$sectionName" ($entryCount entries). You can restore it anytime from Restore Sections.',
      actionLabel: AppStrings.delete,
      icon: Icons.delete_outline,
      iconColor: AppColors.warningText,
    );
    if (!confirmed || !context.mounted) return;
    await provider.deleteCashBookSection(sectionName);
    if (mounted &&
        _selectedSection?.toLowerCase() == sectionName.toLowerCase()) {
      setState(() {
        _selectedSection = null;
        _isDetailView = false;
      });
    }
    if (context.mounted) {
      AppSnackBar.show(
        context,
        message: 'Section "$sectionName" moved to Restore Sections.',
        icon: Icons.restore_from_trash_outlined,
        backgroundColor: AppColors.warningAccent,
      );
    }
  }

  void _openDeletedSectionsDialog(
    BuildContext context,
    ChallanProvider provider,
  ) {
    showDialog(
      context: context,
      builder: (ctx) => Consumer<ChallanProvider>(
        builder: (c, prov, _) {
          final deleted = prov.deletedCashBookSections;
          return AlertDialog(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            title: const Row(
              children: [
                Icon(Icons.restore_from_trash_outlined,
                    color: AppColors.cashInGreen),
                SizedBox(width: 8),
                Text(
                  'Deleted Cash Book Sections',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ],
            ),
            content: SizedBox(
              width: 480,
              child: deleted.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.all(16),
                      child: Text('No deleted sections in trash.'),
                    )
                  : ConstrainedBox(
                      constraints: const BoxConstraints(maxHeight: 360),
                      child: SingleChildScrollView(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            for (int idx = 0; idx < deleted.length; idx++) ...[
                              if (idx > 0) const Divider(height: 1),
                              Builder(
                                builder: (_) {
                                  final item = deleted[idx];
                                  return ListTile(
                                    dense: true,
                                    title: Text(
                                      item.sectionName,
                                      style: const TextStyle(
                                          fontWeight: FontWeight.bold),
                                    ),
                                    subtitle: Text(
                                      '${item.entries.length} entries • Deleted ${Formatters.shortDate(item.deletedAt)}',
                                      style: const TextStyle(fontSize: 11.5),
                                    ),
                                    trailing: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        AppPrimaryButton(
                                          label: 'Restore',
                                          icon: Icons.restore,
                                          backgroundColor: AppColors.cashInGreen,
                                          onPressed: () async {
                                            await prov.restoreCashBookSection(
                                                item.sectionName);
                                            if (ctx.mounted &&
                                                prov.deletedCashBookSections
                                                    .isEmpty) {
                                              Navigator.of(ctx).pop();
                                            }
                                          },
                                        ),
                                        const SizedBox(width: 6),
                                        IconButton(
                                          tooltip: 'Delete Forever',
                                          icon: const Icon(Icons.delete_forever,
                                              color: AppColors.warningText,
                                              size: 18),
                                          onPressed: () async {
                                            final ok =
                                                await promptPasswordConfirmation(
                                              ctx,
                                              title: 'Delete Forever',
                                              message:
                                                  'Permanently erase "${item.sectionName}" (${item.entries.length} entries)? This cannot be undone.',
                                              actionLabel: 'Delete Forever',
                                              icon: Icons.delete_forever,
                                              iconColor: AppColors.warningText,
                                            );
                                            if (!ok) return;
                                            await prov
                                                .permanentlyDeleteCashBookSection(
                                                    item.sectionName);
                                          },
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text(AppStrings.close),
              ),
            ],
          );
        },
      ),
    );
  }
}
