import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/challan_entry.dart';
import '../models/party.dart';
import '../providers/auth_provider.dart';
import '../providers/challan_provider.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/add_edit_challan_dialog.dart';
import '../widgets/app_snack_bar.dart';
import '../widgets/export_report_dialog.dart';
import '../widgets/invoice_preview_dialog.dart';
import '../widgets/password_confirmation_dialog.dart';
import '../widgets/selectable_table_row.dart';
import '../widgets/view_challan_dialog.dart';

class ChallanListView extends StatefulWidget {
  const ChallanListView({super.key});

  @override
  State<ChallanListView> createState() => _ChallanListViewState();
}

class _ChallanListViewState extends State<ChallanListView> {
  int? _selectedRowIndex = 0;
  int _currentPage = 0;
  int _pageSize = -1; // -1 = All (full scroll), or 50 / 100
  bool _overdueExpanded = false;
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _openAddDialog(BuildContext context) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const AddEditChallanDialog(),
    );
  }

  void _openViewDialog(BuildContext context, ChallanEntry entry) {
    showDialog(
      context: context,
      builder: (_) => ViewChallanDialog(entry: entry),
    );
  }

  void _openInvoiceDialog(BuildContext context, ChallanEntry entry) {
    final provider = context.read<ChallanProvider>();
    Party? party;
    try {
      party = provider.parties.firstWhere(
        (p) =>
            p.id == entry.partyId ||
            p.name.trim().toUpperCase() == entry.partyName.trim().toUpperCase(),
      );
    } catch (_) {
      party = null;
    }

    showDialog(
      context: context,
      builder: (_) => InvoicePreviewDialog(
        entry: entry,
        party: party,
      ),
    );
  }

  void _openEditDialog(BuildContext context, ChallanEntry entry) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => AddEditChallanDialog(entryToEdit: entry),
    );
  }

  void _openExportDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (_) => const ExportReportDialog(),
    );
  }

  void _showMultiPartyDialog(BuildContext context, ChallanProvider provider) {
    final parties = provider.parties;
    final selectedIds = Set<String>.from(provider.selectedPartyIds);

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Select Multiple Parties'),
          content: SizedBox(
            width: 480,
            height: 380,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('${selectedIds.length} of ${parties.length} Selected'),
                    Row(
                      children: [
                        TextButton(
                          onPressed: () {
                            setDialogState(() {
                              selectedIds.addAll(parties.map((p) => p.id));
                            });
                          },
                          child: const Text('Select All'),
                        ),
                        TextButton(
                          onPressed: () {
                            setDialogState(() {
                              selectedIds.clear();
                            });
                          },
                          child: const Text('Clear All'),
                        ),
                      ],
                    ),
                  ],
                ),
                const Divider(),
                Expanded(
                  child: ListView.builder(
                    itemCount: parties.length,
                    itemBuilder: (ctx, index) {
                      final p = parties[index];
                      final isChecked = selectedIds.contains(p.id);
                      return CheckboxListTile(
                        dense: true,
                        title: Text(p.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                        subtitle: Text(p.phone.isNotEmpty ? p.phone : p.address),
                        value: isChecked,
                        onChanged: (val) {
                          setDialogState(() {
                            if (val == true) {
                              selectedIds.add(p.id);
                            } else {
                              selectedIds.remove(p.id);
                            }
                          });
                        },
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
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
              ),
              onPressed: () {
                provider.setSelectedPartyIds(selectedIds);
                Navigator.of(ctx).pop();
              },
              child: const Text('Apply Filter'),
            ),
          ],
        ),
      ),
    );
  }

  void _showMonthPicker(BuildContext context, ChallanProvider provider) {
    int selectedMonth = provider.selectedMonth ?? DateTime.now().month;
    int selectedYear = provider.selectedYear ?? DateTime.now().year;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Filter by Month & Year'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Select Month:'),
              const SizedBox(height: 6),
              DropdownButtonFormField<int>(
                initialValue: selectedMonth,
                decoration: const InputDecoration(isDense: true),
                items: List.generate(12, (index) {
                  final m = index + 1;
                  return DropdownMenuItem(
                    value: m,
                    child: Text(DateFormat('MMMM').format(DateTime(2026, m))),
                  );
                }),
                onChanged: (val) {
                  if (val != null) setDialogState(() => selectedMonth = val);
                },
              ),
              const SizedBox(height: 14),
              const Text('Select Year:'),
              const SizedBox(height: 6),
              DropdownButtonFormField<int>(
                initialValue: selectedYear,
                decoration: const InputDecoration(isDense: true),
                items: [2024, 2025, 2026, 2027].map((y) {
                  return DropdownMenuItem(value: y, child: Text('$y'));
                }).toList(),
                onChanged: (val) {
                  if (val != null) setDialogState(() => selectedYear = val);
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
              ),
              onPressed: () {
                provider.setMonthlyFilter(selectedMonth, selectedYear);
                Navigator.of(ctx).pop();
              },
              child: const Text('Apply Month Filter'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showCustomDateRangePicker(BuildContext context, ChallanProvider provider) async {
    final now = DateTime.now();
    final initialStart = provider.customStartDate ?? now.subtract(const Duration(days: 30));
    final initialEnd = provider.customEndDate ?? now;

    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
      initialDateRange: DateTimeRange(
        start: initialStart.isBefore(DateTime(2020)) ? DateTime(2020) : initialStart,
        end: initialEnd.isAfter(DateTime(2035)) ? DateTime(2035) : initialEnd,
      ),
      helpText: 'Select Date Range (From - To)',
      cancelText: 'Cancel',
      confirmText: 'Apply Filter',
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: Theme.of(context).colorScheme.copyWith(
              primary: provider.primaryColor,
              onPrimary: Colors.white,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      provider.setDateFilter('custom', start: picked.start, end: picked.end);
    }
  }

  Future<void> _confirmDelete(BuildContext context, ChallanEntry entry) async {
    final confirmed = await promptPasswordConfirmation(
      context,
      title: 'Confirm Move to Recycle Bin',
      message: 'Enter password to move Challan #${entry.challanNo} to Recycle Bin.',
      actionLabel: 'Move to Bin',
      icon: Icons.delete_outline,
      iconColor: AppColors.warningText,
    );

    if (!confirmed || !context.mounted) return;

    context.read<ChallanProvider>().moveToBinChallan(entry.id);
    AppSnackBar.showRecycleBinSnackBar(
      context,
      message: 'Challan #${entry.challanNo} moved to Recycle Bin',
      onUndo: () => context.read<ChallanProvider>().restoreChallan(entry.id),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ChallanProvider>();
    final auth = context.watch<AuthProvider>();
    final entries = provider.filteredChallans;
    final parties = provider.parties;
    final screenWidth = MediaQuery.of(context).size.width;
    final isMobile = screenWidth < 768;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SingleChildScrollView(
        padding: EdgeInsets.all(isMobile ? 12 : 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // TOP HEADER WITH PRIMARY ACTIONS (RESPONSIVE)
            if (isMobile)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Challan & Billing Ledger',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      letterSpacing: -0.5,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Track challans, GST billing & payments',
                    style: TextStyle(
                      fontSize: 11.5,
                      color: Theme.of(context)
                          .textTheme
                          .bodySmall
                          ?.color
                          ?.withValues(alpha: 0.7),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _openExportDialog(context),
                          icon: Icon(Icons.picture_as_pdf, color: AppColors.primary, size: 16),
                          label: const Text('Export PDF/Excel', style: TextStyle(fontSize: 12)),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            side: BorderSide(color: AppColors.primary),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () => _openAddDialog(context),
                          icon: const Icon(Icons.add_circle, size: 18),
                          label: const Text('Add Entry', style: TextStyle(fontSize: 12)),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              )
            else
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Challan & Billing Ledger',
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            letterSpacing: -0.5,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Track challans, GST billing & payments',
                          style: TextStyle(
                            fontSize: 13,
                            color: Theme.of(context)
                                .textTheme
                                .bodySmall
                                ?.color
                                ?.withValues(alpha: 0.7),
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 16),
                  Row(
                    children: [
                      if (auth.canExportReports)
                        OutlinedButton.icon(
                          onPressed: () => _openExportDialog(context),
                          icon: Icon(Icons.picture_as_pdf, color: AppColors.primary, size: 18),
                          label: const Text('Generate PDF / Excel'),
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                            side: BorderSide(color: AppColors.primary),
                          ),
                        ),
                      if (auth.canExportReports && auth.canCreateChallan)
                        const SizedBox(width: 10),
                      if (auth.canCreateChallan)
                        ElevatedButton.icon(
                          onPressed: () => _openAddDialog(context),
                          icon: const Icon(Icons.add_circle, size: 20),
                          label: const Text('Add Challan Entry'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            const SizedBox(height: 18),

            // 4 SUMMARY KPI CARDS
            LayoutBuilder(
              builder: (context, constraints) {
                final isWide = constraints.maxWidth > 900;
                final crossCount = isWide ? 4 : 2;

                return GridView.count(
                  crossAxisCount: crossCount,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                  childAspectRatio: isWide ? 1.7 : (constraints.maxWidth < 450 ? 1.55 : 2.0),
                  children: [
                    _buildKpiCard(
                      context,
                      title: 'TOTAL CHALLAN AMOUNT',
                      amount: Formatters.currency(provider.totalChallanAmount),
                      icon: Icons.receipt_long,
                      color: AppColors.primary,
                      bgColor: AppColors.primary.withValues(alpha: 0.12),
                    ),
                    _buildKpiCard(
                      context,
                      title: 'TOTAL PAID AMOUNT',
                      amount: Formatters.currency(provider.totalPaidAmount),
                      icon: Icons.payments_outlined,
                      color: const Color(0xFF0284C7),
                      bgColor: const Color(0xFFE0F2FE),
                    ),
                    _buildKpiCard(
                      context,
                      title: 'TOTAL GST AMOUNT',
                      amount: Formatters.currency(provider.totalGstAmount),
                      icon: Icons.calculate,
                      color: const Color(0xFF7C3AED),
                      bgColor: const Color(0xFFEDE9FE),
                    ),
                    _buildKpiCard(
                      context,
                      title: 'UNPAID / WARNING',
                      amount: Formatters.currency(provider.totalUnpaidAmount),
                      subtitle: '${provider.unpaidWarningCount} Pending Action',
                      icon: Icons.warning_rounded,
                      color: AppColors.warningText,
                      bgColor: AppColors.warningBgLight,
                      isWarning: provider.unpaidWarningCount > 0,
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 10),

            // OVERDUE PAYMENT WARNING ALERT BANNER (COMPACT & COLLAPSIBLE)
            if (provider.overdueChallans.isNotEmpty) ...[
              _buildOverdueWarningBanner(context, provider, isMobile),
              const SizedBox(height: 10),
            ],

            // FILTERS & SEARCH TOOLBAR
            Card(
              child: Padding(
                padding: EdgeInsets.all(isMobile ? 12 : 16),
                child: Column(
                  children: [
                    // ROW 1: SEARCH, PARTY DROPDOWN, MULTI-PARTY BUTTON, PAYMENT OPTION, RESET (RESPONSIVE)
                    if (isMobile) ...[
                      // COMPACT MOBILE SEARCH + FILTER SHEET TRIGGER
                      Builder(
                        builder: (ctx) {
                          int activeFilterCount = 0;
                          if (provider.selectedPartyIds.isNotEmpty) activeFilterCount++;
                          if (provider.paymentOptionFilter != null) activeFilterCount++;
                          if (provider.statusFilter != null && provider.statusFilter != 'all') activeFilterCount++;
                          if (provider.dateFilter != 'all') activeFilterCount++;

                          return Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  decoration: InputDecoration(
                                    hintText: 'Search Challan, Party, GST...',
                                    prefixIcon: const Icon(Icons.search, size: 18),
                                    isDense: true,
                                    contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                                    suffixIcon: provider.searchQuery.isNotEmpty
                                        ? IconButton(
                                            icon: const Icon(Icons.clear, size: 16),
                                            onPressed: () {
                                              _searchController.clear();
                                              provider.setSearchQuery('');
                                            },
                                          )
                                        : null,
                                  ),
                                  controller: _searchController,
                                  onChanged: (val) => provider.setSearchQuery(val),
                                ),
                              ),
                              const SizedBox(width: 8),
                              FilledButton.tonalIcon(
                                onPressed: () => _showMobileFilterSheet(context, provider),
                                icon: const Icon(Icons.tune_rounded, size: 17),
                                label: Text(
                                  activeFilterCount > 0 ? 'Filters ($activeFilterCount)' : 'Filters',
                                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                                ),
                                style: FilledButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                                  backgroundColor: activeFilterCount > 0
                                      ? AppColors.primary.withValues(alpha: 0.16)
                                      : null,
                                  foregroundColor: activeFilterCount > 0 ? AppColors.primary : null,
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                ),
                              ),
                              if (activeFilterCount > 0 || provider.searchQuery.isNotEmpty) ...[
                                const SizedBox(width: 6),
                                IconButton.filledTonal(
                                  tooltip: 'Reset Filters',
                                  icon: const Icon(Icons.filter_alt_off, size: 18),
                                  onPressed: () {
                                    _searchController.clear();
                                    provider.resetFilters();
                                  },
                                ),
                              ],
                            ],
                          );
                        },
                      ),
                    ] else ...[
                      // DESKTOP HORIZONTAL ROW
                      Row(
                        children: [
                          // SEARCH
                          Expanded(
                            flex: 4,
                            child: SearchTableArrowWrapper(
                              itemCount: provider.filteredChallans.length,
                              selectedIndex: _selectedRowIndex,
                              onSelectIndex: (idx) => setState(() => _selectedRowIndex = idx),
                              onClear: () {
                                _searchController.clear();
                                setState(() => _selectedRowIndex = null);
                                provider.setSearchQuery('');
                              },
                              child: TextField(
                                decoration: InputDecoration(
                                  hintText: 'Search by Challan No, Party, GST Bill, or Cheque...',
                                  prefixIcon: const Icon(Icons.search, size: 20),
                                  isDense: true,
                                  suffixIcon: provider.searchQuery.isNotEmpty
                                      ? IconButton(
                                          icon: const Icon(Icons.clear, size: 18),
                                          onPressed: () {
                                            _searchController.clear();
                                            setState(() => _selectedRowIndex = null);
                                            provider.setSearchQuery('');
                                          },
                                        )
                                      : null,
                                ),
                                controller: _searchController,
                                onChanged: (val) {
                                  if (_selectedRowIndex != null) {
                                    setState(() => _selectedRowIndex = null);
                                  }
                                  provider.setSearchQuery(val);
                                },
                                onSubmitted: (_) {
                                  final list = provider.filteredChallans;
                                  if (_selectedRowIndex != null &&
                                      _selectedRowIndex! >= 0 &&
                                      _selectedRowIndex! < list.length) {
                                    _openViewDialog(context, list[_selectedRowIndex!]);
                                  }
                                },
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),

                          // PARTY DROPDOWN (SINGLE / ALL)
                          Expanded(
                            flex: 3,
                            child: DropdownButtonFormField<String?>(
                              initialValue: provider.selectedSinglePartyId,
                              isExpanded: true,
                              decoration: InputDecoration(
                                labelText: provider.selectedPartyIds.length > 1
                                    ? '${provider.selectedPartyIds.length} Parties Selected'
                                    : 'Party Filter',
                                isDense: true,
                                prefixIcon: const Icon(Icons.business, size: 18),
                              ),
                              items: [
                                const DropdownMenuItem(value: null, child: Text('All Parties')),
                                ...parties.map((p) => DropdownMenuItem(
                                      value: p.id,
                                      child: Text(p.name, overflow: TextOverflow.ellipsis),
                                    )),
                              ],
                              onChanged: (val) => provider.setSelectedPartyId(val),
                            ),
                          ),
                          const SizedBox(width: 8),

                          // MULTI-PARTY SELECTION BUTTON
                          OutlinedButton.icon(
                            onPressed: () => _showMultiPartyDialog(context, provider),
                            icon: const Icon(Icons.checklist, size: 16),
                            label: Text(
                              provider.selectedPartyIds.length > 1
                                  ? '${provider.selectedPartyIds.length} Selected'
                                  : 'Multi-Party',
                              style: const TextStyle(fontSize: 12),
                            ),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 15),
                              side: BorderSide(
                                color: provider.selectedPartyIds.length > 1
                                    ? AppColors.primary
                                    : Theme.of(context).dividerColor.withValues(alpha: 0.3),
                              ),
                              backgroundColor: provider.selectedPartyIds.length > 1
                                  ? AppColors.primary.withValues(alpha: 0.1)
                                  : null,
                            ),
                          ),
                          const SizedBox(width: 12),

                          // PAYMENT OPTION FILTER
                          Expanded(
                            flex: 3,
                            child: DropdownButtonFormField<PaymentOption?>(
                              initialValue: provider.paymentOptionFilter,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: 'Payment Option',
                                isDense: true,
                              ),
                              items: const [
                                DropdownMenuItem(value: null, child: Text('All Modes')),
                                DropdownMenuItem(value: PaymentOption.cash, child: Text('Cash Only')),
                                DropdownMenuItem(value: PaymentOption.cheque, child: Text('Cheque Only')),
                              ],
                              onChanged: (val) => provider.setPaymentOptionFilter(val),
                            ),
                          ),
                          const SizedBox(width: 12),

                          // RESET FILTERS
                          IconButton.filledTonal(
                            tooltip: 'Reset All Filters',
                            icon: const Icon(Icons.filter_alt_off, size: 18),
                            onPressed: () => provider.resetFilters(),
                          ),
                        ],
                      ),
                    ],
                    if (!isMobile) ...[
                      const SizedBox(height: 12),

                      // ROW 2: STATUS FILTER, PERIOD FILTER, MONTH PICKER, SORT ASC/DESC (NO HORIZONTAL SCROLL)
                      Wrap(
                      spacing: 8,
                      runSpacing: 10,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        // STATUS CHIPS
                        const Text(
                          'Status: ',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: Colors.grey,
                          ),
                        ),
                        _buildStatusChip(context, provider, 'all', 'All'),
                        _buildStatusChip(context, provider, 'paid', 'Paid', color: AppColors.successText),
                        _buildStatusChip(context, provider, 'unpaid', 'Unpaid Warning', color: AppColors.warningText),
                        if (provider.overdueCount > 0)
                          _buildStatusChip(
                            context,
                            provider,
                            'overdue',
                            'Overdue (${provider.overdueCount}) 🚨',
                            color: const Color(0xFFDC2626),
                          ),
                        _buildStatusChip(context, provider, 'bounced', 'Bounced', color: AppColors.warningText),

                        const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 4),
                          child: Text('•', style: TextStyle(color: Colors.grey, fontWeight: FontWeight.bold)),
                        ),

                        // PERIOD CHIPS
                        const Text(
                          'Period: ',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: Colors.grey,
                          ),
                        ),
                        _buildDateChip(context, provider, 'all', 'All Time'),
                        _buildDateChip(context, provider, 'today', 'Today'),
                        _buildDateChip(context, provider, 'week', 'Last 7 Days'),
                        _buildDateChip(context, provider, 'month', 'Last 30 Days'),

                        // DEDICATED MONTH PICKER BUTTON
                        ActionChip(
                          avatar: Icon(Icons.calendar_month, size: 16, color: AppColors.primary),
                          label: Text(
                            provider.dateFilter == 'monthly_picker' && provider.selectedMonth != null
                                ? 'Month: ${DateFormat('MMM yyyy').format(DateTime(provider.selectedYear!, provider.selectedMonth!))}'
                                : 'Pick Month...',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: provider.dateFilter == 'monthly_picker'
                                  ? FontWeight.bold
                                  : FontWeight.normal,
                              color: provider.dateFilter == 'monthly_picker' ? AppColors.primary : null,
                            ),
                          ),
                          backgroundColor: provider.dateFilter == 'monthly_picker'
                              ? AppColors.primary.withValues(alpha: 0.15)
                              : null,
                          onPressed: () => _showMonthPicker(context, provider),
                        ),

                        // CUSTOM DATE RANGE (FROM - TO)
                        ActionChip(
                          avatar: Icon(
                            Icons.date_range,
                            size: 16,
                            color: provider.dateFilter == 'custom' ? AppColors.primary : Colors.grey,
                          ),
                          label: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                provider.dateFilter == 'custom' &&
                                        provider.customStartDate != null &&
                                        provider.customEndDate != null
                                    ? 'From: ${DateFormat('dd/MM/yy').format(provider.customStartDate!)} To: ${DateFormat('dd/MM/yy').format(provider.customEndDate!)}'
                                    : 'From - To Date...',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: provider.dateFilter == 'custom'
                                      ? FontWeight.bold
                                      : FontWeight.normal,
                                  color: provider.dateFilter == 'custom' ? AppColors.primary : null,
                                ),
                              ),
                              if (provider.dateFilter == 'custom') ...[
                                const SizedBox(width: 4),
                                InkWell(
                                  onTap: () => provider.setDateFilter('all'),
                                  child: Icon(Icons.close, size: 14, color: AppColors.primary),
                                ),
                              ],
                            ],
                          ),
                          backgroundColor: provider.dateFilter == 'custom'
                              ? AppColors.primary.withValues(alpha: 0.15)
                              : null,
                          onPressed: () => _showCustomDateRangePicker(context, provider),
                        ),

                        const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 4),
                          child: Text('•', style: TextStyle(color: Colors.grey, fontWeight: FontWeight.bold)),
                        ),

                        // DATE SORT TOGGLE
                        ActionChip(
                          avatar: Icon(
                            provider.sortField == ChallanSortField.date
                                ? (provider.sortAscending ? Icons.arrow_upward : Icons.arrow_downward)
                                : Icons.calendar_today,
                            size: 15,
                            color: provider.sortField == ChallanSortField.date ? AppColors.primary : Colors.grey,
                          ),
                          label: Text(
                            provider.sortField == ChallanSortField.date
                                ? (provider.sortAscending ? 'Date: Oldest ↑' : 'Date: Newest ↓')
                                : 'Date Wise',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: provider.sortField == ChallanSortField.date ? FontWeight.bold : FontWeight.normal,
                              color: provider.sortField == ChallanSortField.date ? AppColors.primary : null,
                            ),
                          ),
                          backgroundColor: provider.sortField == ChallanSortField.date
                              ? AppColors.primary.withValues(alpha: 0.15)
                              : null,
                          onPressed: () => provider.setSortField(ChallanSortField.date),
                        ),

                        const SizedBox(width: 6),

                        // CHALLAN NO SORT TOGGLE
                        ActionChip(
                          avatar: Icon(
                            provider.sortField == ChallanSortField.challanNo
                                ? (provider.sortAscending ? Icons.arrow_upward : Icons.arrow_downward)
                                : Icons.tag,
                            size: 15,
                            color: provider.sortField == ChallanSortField.challanNo ? AppColors.primary : Colors.grey,
                          ),
                          label: Text(
                            provider.sortField == ChallanSortField.challanNo
                                ? (provider.sortAscending ? 'Challan #: 1→9 ↑' : 'Challan #: 9→1 ↓')
                                : 'Challan # Wise',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: provider.sortField == ChallanSortField.challanNo ? FontWeight.bold : FontWeight.normal,
                              color: provider.sortField == ChallanSortField.challanNo ? AppColors.primary : null,
                            ),
                          ),
                          backgroundColor: provider.sortField == ChallanSortField.challanNo
                              ? AppColors.primary.withValues(alpha: 0.15)
                              : null,
                          onPressed: () => provider.setSortField(ChallanSortField.challanNo),
                        ),
                      ],
                    ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),

            // ACTIVE FILTER BANNER (RESPONSIVE)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: Theme.of(context).cardColor,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Theme.of(context).dividerColor.withValues(alpha: 0.15)),
              ),
              child: isMobile
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.filter_list, size: 16, color: AppColors.primary),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Showing: ${provider.activeFilterSummary} (${entries.length})',
                                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            InkWell(
                              onTap: () => _openExportDialog(context),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.download_rounded, size: 14, color: AppColors.primary),
                                  SizedBox(width: 4),
                                  Text(
                                    'Export',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.primary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        if (entries.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Center(child: _buildViewModeSwitcher(context, provider)),
                        ],
                      ],
                    )
                  : Row(
                      children: [
                        Icon(Icons.filter_list, size: 16, color: AppColors.primary),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Showing: ${provider.activeFilterSummary} (${entries.length} records)',
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (entries.isNotEmpty) ...[
                          const SizedBox(width: 12),
                          _buildViewModeSwitcher(context, provider),
                        ],
                        const SizedBox(width: 12),
                        InkWell(
                          onTap: () => _openExportDialog(context),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.download_rounded, size: 15, color: AppColors.primary),
                              SizedBox(width: 4),
                              Text(
                                'Export',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.primary,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
            ),
            const SizedBox(height: 12),

            // LEDGER RECORDS LIST (TABLE / COMPACT / CARDS)
            if (entries.isEmpty)
              Card(
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    vertical: isMobile ? 32 : 48,
                    horizontal: 20,
                  ),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.receipt_long_outlined,
                          size: 52,
                          color: Theme.of(context).dividerColor.withValues(alpha: 0.5),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          provider.challans.isEmpty
                              ? 'No Challan entries recorded yet'
                              : 'No Challan entries match the active filters',
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          provider.challans.isEmpty
                              ? 'Tap "Add Entry" above or below to create your first challan.'
                              : 'Adjust your search, clear filters, or tap "Add Entry".',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13,
                            color: Theme.of(context).textTheme.bodySmall?.color,
                          ),
                        ),
                        if (auth.canCreateChallan) ...[
                          const SizedBox(height: 16),
                          ElevatedButton.icon(
                            onPressed: () => _openAddDialog(context),
                            icon: const Icon(Icons.add),
                            label: const Text('Add Challan Entry'),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              )
            else ...[
              Builder(
                builder: (context) {
                  final totalCount = entries.length;
                  final effectiveSize = _pageSize <= 0 ? totalCount : _pageSize;
                  final totalPages = totalCount == 0 ? 1 : (totalCount / effectiveSize).ceil();
                  final safePage = _currentPage.clamp(0, totalPages - 1);
                  final startIdx = safePage * effectiveSize;
                  final endIdx = (startIdx + effectiveSize).clamp(0, totalCount);
                  final pageEntries = (_pageSize <= 0 || totalCount <= _pageSize)
                      ? entries
                      : entries.sublist(startIdx, endIdx);

                  Widget content;
                  if (isMobile || provider.viewMode == LedgerViewMode.cards) {
                    content = ListView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: pageEntries.length,
                      itemBuilder: (context, index) {
                        return _buildChallanCard(context, pageEntries[index]);
                      },
                    );
                  } else if (provider.viewMode == LedgerViewMode.compact) {
                    content = _buildCompactListView(context, pageEntries);
                  } else {
                    content = _buildExcelTableView(context, pageEntries);
                  }

                  if (totalCount <= 50) return content;

                  return Column(
                    children: [
                      content,
                      const SizedBox(height: 12),
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                          child: Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 12,
                            runSpacing: 8,
                            children: [
                              Text(
                                'Showing ${startIdx + 1}–$endIdx of $totalCount entries',
                                style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                              ),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Text('Rows: ', style: TextStyle(fontSize: 12)),
                                  for (final size in [50, 100, -1])
                                    Padding(
                                      padding: const EdgeInsets.only(right: 4),
                                      child: ChoiceChip(
                                        visualDensity: VisualDensity.compact,
                                        label: Text(size == -1 ? 'All' : '$size', style: const TextStyle(fontSize: 11.5)),
                                        selected: _pageSize == size,
                                        onSelected: (_) => setState(() {
                                          _pageSize = size;
                                          _currentPage = 0;
                                          _selectedRowIndex = null;
                                        }),
                                      ),
                                    ),
                                  if (_pageSize > 0 && totalPages > 1) ...[
                                    const SizedBox(width: 8),
                                    IconButton(
                                      visualDensity: VisualDensity.compact,
                                      icon: const Icon(Icons.chevron_left),
                                      onPressed: safePage > 0
                                          ? () => setState(() {
                                                _currentPage = safePage - 1;
                                                _selectedRowIndex = null;
                                              })
                                          : null,
                                    ),
                                    Text(
                                      'Page ${safePage + 1} / $totalPages',
                                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                                    ),
                                    IconButton(
                                      visualDensity: VisualDensity.compact,
                                      icon: const Icon(Icons.chevron_right),
                                      onPressed: safePage < totalPages - 1
                                          ? () => setState(() {
                                                _currentPage = safePage + 1;
                                                _selectedRowIndex = null;
                                              })
                                          : null,
                                    ),
                                  ],
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildChallanCard(BuildContext context, ChallanEntry item) {
    final provider = context.watch<ChallanProvider>();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isCash = item.paymentOption == PaymentOption.cash;
    final isUnpaidCash = isCash && !item.isCashPaid && !item.isPartiallyPaid;
    final isPartialCash = isCash && item.isPartiallyPaid;
    final isBouncedCheque = !isCash && item.chequeDetails?.status == ChequeStatus.bounced;
    final hasWarning = isUnpaidCash || isBouncedCheque;
    final isMobileCard = MediaQuery.of(context).size.width < 700;

    final cardBgColor = hasWarning
        ? provider.getEffectiveWarningBgColor(isDark)
        : (isPartialCash
            ? provider.getEffectivePartialBgColor(isDark)
            : Theme.of(context).cardColor);

    final borderColor = hasWarning
        ? (isDark
            ? const Color(0xFFE11D48)
            : provider.warningColor.withValues(alpha: 0.5))
        : (isPartialCash
            ? const Color(0xFFFDE68A)
            : Theme.of(context).dividerColor.withValues(alpha: 0.2));

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(
        color: cardBgColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: borderColor,
          width: hasWarning || isPartialCash ? 1.8 : 1.0,
        ),
        boxShadow: hasWarning
            ? [
                BoxShadow(
                  color: AppColors.warningBorder.withValues(alpha: 0.2),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ]
            : (isPartialCash
                ? [
                    BoxShadow(
                      color: const Color(0xFFFDE68A).withValues(alpha: 0.25),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null),
      ),
      child: InkWell(
        onTap: () => _openViewDialog(context, item),
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: EdgeInsets.all(isMobileCard ? 12 : 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // ROW 1: CHALLAN NO, DATE, WARNING / STATUS BADGE, ACTIONS
              if (isMobileCard) ...[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: hasWarning
                                  ? provider.getEffectiveWarningTextColor(isDark).withValues(alpha: 0.15)
                                  : provider.primaryColor.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              '# ${item.challanNo}',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 13.5,
                                color: hasWarning ? provider.getEffectiveWarningTextColor(isDark) : provider.primaryColor,
                              ),
                            ),
                          ),
                          if (item.designNo.isNotEmpty)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: const Color(0xFF0284C7).withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: const Color(0xFF0284C7).withValues(alpha: 0.3)),
                              ),
                              child: Text(
                                '🎨 ${item.designNo}',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF0284C7),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                    PopupMenuButton<String>(
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                      icon: const Icon(Icons.more_vert, size: 20),
                      tooltip: 'Challan Actions',
                      onSelected: (val) {
                        if (val == 'print') _openInvoiceDialog(context, item);
                        if (val == 'view') _openViewDialog(context, item);
                        if (val == 'edit') _openEditDialog(context, item);
                        if (val == 'delete') _confirmDelete(context, item);
                      },
                      itemBuilder: (ctx) => [
                        if (ctx.read<AuthProvider>().canPrintInvoice)
                          PopupMenuItem(
                            value: 'print',
                            child: Row(
                              children: [
                                Icon(Icons.receipt_long_outlined, size: 18, color: AppColors.primary),
                                SizedBox(width: 10),
                                Text('Print Tax Invoice (A4/A5)'),
                              ],
                            ),
                          ),
                        const PopupMenuItem(
                          value: 'view',
                          child: Row(
                            children: [
                              Icon(Icons.visibility_outlined, size: 18),
                              SizedBox(width: 10),
                              Text('View Full Details'),
                            ],
                          ),
                        ),
                        if (ctx.read<AuthProvider>().canEditChallan)
                          const PopupMenuItem(
                            value: 'edit',
                            child: Row(
                              children: [
                                Icon(Icons.edit_outlined, size: 18),
                                SizedBox(width: 10),
                                Text('Edit Entry'),
                              ],
                            ),
                          ),
                        if (ctx.read<AuthProvider>().canDelete)
                          const PopupMenuItem(
                            value: 'delete',
                            child: Row(
                              children: [
                                Icon(Icons.delete_outline, size: 18, color: AppColors.warningText),
                                SizedBox(width: 10),
                                Text('Move to Recycle Bin', style: TextStyle(color: AppColors.warningText)),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 10,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.calendar_today, size: 13, color: Colors.grey),
                        const SizedBox(width: 5),
                        Text(
                          Formatters.date(item.date),
                          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5),
                        ),
                      ],
                    ),
                    _buildStatusBadge(context, item),
                  ],
                ),
              ] else
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: Wrap(
                        spacing: 12,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(
                              color: hasWarning
                                  ? provider.getEffectiveWarningTextColor(isDark).withValues(alpha: 0.15)
                                  : provider.primaryColor.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              '# ${item.challanNo}',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 14,
                                color: hasWarning ? provider.getEffectiveWarningTextColor(isDark) : provider.primaryColor,
                              ),
                            ),
                          ),
                          if (item.designNo.isNotEmpty)
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: const Color(0xFF0284C7).withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(color: const Color(0xFF0284C7).withValues(alpha: 0.3)),
                              ),
                              child: Text(
                                '🎨 ${item.designNo}',
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF0284C7),
                                ),
                              ),
                            ),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.calendar_today, size: 14, color: Colors.grey),
                              const SizedBox(width: 6),
                              Text(
                                Formatters.date(item.date),
                                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                              ),
                            ],
                          ),
                          _buildStatusBadge(context, item),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (context.watch<AuthProvider>().canPrintInvoice)
                      IconButton(
                        icon: Icon(Icons.receipt_long_outlined, size: 18, color: AppColors.primary),
                        tooltip: 'Print Tax Invoice (A4/A5)',
                        onPressed: () => _openInvoiceDialog(context, item),
                      ),
                    IconButton(
                      icon: const Icon(Icons.visibility_outlined, size: 18),
                      tooltip: 'View Full Details',
                      onPressed: () => _openViewDialog(context, item),
                    ),
                    if (context.watch<AuthProvider>().canEditChallan)
                      IconButton(
                        icon: const Icon(Icons.edit_outlined, size: 18),
                        tooltip: 'Edit Entry',
                        onPressed: () => _openEditDialog(context, item),
                      ),
                    if (context.watch<AuthProvider>().canDelete)
                      IconButton(
                        icon: const Icon(Icons.delete_outline, size: 18, color: AppColors.warningText),
                        tooltip: 'Delete Entry',
                        onPressed: () => _confirmDelete(context, item),
                      ),
                  ],
                ),
              const SizedBox(height: 12),

              // ROW 2: PARTY NAME & AMOUNTS (RESPONSIVE)
              if (isMobileCard) ...[
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'PARTY',
                      style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.grey),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      provider.formatCasedText(item.partyName),
                      style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (item.notes.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        item.notes,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: Theme.of(context).textTheme.bodySmall?.color?.withValues(alpha: 0.8),
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('CHALLAN AMT', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.grey)),
                          const SizedBox(height: 2),
                          Text(
                            Formatters.currency(item.challanAmount),
                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    if (item.gstBillNo.isNotEmpty)
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            const Text('GST BILL', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.grey)),
                            const SizedBox(height: 2),
                            Text(
                              '${item.gstBillNo.isNotEmpty ? item.gstBillNo : 'GST'} (${Formatters.currency(item.gstAmount)})',
                              style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w500),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          const Text('FINAL AMOUNT', style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.grey)),
                          const SizedBox(height: 2),
                          Text(
                            Formatters.currency(item.finalAmount),
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.bold,
                              color: hasWarning
                                  ? provider.getEffectiveWarningTextColor(isDark)
                                  : (item.isPartiallyPaid ? provider.getEffectivePartialTextColor(isDark) : provider.primaryColor),
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                          if (item.isPartiallyPaid)
                            Text(
                              'Paid: ${Formatters.currency(item.paidAmount)} • Due: ${Formatters.currency(item.remainingAmount)}',
                              textAlign: TextAlign.right,
                              style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: provider.getEffectivePartialTextColor(isDark)),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ] else ...[
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 4,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'PARTY',
                            style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.grey),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            provider.formatCasedText(item.partyName),
                            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                            overflow: TextOverflow.ellipsis,
                          ),
                          if (item.notes.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              item.notes,
                              style: TextStyle(
                                fontSize: 12,
                                color: Theme.of(context).textTheme.bodySmall?.color?.withValues(alpha: 0.8),
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ],
                      ),
                    ),
                    Expanded(
                      flex: 2,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'CHALLAN AMT',
                            style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.grey),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            Formatters.currency(item.challanAmount),
                            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      flex: 3,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'GST BILL & AMT',
                            style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.grey),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            item.gstBillNo.isNotEmpty
                                ? '${item.gstBillNo} (${Formatters.currency(item.gstAmount)})'
                                : 'No GST Bill',
                            style: TextStyle(
                              fontSize: 13,
                              color: item.gstBillNo.isNotEmpty ? null : Colors.grey,
                              fontWeight: FontWeight.w500,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      flex: 3,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          const Text(
                            'FINAL AMOUNT',
                            style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.grey),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            Formatters.currency(item.finalAmount),
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: hasWarning
                                  ? provider.getEffectiveWarningTextColor(isDark)
                                  : (item.isPartiallyPaid ? provider.getEffectivePartialTextColor(isDark) : provider.primaryColor),
                            ),
                          ),
                          if (item.isPartiallyPaid) ...[
                            const SizedBox(height: 2),
                            Text(
                              'Paid: ${Formatters.currency(item.paidAmount)} • Due: ${Formatters.currency(item.remainingAmount)}',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: provider.getEffectivePartialTextColor(isDark),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ],

              if (!isCash && item.chequeDetails != null) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: Theme.of(context).dividerColor.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.account_balance, size: 14, color: Colors.grey),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Cheque No: ${item.chequeDetails!.chequeNo} • Bank: ${item.chequeDetails!.bankName} • Date: ${Formatters.date(item.chequeDetails!.chequeDate)}',
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildViewModeSwitcher(BuildContext context, ChallanProvider provider) {
    final isCompact = MediaQuery.of(context).size.width < 500;
    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: Theme.of(context).dividerColor.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Theme.of(context).dividerColor.withValues(alpha: 0.15)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildViewModeButton(
            context,
            mode: LedgerViewMode.table,
            current: provider.viewMode,
            icon: Icons.table_chart_outlined,
            label: isCompact ? 'Table' : 'Excel Table',
            tooltip: 'Excel Grid View (Dense rows, view many records at once)',
            onTap: () => provider.setViewMode(LedgerViewMode.table),
          ),
          _buildViewModeButton(
            context,
            mode: LedgerViewMode.compact,
            current: provider.viewMode,
            icon: Icons.view_list_rounded,
            label: 'Compact',
            tooltip: 'Compact List View',
            onTap: () => provider.setViewMode(LedgerViewMode.compact),
          ),
          _buildViewModeButton(
            context,
            mode: LedgerViewMode.cards,
            current: provider.viewMode,
            icon: Icons.view_agenda_outlined,
            label: 'Cards',
            tooltip: 'Large Cards View',
            onTap: () => provider.setViewMode(LedgerViewMode.cards),
          ),
        ],
      ),
    );
  }

  Widget _buildViewModeButton(
    BuildContext context, {
    required LedgerViewMode mode,
    required LedgerViewMode current,
    required IconData icon,
    required String label,
    required String tooltip,
    required VoidCallback onTap,
  }) {
    final isSelected = mode == current;
    final primaryColor = AppColors.primary;

    return Tooltip(
      message: tooltip,
      child: InkWell(
        borderRadius: BorderRadius.circular(6),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: isSelected ? Theme.of(context).cardColor : Colors.transparent,
            borderRadius: BorderRadius.circular(6),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.08),
                      blurRadius: 4,
                      offset: const Offset(0, 1),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 14,
                color: isSelected ? primaryColor : Theme.of(context).textTheme.bodySmall?.color,
              ),
              const SizedBox(width: 4),
              Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                  color: isSelected ? primaryColor : Theme.of(context).textTheme.bodySmall?.color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildExcelTableView(BuildContext context, List<ChallanEntry> entries) {
    final provider = context.watch<ChallanProvider>();
    final sumChallan = entries.fold(0.0, (s, c) => s + c.challanAmount);
    final sumDiscount = entries.fold(0.0, (s, c) => s + c.discountAmount);
    final sumGst = entries.fold(0.0, (s, c) => s + c.gstAmount);
    final sumFinal = entries.fold(0.0, (s, c) => s + c.finalAmount);
    final sumPaid = entries.fold(0.0, (s, c) => s + c.paidAmount);
    final sumDue = entries.fold(0.0, (s, c) => s + (c.paymentOption == PaymentOption.cash ? c.remainingAmount : (c.chequeDetails?.status != ChequeStatus.cleared ? c.finalAmount : 0.0)));
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return LayoutBuilder(
      builder: (context, constraints) {
        final tableCard = Card(
          elevation: 0,
          margin: EdgeInsets.zero,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: BorderSide(
              color: Theme.of(context).dividerColor.withValues(alpha: 0.2),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
          // EXCEL TABLE HEADER ROW
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1A1A1A) : const Color(0xFFF5F5F5),
              border: Border(
                bottom: BorderSide(
                  color: Theme.of(context).dividerColor.withValues(alpha: 0.3),
                  width: 1.5,
                ),
              ),
            ),
            child: Row(
              children: [
                const SizedBox(width: 26, child: Text('#', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: Color(0xFF64748B)))),
                SizedBox(
                  width: 72,
                  child: InkWell(
                    onTap: () => provider.setSortField(ChallanSortField.date),
                    borderRadius: BorderRadius.circular(4),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'DATE',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.bold,
                            color: provider.sortField == ChallanSortField.date ? AppColors.primary : const Color(0xFF64748B),
                          ),
                        ),
                        const SizedBox(width: 2),
                        Icon(
                          provider.sortField == ChallanSortField.date
                              ? (provider.sortAscending ? Icons.arrow_upward : Icons.arrow_downward)
                              : Icons.unfold_more,
                          size: 13,
                          color: provider.sortField == ChallanSortField.date ? AppColors.primary : const Color(0xFF64748B).withValues(alpha: 0.5),
                        ),
                      ],
                    ),
                  ),
                ),
                SizedBox(
                  width: 84,
                  child: InkWell(
                    onTap: () => provider.setSortField(ChallanSortField.challanNo),
                    borderRadius: BorderRadius.circular(4),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: Text(
                            'CHALLAN #',
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.bold,
                              color: provider.sortField == ChallanSortField.challanNo ? AppColors.primary : const Color(0xFF737373),
                            ),
                          ),
                        ),
                        const SizedBox(width: 2),
                        Icon(
                          provider.sortField == ChallanSortField.challanNo
                              ? (provider.sortAscending ? Icons.arrow_upward : Icons.arrow_downward)
                              : Icons.unfold_more,
                          size: 13,
                          color: provider.sortField == ChallanSortField.challanNo ? AppColors.primary : const Color(0xFF737373).withValues(alpha: 0.5),
                        ),
                      ],
                    ),
                  ),
                ),
                const Expanded(flex: 3, child: Text('PARTY NAME', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: Color(0xFF737373)))),
                const Expanded(flex: 1, child: Padding(padding: EdgeInsets.only(left: 6), child: Text('NOTES', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: Color(0xFF737373))))),
                const Expanded(flex: 2, child: Padding(padding: EdgeInsets.symmetric(horizontal: 4), child: Align(alignment: Alignment.centerRight, child: Text('CHALLAN AMT', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: Color(0xFF64748B)))))),
                const Expanded(flex: 2, child: Align(alignment: Alignment.centerLeft, child: Padding(padding: EdgeInsets.only(left: 8), child: Text('GST BILL & AMT', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: Color(0xFF64748B)))))),
                const Expanded(flex: 1, child: Align(alignment: Alignment.centerLeft, child: Padding(padding: EdgeInsets.only(left: 4), child: Text('DESIGN', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: Color(0xFF64748B)))))),
                const Expanded(flex: 2, child: Padding(padding: EdgeInsets.symmetric(horizontal: 4), child: Align(alignment: Alignment.centerRight, child: Text('DISC.', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: Color(0xFF64748B)))))),
                const Expanded(flex: 2, child: Padding(padding: EdgeInsets.symmetric(horizontal: 4), child: Align(alignment: Alignment.centerRight, child: Text('FINAL AMT', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: Color(0xFF64748B)))))),
                const Expanded(flex: 2, child: Padding(padding: EdgeInsets.symmetric(horizontal: 4), child: Align(alignment: Alignment.centerRight, child: Text('PAID / RECVD', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: Color(0xFF64748B)))))),
                const Expanded(flex: 2, child: Padding(padding: EdgeInsets.symmetric(horizontal: 4), child: Align(alignment: Alignment.centerRight, child: Text('BALANCE DUE', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: Color(0xFF64748B)))))),
                const SizedBox(width: 80, child: Center(child: Text('STATUS', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: Color(0xFF737373))))),
                const SizedBox(width: 54, child: Center(child: Text('MORE', style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: Color(0xFF737373))))),
              ],
            ),
          ),

          // DATA ROWS
          KeyboardTableNavigator(
            itemCount: entries.length,
            selectedIndex: _selectedRowIndex,
            onSelectIndex: (idx) => setState(() => _selectedRowIndex = idx),
            onActivateIndex: (idx) => _openViewDialog(context, entries[idx]),
            onEditIndex: context.read<AuthProvider>().canEditChallan
                ? (idx) => _openEditDialog(context, entries[idx])
                : null,
            onDeleteIndex: context.read<AuthProvider>().canDeleteChallan
                ? (idx) => _confirmDelete(context, entries[idx])
                : null,
            onPrintIndex: context.read<AuthProvider>().canPrintInvoice
                ? (idx) => _openInvoiceDialog(context, entries[idx])
                : null,
            child: ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: entries.length,
              separatorBuilder: (context, index) => Divider(
                height: 1,
                thickness: 1,
                color: Theme.of(context).dividerColor.withValues(alpha: 0.12),
              ),
              itemBuilder: (context, index) {
                final item = entries[index];
                final isCash = item.paymentOption == PaymentOption.cash;
                final isUnpaidCash = isCash && !item.isCashPaid && !item.isPartiallyPaid;
                final isPartialCash = isCash && item.isPartiallyPaid;
                final isBounced = !isCash && item.chequeDetails?.status == ChequeStatus.bounced;
                final hasWarning = isUnpaidCash || isBounced;

                final Color rowBg = index.isEven
                    ? (isDark ? const Color(0xFF121212) : Colors.white)
                    : (isDark ? const Color(0xFF1A1A1A) : const Color(0xFFFAFAFA));

                final dueAmt = isCash ? item.remainingAmount : (item.chequeDetails?.status != ChequeStatus.cleared ? item.finalAmount : 0.0);

                return SelectableTableRowBox(
                  isSelected: _selectedRowIndex == index,
                  baseColor: rowBg,
                  onTap: () {
                    setState(() => _selectedRowIndex = index);
                    _openViewDialog(context, item);
                  },
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                    child: Row(
                      children: [
                        // #
                        SizedBox(
                          width: 26,
                          child: Text(
                            '${index + 1}',
                            style: TextStyle(
                              fontSize: 10.5,
                              color: Theme.of(context).textTheme.bodySmall?.color?.withValues(alpha: 0.6),
                            ),
                          ),
                        ),
                        // DATE
                        SizedBox(
                          width: 72,
                          child: Text(
                            Formatters.shortDate(item.date),
                            style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w500),
                          ),
                        ),
                        // CHALLAN NO
                        SizedBox(
                          width: 84,
                          child: Text(
                            item.challanNo,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.bold,
                              color: hasWarning ? AppColors.warningText : AppColors.primary,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        // PARTY NAME
                        Expanded(
                          flex: 3,
                          child: Text(
                            provider.formatCasedText(item.partyName),
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        // NOTES
                        Expanded(
                          flex: 1,
                          child: Padding(
                            padding: const EdgeInsets.only(left: 6),
                            child: item.notes.trim().isNotEmpty
                                ? Tooltip(
                                    message: item.notes.trim(),
                                    child: Text(
                                      item.notes.trim(),
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: Theme.of(context).textTheme.bodySmall?.color,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  )
                                : const Text(
                                    '-',
                                    style: TextStyle(fontSize: 11, color: Colors.grey),
                                  ),
                          ),
                        ),
                        // CHALLAN AMT
                        Expanded(
                          flex: 2,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: Align(
                              alignment: Alignment.centerRight,
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerRight,
                                child: Text(
                                  Formatters.currency(item.challanAmount),
                                  maxLines: 1,
                                  softWrap: false,
                                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
                                ),
                              ),
                            ),
                          ),
                        ),
                        // GST BILL & AMT
                        Expanded(
                          flex: 2,
                          child: Padding(
                            padding: const EdgeInsets.only(left: 8),
                            child: Text(
                              item.gstBillNo.isNotEmpty
                                  ? '${item.gstBillNo} (${Formatters.currency(item.gstAmount)})'
                                  : '-',
                              style: TextStyle(
                                fontSize: 11,
                                color: item.gstBillNo.isNotEmpty ? null : Colors.grey,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                        // DESIGN NO.
                        Expanded(
                          flex: 1,
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: Padding(
                              padding: const EdgeInsets.only(left: 4),
                              child: Text(
                                item.designNo.isNotEmpty ? item.designNo : '-',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: item.designNo.isNotEmpty
                                      ? (isDark ? const Color(0xFF38BDF8) : const Color(0xFF0284C7))
                                      : Theme.of(context).textTheme.bodySmall?.color?.withValues(alpha: 0.4),
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                        ),
                        // DISCOUNT
                        Expanded(
                          flex: 2,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: Align(
                              alignment: Alignment.centerRight,
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerRight,
                                child: Text(
                                  item.discountAmount > 0
                                      ? Formatters.currency(item.discountAmount)
                                      : '-',
                                  maxLines: 1,
                                  softWrap: false,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w500,
                                    color: item.discountAmount > 0
                                        ? (isDark ? const Color(0xFFFBBF24) : const Color(0xFFD97706))
                                        : Colors.grey,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        // FINAL AMT
                        Expanded(
                          flex: 2,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: Align(
                              alignment: Alignment.centerRight,
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerRight,
                                child: Text(
                                  Formatters.currency(item.finalAmount),
                                  maxLines: 1,
                                  softWrap: false,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: hasWarning
                                        ? provider.getEffectiveWarningTextColor(isDark)
                                        : (isPartialCash ? provider.getEffectivePartialTextColor(isDark) : provider.primaryColor),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        // PAID / RECVD
                        Expanded(
                          flex: 2,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: Align(
                              alignment: Alignment.centerRight,
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerRight,
                                child: Text(
                                  Formatters.currency(item.paidAmount),
                                  maxLines: 1,
                                  softWrap: false,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: item.isFullyPaid ? provider.getEffectiveSuccessTextColor(isDark) : provider.getEffectivePartialTextColor(isDark),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        // BALANCE DUE
                        Expanded(
                          flex: 2,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: Align(
                              alignment: Alignment.centerRight,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: Alignment.centerRight,
                                    child: Text(
                                      dueAmt > 0 ? Formatters.currency(dueAmt) : '-',
                                      maxLines: 1,
                                      softWrap: false,
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                        color: dueAmt > 0
                                            ? (item.isPaymentOverdue ? const Color(0xFFDC2626) : provider.getEffectiveWarningTextColor(isDark))
                                            : Colors.grey,
                                      ),
                                    ),
                                  ),
                                if (!item.isFullyPaid && item.paymentDueDate != null)
                                  Container(
                                    margin: const EdgeInsets.only(top: 2),
                                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                                    decoration: BoxDecoration(
                                      color: item.isPaymentOverdue
                                          ? const Color(0xFFDC2626).withValues(alpha: 0.15)
                                          : (item.daysUntilPaymentDue == 0 || item.daysUntilPaymentDue == 1
                                              ? const Color(0xFFF59E0B).withValues(alpha: 0.15)
                                              : AppColors.primary.withValues(alpha: 0.1)),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Text(
                                      item.paymentDueCountdownText,
                                      style: TextStyle(
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.bold,
                                        color: item.isPaymentOverdue
                                            ? const Color(0xFFDC2626)
                                            : (item.daysUntilPaymentDue == 0 || item.daysUntilPaymentDue == 1
                                                ? const Color(0xFFD97706)
                                                : AppColors.primary),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                        // STATUS
                        SizedBox(
                          width: 80,
                          child: Center(
                            child: _buildStatusBadge(context, item, compact: true),
                          ),
                        ),
                        // ACTIONS (MORE MENU)
                        SizedBox(
                          width: 54,
                          child: Center(
                            child: PopupMenuButton<String>(
                              padding: EdgeInsets.zero,
                              constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                              icon: Icon(
                                Icons.more_vert,
                                size: 18,
                                color: isDark ? Colors.white70 : const Color(0xFF475569),
                              ),
                              tooltip: 'More Actions',
                              onSelected: (val) {
                                if (val == 'print') _openInvoiceDialog(context, item);
                                if (val == 'view') _openViewDialog(context, item);
                                if (val == 'edit') _openEditDialog(context, item);
                                if (val == 'delete') _confirmDelete(context, item);
                              },
                              itemBuilder: (ctx) => [
                                if (ctx.read<AuthProvider>().canPrintInvoice)
                                  PopupMenuItem(
                                    value: 'print',
                                    child: Row(
                                      children: [
                                        Icon(Icons.receipt_long_outlined, size: 18, color: AppColors.primary),
                                        const SizedBox(width: 10),
                                        const Text('Print Tax Invoice (A4/A5)'),
                                      ],
                                    ),
                                  ),
                                const PopupMenuItem(
                                  value: 'view',
                                  child: Row(
                                    children: [
                                      Icon(Icons.visibility_outlined, size: 18),
                                      SizedBox(width: 10),
                                      Text('View Full Details'),
                                    ],
                                  ),
                                ),
                                if (ctx.read<AuthProvider>().canEditChallan)
                                  PopupMenuItem(
                                    value: 'edit',
                                    child: Row(
                                      children: [
                                        Icon(Icons.edit_outlined, size: 18, color: AppColors.primary),
                                        const SizedBox(width: 10),
                                        const Text('Edit Entry'),
                                      ],
                                    ),
                                  ),
                                if (ctx.read<AuthProvider>().canDelete)
                                  const PopupMenuItem(
                                    value: 'delete',
                                    child: Row(
                                      children: [
                                        Icon(Icons.delete_outline, size: 18, color: AppColors.warningText),
                                        SizedBox(width: 10),
                                        Text('Move to Recycle Bin', style: TextStyle(color: AppColors.warningText)),
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),

          // EXCEL TOTAL FOOTER ROW
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1A1A1A) : const Color(0xFFEEEEEE),
              border: Border(
                top: BorderSide(
                  color: Theme.of(context).dividerColor.withValues(alpha: 0.35),
                  width: 2.0,
                ),
              ),
            ),
            child: Row(
              children: [
                SizedBox(
                  width: 182,
                  child: Text(
                    'TOTAL (${entries.length} Entries)',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.bold),
                  ),
                ),
                const Expanded(flex: 3, child: SizedBox()),
                const Expanded(flex: 1, child: SizedBox()),
                Expanded(
                  flex: 2,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerRight,
                        child: Text(
                          Formatters.currency(sumChallan),
                          maxLines: 1,
                          softWrap: false,
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Padding(
                    padding: const EdgeInsets.only(left: 8, right: 4),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          Formatters.currency(sumGst),
                          maxLines: 1,
                          softWrap: false,
                          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                  ),
                ),
                // DESIGN NO. (empty) + DISCOUNT TOTAL combined so discount never wraps
                Expanded(
                  flex: 2,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerRight,
                        child: Text(
                          sumDiscount > 0 ? Formatters.currency(sumDiscount) : '-',
                          maxLines: 1,
                          softWrap: false,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.bold,
                            color: sumDiscount > 0
                                ? (isDark ? const Color(0xFFFBBF24) : const Color(0xFFD97706))
                                : Colors.grey,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerRight,
                        child: Text(
                          Formatters.currency(sumFinal),
                          maxLines: 1,
                          softWrap: false,
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.primary),
                        ),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerRight,
                        child: Text(
                          Formatters.currency(sumPaid),
                          maxLines: 1,
                          softWrap: false,
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.successText),
                        ),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerRight,
                        child: Text(
                          Formatters.currency(sumDue),
                          maxLines: 1,
                          softWrap: false,
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: sumDue > 0 ? AppColors.warningText : Colors.grey),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 168),
              ],
            ),
          ),
        ],
      ),
    );

    if (constraints.maxWidth < 1050) {
      return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: SizedBox(
          width: 1050,
          child: tableCard,
        ),
      );
    }

    return SizedBox(
      width: constraints.maxWidth,
      child: tableCard,
    );
      },
    );
  }

  Widget _buildCompactListView(BuildContext context, List<ChallanEntry> entries) {
    final provider = context.watch<ChallanProvider>();
    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: entries.length,
      itemBuilder: (context, index) {
        final item = entries[index];
        final isCash = item.paymentOption == PaymentOption.cash;
        final isUnpaidCash = isCash && !item.isCashPaid && !item.isPartiallyPaid;
        final isPartialCash = isCash && item.isPartiallyPaid;
        final isBounced = !isCash && item.chequeDetails?.status == ChequeStatus.bounced;
        final hasWarning = isUnpaidCash || isBounced;
        final isDark = Theme.of(context).brightness == Brightness.dark;
        final dueAmt = isCash ? item.remainingAmount : (item.chequeDetails?.status != ChequeStatus.cleared ? item.finalAmount : 0.0);

        final rowBg = hasWarning
            ? (isDark ? const Color(0xFF3B1E1E) : const Color(0xFFFEF2F2))
            : (isPartialCash
                ? (isDark ? const Color(0xFF332707) : const Color(0xFFFFFDF5))
                : Theme.of(context).cardColor);

        final isMobileCompact = MediaQuery.of(context).size.width < 700;

        return Container(
          margin: const EdgeInsets.symmetric(vertical: 3),
          decoration: BoxDecoration(
            color: rowBg,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: hasWarning
                  ? AppColors.warningBorder
                  : (isPartialCash ? const Color(0xFFFDE68A) : Theme.of(context).dividerColor.withValues(alpha: 0.2)),
              width: hasWarning || isPartialCash ? 1.5 : 1.0,
            ),
          ),
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(8),
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () => _openViewDialog(context, item),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: isMobileCompact
                    ? Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: hasWarning
                                            ? AppColors.warningText.withValues(alpha: 0.15)
                                            : AppColors.primary.withValues(alpha: 0.1),
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: Text(
                                        '#${item.challanNo}',
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.bold,
                                          color: hasWarning ? AppColors.warningText : AppColors.primary,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      Formatters.shortDate(item.date),
                                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: Colors.grey),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  provider.formatCasedText(item.partyName),
                                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                Formatters.currency(item.finalAmount),
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.bold,
                                  color: hasWarning ? AppColors.warningText : AppColors.primary,
                                ),
                              ),
                              _buildStatusBadge(context, item, compact: true),
                            ],
                          ),
                          const SizedBox(width: 6),
                          Icon(
                            Icons.chevron_right,
                            size: 18,
                            color: Theme.of(context).textTheme.bodySmall?.color?.withValues(alpha: 0.5),
                          ),
                        ],
                      )
                    : Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: hasWarning
                                  ? AppColors.warningText.withValues(alpha: 0.15)
                                  : AppColors.primary.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              '#${item.challanNo}',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: hasWarning ? AppColors.warningText : AppColors.primary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Text(
                            Formatters.shortDate(item.date),
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              provider.formatCasedText(item.partyName),
                              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 8),
                          _buildStatusBadge(context, item, compact: true),
                          const SizedBox(width: 14),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                Formatters.currency(item.finalAmount),
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.bold,
                                  color: hasWarning ? AppColors.warningText : AppColors.primary,
                                ),
                              ),
                              if (dueAmt > 0)
                                Text(
                                  'Due: ${Formatters.currency(dueAmt)}',
                                  style: const TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFFB45309),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(width: 10),
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (context.watch<AuthProvider>().canPrintInvoice)
                                _buildActionIcon(
                                  icon: Icons.receipt_long_outlined,
                                  tooltip: 'Print Invoice',
                                  color: AppColors.primary,
                                  onTap: () => _openInvoiceDialog(context, item),
                                ),
                              const SizedBox(width: 2),
                              _buildActionIcon(
                                icon: Icons.visibility_outlined,
                                tooltip: 'View Details',
                                color: Theme.of(context).textTheme.bodySmall?.color,
                                onTap: () => _openViewDialog(context, item),
                              ),
                              if (context.watch<AuthProvider>().canEditChallan) ...[
                                const SizedBox(width: 2),
                                _buildActionIcon(
                                  icon: Icons.edit_outlined,
                                  tooltip: 'Edit Entry',
                                  color: AppColors.primary,
                                  onTap: () => _openEditDialog(context, item),
                                ),
                              ],
                              if (context.watch<AuthProvider>().canDelete) ...[
                                const SizedBox(width: 2),
                                _buildActionIcon(
                                  icon: Icons.delete_outline,
                                  tooltip: 'Move to Bin',
                                  color: AppColors.warningText,
                                  onTap: () => _confirmDelete(context, item),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildActionIcon({
    required IconData icon,
    required String tooltip,
    Color? color,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        borderRadius: BorderRadius.circular(4),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(5),
          child: Icon(icon, size: 15, color: color),
        ),
      ),
    );
  }

  Widget _buildStatusBadge(BuildContext context, ChallanEntry item, {bool compact = false}) {
    final provider = context.watch<ChallanProvider>();
    if (item.paymentOption == PaymentOption.cash) {
      if (item.isPartiallyPaid) {
        return Container(
          padding: EdgeInsets.symmetric(horizontal: compact ? 6 : 8, vertical: compact ? 2 : 3),
          decoration: BoxDecoration(
            color: const Color(0xFFFFFBEB),
            borderRadius: BorderRadius.circular(5),
            border: Border.all(color: provider.partialColor.withValues(alpha: 0.4)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.pie_chart, size: 11, color: provider.partialColor),
              const SizedBox(width: 4),
              Text(
                compact
                    ? 'PARTIAL'
                    : 'PARTIAL: PAID ${Formatters.currency(item.paidAmount)} • DUE ${Formatters.currency(item.remainingAmount)}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.bold,
                  color: provider.partialColor,
                ),
              ),
            ],
          ),
        );
      } else if (item.isCashPaid) {
        return Container(
          padding: EdgeInsets.symmetric(horizontal: compact ? 6 : 8, vertical: compact ? 2 : 3),
          decoration: BoxDecoration(
            color: provider.successColor.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(5),
            border: Border.all(color: provider.successColor.withValues(alpha: 0.4)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.check, size: 11, color: provider.successColor),
              const SizedBox(width: 3),
              Text(
                compact ? 'PAID' : 'CASH PAID',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.bold,
                  color: provider.successColor,
                ),
              ),
            ],
          ),
        );
      } else {
        final isOverdue = item.isPaymentOverdue;
        return Container(
          padding: EdgeInsets.symmetric(horizontal: compact ? 6 : 8, vertical: compact ? 2 : 3),
          decoration: BoxDecoration(
            color: isOverdue ? const Color(0xFFDC2626) : provider.warningColor,
            borderRadius: BorderRadius.circular(5),
            border: isOverdue ? Border.all(color: const Color(0xFFFCA5A5), width: 1) : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(isOverdue ? Icons.error_outline : Icons.warning_amber_rounded, size: 11, color: Colors.white),
              const SizedBox(width: 3),
              Text(
                isOverdue
                    ? (compact ? 'OVERDUE' : 'OVERDUE (${item.daysUntilPaymentDue!.abs()}d)')
                    : (compact ? 'UNPAID' : 'UNPAID CASH'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        );
      }
    } else {
      final status = item.chequeDetails?.status ?? ChequeStatus.pending;
      Color bg;
      Color text;
      Color border;
      IconData icon;
      String label;

      switch (status) {
        case ChequeStatus.cleared:
          bg = AppColors.successBgLight;
          text = AppColors.successText;
          border = AppColors.successBorder;
          icon = Icons.check_circle;
          label = compact ? 'CLEARED' : 'CHEQUE: CLEARED';
          break;
        case ChequeStatus.bounced:
          bg = AppColors.warningText;
          text = Colors.white;
          border = AppColors.warningBorder;
          icon = Icons.cancel;
          label = compact ? 'BOUNCED' : 'CHEQUE: BOUNCED';
          break;
        case ChequeStatus.pending:
          bg = AppColors.pendingBgLight;
          text = AppColors.pendingText;
          border = AppColors.pendingBorder;
          icon = Icons.hourglass_top;
          label = compact ? 'PENDING' : 'CHEQUE: PENDING CLEARANCE';
          break;
      }

      return Container(
        padding: EdgeInsets.symmetric(horizontal: compact ? 6 : 8, vertical: compact ? 2 : 3),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(5),
          border: Border.all(color: border),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 11, color: text),
            const SizedBox(width: 3),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.bold,
                color: text,
              ),
            ),
          ],
        ),
      );
    }
  }

  Widget _buildOverdueWarningBanner(BuildContext context, ChallanProvider provider, bool isMobile) {
    final overdueList = provider.overdueChallans;
    final overdueCount = overdueList.length;
    final overdueTotal = provider.overdueAmount;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      padding: EdgeInsets.all(isMobile ? 12 : 16),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF3B1E1E) : const Color(0xFFFEF2F2),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFEF4444), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: Colors.red.withValues(alpha: isDark ? 0.3 : 0.08),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.red.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.warning_amber_rounded, color: Color(0xFFDC2626), size: 22),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            'PAYMENT OVERDUE ALERT 🚨',
                            style: TextStyle(
                              fontSize: isMobile ? 13 : 15,
                              fontWeight: FontWeight.bold,
                              color: const Color(0xFFDC2626),
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: const Color(0xFFDC2626),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            '$overdueCount Overdue',
                            style: const TextStyle(fontSize: 10.5, fontWeight: FontWeight.bold, color: Colors.white),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Total Overdue: ${Formatters.currency(overdueTotal)} • Payment promise date exceeded. Click entry to enter cash or cheque clearance details.',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: isDark ? const Color(0xFFFCA5A5) : const Color(0xFF991B1B),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              if (!isMobile) ...[
                TextButton.icon(
                  onPressed: () => setState(() => _overdueExpanded = !_overdueExpanded),
                  icon: Icon(
                    _overdueExpanded ? Icons.expand_less : Icons.expand_more,
                    size: 16,
                    color: isDark ? const Color(0xFFFCA5A5) : const Color(0xFF991B1B),
                  ),
                  label: Text(
                    _overdueExpanded ? 'Hide' : 'Show Details',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: isDark ? const Color(0xFFFCA5A5) : const Color(0xFF991B1B),
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFDC2626),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  icon: Icon(
                    provider.statusFilter == 'overdue' ? Icons.filter_list_off : Icons.filter_list,
                    size: 16,
                  ),
                  label: Text(provider.statusFilter == 'overdue' ? 'Show All' : 'Filter Overdue'),
                  onPressed: () {
                    provider.setStatusFilter(provider.statusFilter == 'overdue' ? null : 'overdue');
                  },
                ),
              ],
            ],
          ),
          if (isMobile) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFDC2626),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    icon: Icon(
                      provider.statusFilter == 'overdue' ? Icons.filter_list_off : Icons.filter_list,
                      size: 16,
                    ),
                    label: Text(provider.statusFilter == 'overdue' ? 'Show All' : 'Filter Overdue ($overdueCount)'),
                    onPressed: () {
                      provider.setStatusFilter(provider.statusFilter == 'overdue' ? null : 'overdue');
                    },
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: () => setState(() => _overdueExpanded = !_overdueExpanded),
                  child: Text(_overdueExpanded ? 'Hide' : 'Details'),
                ),
              ],
            ),
          ],
          if (_overdueExpanded) ...[
            const SizedBox(height: 10),
            const Divider(height: 1, color: Color(0xFFFCA5A5)),
            const SizedBox(height: 8),
            // OVERDUE CHIPS (Clicking an entry directly opens Edit Entry to enter cash/cheque details!)
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: overdueList.take(6).map((item) {
              return ActionChip(
                visualDensity: VisualDensity.compact,
                backgroundColor: isDark ? Colors.black26 : Colors.white,
                side: BorderSide(color: const Color(0xFFDC2626).withValues(alpha: 0.5)),
                avatar: const Icon(Icons.edit_note, size: 14, color: Color(0xFFDC2626)),
                label: Text(
                  '#${item.challanNo} ${item.partyName} (${Formatters.currency(item.remainingAmount)}) • ${item.daysUntilPaymentDue!.abs()}d overdue',
                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFFDC2626)),
                ),
                tooltip: 'Click to record Cash or Cheque payment for #${item.challanNo}',
                onPressed: () => _openEditDialog(context, item),
              );
            }).toList(),
          ),
          ],
        ],
      ),
    );
  }

  Widget _buildKpiCard(
    BuildContext context, {
    required String title,
    required String amount,
    String? subtitle,
    required IconData icon,
    required Color color,
    required Color bgColor,
    bool isWarning = false,
  }) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: isWarning ? AppColors.warningBorder : color.withValues(alpha: 0.25),
          width: isWarning ? 1.8 : 1.2,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: isWarning ? AppColors.warningText : Colors.grey,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: bgColor,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(icon, size: 18, color: color),
                ),
              ],
            ),
            const SizedBox(height: 8),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                amount,
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
              ),
            ),
            if (subtitle != null) ...[
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: isWarning ? AppColors.warningText : Colors.grey,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildStatusChip(BuildContext context, ChallanProvider provider, String value, String label, {Color? color}) {
    final isSelected = (provider.statusFilter ?? 'all') == value;
    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      showCheckmark: false,
      labelStyle: TextStyle(
        fontSize: 12,
        fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
        color: isSelected ? (color ?? AppColors.primary) : null,
      ),
      selectedColor: (color ?? AppColors.primary).withValues(alpha: 0.15),
      onSelected: (_) => provider.setStatusFilter(value == 'all' ? null : value),
    );
  }

  Widget _buildDateChip(BuildContext context, ChallanProvider provider, String value, String label) {
    final isSelected = provider.dateFilter == value;
    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      showCheckmark: false,
      labelStyle: TextStyle(
        fontSize: 12,
        fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
      ),
      selectedColor: AppColors.primary.withValues(alpha: 0.15),
      onSelected: (_) => provider.setDateFilter(value),
    );
  }

  void _showMobileFilterSheet(BuildContext context, ChallanProvider initialProvider) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetCtx) {
        return DraggableScrollableSheet(
          initialChildSize: 0.78,
          minChildSize: 0.5,
          maxChildSize: 0.92,
          expand: false,
          builder: (_, scrollController) {
            return Consumer<ChallanProvider>(
              builder: (ctx, provider, _) {
                final parties = provider.parties;
                return Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Center(
                        child: Container(
                          width: 40,
                          height: 4,
                          decoration: BoxDecoration(
                            color: Colors.grey.withValues(alpha: 0.4),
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
                              SizedBox(width: 8),
                              Text(
                                'Filter & Sort Challans',
                                style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                              ),
                            ],
                          ),
                          TextButton.icon(
                            onPressed: () => provider.resetFilters(),
                            icon: const Icon(Icons.refresh, size: 16),
                            label: const Text('Reset All'),
                          ),
                        ],
                      ),
                      const Divider(),
                      Expanded(
                        child: ListView(
                          controller: scrollController,
                          children: [
                            const SizedBox(height: 8),
                            const Text(
                              'Party Filter',
                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.grey),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                Expanded(
                                  child: DropdownButtonFormField<String?>(
                                    initialValue: provider.selectedSinglePartyId,
                                    isExpanded: true,
                                    decoration: InputDecoration(
                                      labelText: provider.selectedPartyIds.length > 1
                                          ? '${provider.selectedPartyIds.length} Parties Selected'
                                          : 'Select Party',
                                      isDense: true,
                                      prefixIcon: const Icon(Icons.business, size: 18),
                                    ),
                                    items: [
                                      const DropdownMenuItem(value: null, child: Text('All Parties')),
                                      ...parties.map((p) => DropdownMenuItem(
                                            value: p.id,
                                            child: Text(p.name, overflow: TextOverflow.ellipsis),
                                          )),
                                    ],
                                    onChanged: (val) => provider.setSelectedPartyId(val),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                OutlinedButton.icon(
                                  onPressed: () => _showMultiPartyDialog(context, provider),
                                  icon: const Icon(Icons.checklist, size: 16),
                                  label: Text(
                                    provider.selectedPartyIds.length > 1
                                        ? '${provider.selectedPartyIds.length}'
                                        : 'Multi',
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                  style: OutlinedButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            const Text(
                              'Payment Mode',
                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.grey),
                            ),
                            const SizedBox(height: 8),
                            DropdownButtonFormField<PaymentOption?>(
                              initialValue: provider.paymentOptionFilter,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: 'Payment Option',
                                isDense: true,
                              ),
                              items: const [
                                DropdownMenuItem(value: null, child: Text('All Modes')),
                                DropdownMenuItem(value: PaymentOption.cash, child: Text('Cash Only')),
                                DropdownMenuItem(value: PaymentOption.cheque, child: Text('Cheque Only')),
                              ],
                              onChanged: (val) => provider.setPaymentOptionFilter(val),
                            ),
                            const SizedBox(height: 16),
                            const Text(
                              'Status',
                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.grey),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                _buildStatusChip(ctx, provider, 'all', 'All'),
                                _buildStatusChip(ctx, provider, 'paid', 'Paid', color: AppColors.successText),
                                _buildStatusChip(ctx, provider, 'unpaid', 'Unpaid Warning', color: AppColors.warningText),
                                if (provider.overdueCount > 0)
                                  _buildStatusChip(
                                    ctx,
                                    provider,
                                    'overdue',
                                    'Overdue (${provider.overdueCount}) 🚨',
                                    color: const Color(0xFFDC2626),
                                  ),
                                _buildStatusChip(ctx, provider, 'bounced', 'Bounced', color: AppColors.warningText),
                              ],
                            ),
                            const SizedBox(height: 16),
                            const Text(
                              'Period & Date Range',
                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.grey),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                _buildDateChip(ctx, provider, 'all', 'All Time'),
                                _buildDateChip(ctx, provider, 'today', 'Today'),
                                _buildDateChip(ctx, provider, 'week', 'Last 7 Days'),
                                _buildDateChip(ctx, provider, 'month', 'Last 30 Days'),
                                ActionChip(
                                  avatar: Icon(Icons.calendar_month, size: 16, color: AppColors.primary),
                                  label: Text(
                                    provider.dateFilter == 'monthly_picker' && provider.selectedMonth != null
                                        ? 'Month: ${DateFormat('MMM yyyy').format(DateTime(provider.selectedYear!, provider.selectedMonth!))}'
                                        : 'Pick Month...',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: provider.dateFilter == 'monthly_picker' ? FontWeight.bold : FontWeight.normal,
                                      color: provider.dateFilter == 'monthly_picker' ? AppColors.primary : null,
                                    ),
                                  ),
                                  backgroundColor: provider.dateFilter == 'monthly_picker'
                                      ? AppColors.primary.withValues(alpha: 0.15)
                                      : null,
                                  onPressed: () => _showMonthPicker(context, provider),
                                ),
                                ActionChip(
                                  avatar: Icon(
                                    Icons.date_range,
                                    size: 16,
                                    color: provider.dateFilter == 'custom' ? AppColors.primary : Colors.grey,
                                  ),
                                  label: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        provider.dateFilter == 'custom' &&
                                                provider.customStartDate != null &&
                                                provider.customEndDate != null
                                            ? 'From: ${DateFormat('dd/MM/yy').format(provider.customStartDate!)} To: ${DateFormat('dd/MM/yy').format(provider.customEndDate!)}'
                                            : 'From - To Date...',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: provider.dateFilter == 'custom' ? FontWeight.bold : FontWeight.normal,
                                          color: provider.dateFilter == 'custom' ? AppColors.primary : null,
                                        ),
                                      ),
                                      if (provider.dateFilter == 'custom') ...[
                                        const SizedBox(width: 4),
                                        InkWell(
                                          onTap: () => provider.setDateFilter('all'),
                                          child: Icon(Icons.close, size: 14, color: AppColors.primary),
                                        ),
                                      ],
                                    ],
                                  ),
                                  backgroundColor: provider.dateFilter == 'custom'
                                      ? AppColors.primary.withValues(alpha: 0.15)
                                      : null,
                                  onPressed: () => _showCustomDateRangePicker(context, provider),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            const Text(
                              'Sort Order',
                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.grey),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                ActionChip(
                                  avatar: Icon(
                                    provider.sortField == ChallanSortField.date
                                        ? (provider.sortAscending ? Icons.arrow_upward : Icons.arrow_downward)
                                        : Icons.calendar_today,
                                    size: 15,
                                    color: provider.sortField == ChallanSortField.date ? AppColors.primary : Colors.grey,
                                  ),
                                  label: Text(
                                    provider.sortField == ChallanSortField.date
                                        ? (provider.sortAscending ? 'Date: Oldest ↑' : 'Date: Newest ↓')
                                        : 'Date Wise',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: provider.sortField == ChallanSortField.date ? FontWeight.bold : FontWeight.normal,
                                      color: provider.sortField == ChallanSortField.date ? AppColors.primary : null,
                                    ),
                                  ),
                                  backgroundColor: provider.sortField == ChallanSortField.date
                                      ? AppColors.primary.withValues(alpha: 0.15)
                                      : null,
                                  onPressed: () => provider.setSortField(ChallanSortField.date),
                                ),
                                ActionChip(
                                  avatar: Icon(
                                    provider.sortField == ChallanSortField.challanNo
                                        ? (provider.sortAscending ? Icons.arrow_upward : Icons.arrow_downward)
                                        : Icons.tag,
                                    size: 15,
                                    color: provider.sortField == ChallanSortField.challanNo ? AppColors.primary : Colors.grey,
                                  ),
                                  label: Text(
                                    provider.sortField == ChallanSortField.challanNo
                                        ? (provider.sortAscending ? 'Challan #: 1→9 ↑' : 'Challan #: 9→1 ↓')
                                        : 'Challan # Wise',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: provider.sortField == ChallanSortField.challanNo ? FontWeight.bold : FontWeight.normal,
                                      color: provider.sortField == ChallanSortField.challanNo ? AppColors.primary : null,
                                    ),
                                  ),
                                  backgroundColor: provider.sortField == ChallanSortField.challanNo
                                      ? AppColors.primary.withValues(alpha: 0.15)
                                      : null,
                                  onPressed: () => provider.setSortField(ChallanSortField.challanNo),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          ),
                          onPressed: () => Navigator.of(sheetCtx).pop(),
                          child: Text(
                            'Apply Filters (${provider.filteredChallans.length} Records)',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            );
          },
        );
      },
    );
  }
}
