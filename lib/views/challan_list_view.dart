import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../constants/app_strings.dart';
import '../models/challan_entry.dart';
import '../providers/auth_provider.dart';
import '../providers/challan_provider.dart';
import '../theme/app_colors.dart';
import '../widgets/app_snack_bar.dart';
import '../widgets/challan/challan_ui.dart';
import '../widgets/common/app_ui.dart';
import '../widgets/password_confirmation_dialog.dart';
import '../widgets/table_pagination_footer.dart';

class ChallanListView extends StatefulWidget {
  const ChallanListView({super.key});

  @override
  State<ChallanListView> createState() => _ChallanListViewState();
}

class _ChallanListViewState extends State<ChallanListView> {
  int? _selectedRowIndex = 0;
  int _currentPage = 0;
  int _pageSize = 50;
  bool _overdueExpanded = false;
  bool _chequeAlertExpanded = false;
  final Set<String> _checkedChallanIds = {};
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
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
                          onPressed: () => setDialogState(
                            () => selectedIds.addAll(parties.map((p) => p.id)),
                          ),
                          child: const Text('Select All'),
                        ),
                        TextButton(
                          onPressed: () => setDialogState(selectedIds.clear),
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
                      return CheckboxListTile(
                        dense: true,
                        title: Text(p.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                        subtitle: Text(p.phone.isNotEmpty ? p.phone : p.address),
                        value: selectedIds.contains(p.id),
                        onChanged: (val) => setDialogState(() {
                          if (val == true) {
                            selectedIds.add(p.id);
                          } else {
                            selectedIds.remove(p.id);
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
                provider.setSelectedPartyIds(selectedIds);
                Navigator.of(ctx).pop();
              },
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
              child: const Text(AppStrings.cancel),
            ),
            AppPrimaryButton(
              label: 'Apply Month Filter',
              onPressed: () {
                provider.setMonthlyFilter(selectedMonth, selectedYear);
                Navigator.of(ctx).pop();
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showCustomDateRangePicker(
    BuildContext context,
    ChallanProvider provider,
  ) async {
    final picked = await ChallanDialogsHelper.pickCustomDateRange(
      context,
      initialStart: provider.customStartDate,
      initialEnd: provider.customEndDate,
    );
    if (picked != null) {
      provider.setDateFilter('custom', start: picked.start, end: picked.end);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ChallanProvider>();
    final auth = context.read<AuthProvider>();
    final entries = provider.filteredChallans;
    final isMobile = MediaQuery.of(context).size.width < 768;

    return Scaffold(
      backgroundColor: AppColors.transparent,
      body: SingleChildScrollView(
        padding: EdgeInsets.all(isMobile ? 12 : 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppSectionHeader(
              title: AppStrings.challanLedgerTitle,
              subtitle: AppStrings.challanLedgerSubtitle,
              actions: [
                AppRightFilterButton(
                  activeCount: (provider.searchQuery.trim().isNotEmpty ? 1 : 0) +
                      (provider.selectedPartyIds.isNotEmpty ? 1 : 0) +
                      (provider.paymentOptionFilter != null ? 1 : 0) +
                      (provider.statusFilter != null ? 1 : 0) +
                      (provider.dateFilter != 'recent2days' ? 1 : 0),
                  label: 'Filters',
                  onPressed: () {
                    showAppRightFilterDrawer(
                      context,
                      title: 'Challan Filters',
                      onReset: () => provider.resetFilters(),
                      builder: (ctx, setDrawerState) {
                        final p = ctx.watch<ChallanProvider>();
                        return _buildFilterToolbar(
                          ctx,
                          p,
                          p.filteredChallans,
                          p.parties,
                          true,
                        );
                      },
                    );
                  },
                ),
                if (auth.canExportReports)
                  AppSecondaryButton(
                    label: isMobile ? AppStrings.exportPdfExcel : 'Generate PDF / Excel',
                    icon: Icons.picture_as_pdf,
                    borderColor: AppColors.primary,
                    onPressed: () => ChallanDialogsHelper.openExportDialog(context),
                  ),
                if (auth.canCreateChallan)
                  AppPrimaryButton(
                    label: isMobile ? AppStrings.addEntry : AppStrings.addChallanEntry,
                    icon: Icons.add_circle,
                    onPressed: () => ChallanDialogsHelper.openAddDialog(context),
                  ),
              ],
            ),
            const SizedBox(height: 18),

            // 4 SUMMARY KPI CARDS
            ChallanKpiGrid(
              totalChallanAmount: provider.totalChallanAmount,
              totalPaidOrReceivedAmount: provider.totalPaidAmount,
              totalGstAmount: provider.totalGstAmount,
              totalUnpaidAmount: provider.totalUnpaidAmount,
              unpaidCount: provider.unpaidWarningCount,
            ),
            const SizedBox(height: 10),

            // OVERDUE WARNING BANNER
            if (provider.overdueChallans.isNotEmpty) ...[
              ChallanOverdueBanner(
                overdueList: provider.overdueChallans,
                overdueTotal: provider.overdueAmount,
                isExpanded: _overdueExpanded,
                isOverdueFilterActive: provider.statusFilter == 'overdue',
                onToggleExpanded: () => setState(() => _overdueExpanded = !_overdueExpanded),
                onToggleOverdueFilter: () => provider.setStatusFilter(
                  provider.statusFilter == 'overdue' ? null : 'overdue',
                ),
                onEditChallan: (item) => ChallanDialogsHelper.openEditDialog(context, item),
              ),
              const SizedBox(height: 10),
            ],

            // CHEQUE DUE & BOUNCE REMINDER BANNER
            ChallanChequeAlertBanner(
              allChallans: provider.challans,
              isExpanded: _chequeAlertExpanded,
              onToggleExpand: () => setState(() => _chequeAlertExpanded = !_chequeAlertExpanded),
              onFilterBounced: () => provider.setStatusFilter(
                provider.statusFilter == 'bounced' ? null : 'bounced',
              ),
              onMarkCleared: (c) async {
                final chq = c.chequeDetails;
                if (chq == null) return;
                await provider.updateChallan(
                  c.copyWith(chequeDetails: chq.copyWith(status: ChequeStatus.cleared)),
                );
              },
              onMarkBounced: (c) async {
                final chq = c.chequeDetails;
                if (chq == null) return;
                await provider.updateChallan(
                  c.copyWith(chequeDetails: chq.copyWith(status: ChequeStatus.bounced)),
                );
              },
            ),

            // ACTIVE FILTER BANNER + VIEW SWITCHER
            _buildActiveFilterBanner(context, provider, entries.length, isMobile),
            const SizedBox(height: 12),

            if (_checkedChallanIds.isNotEmpty) ...[
              AppCard(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                borderColor: AppColors.warningText.withValues(alpha: 0.45),
                child: Row(
                  children: [
                    Icon(Icons.checklist_rounded, size: 18, color: AppColors.primary),
                    const SizedBox(width: 8),
                    Text(
                      '${_checkedChallanIds.length} Challan(s) selected',
                      style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold),
                    ),
                    const Spacer(),
                    TextButton(
                      onPressed: () => setState(() => _checkedChallanIds.clear()),
                      child: const Text('Clear', style: TextStyle(fontSize: 12)),
                    ),
                    const SizedBox(width: 8),
                    if (auth.canDelete)
                      AppDangerButton(
                        label: 'Delete Selected (${_checkedChallanIds.length})',
                        icon: Icons.delete_outline,
                        filled: true,
                        onPressed: () async {
                          final ids = _checkedChallanIds.toList();
                          final ok = await promptPasswordConfirmation(
                            context,
                            title: 'Move ${ids.length} Challans to Recycle Bin',
                            message:
                                'Move ${ids.length} selected Challans to Recycle Bin? You can restore them anytime.',
                            actionLabel: 'Move to Bin',
                            icon: Icons.delete_outline,
                            iconColor: AppColors.warningText,
                          );
                          if (!ok || !context.mounted) return;
                          await provider.moveMultipleChallansToBin(ids);
                          if (!context.mounted) return;
                          setState(() => _checkedChallanIds.clear());
                          AppSnackBar.show(
                            context,
                            message: 'Moved ${ids.length} Challans to Recycle Bin.',
                          );
                        },
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
            ],

            // LEDGER RECORDS LIST
            if (entries.isEmpty)
              AppEmptyState(
                icon: Icons.receipt_long_outlined,
                title: provider.challans.isEmpty
                    ? AppStrings.noChallansRecorded
                    : AppStrings.noChallansMatch,
                subtitle: provider.challans.isEmpty
                    ? AppStrings.noChallansHintEmpty
                    : AppStrings.noChallansHintFiltered,
                action: auth.canCreateChallan
                    ? AppPrimaryButton(
                        label: AppStrings.addChallanEntry,
                        icon: Icons.add,
                        onPressed: () => ChallanDialogsHelper.openAddDialog(context),
                      )
                    : null,
              )
            else
              _buildRecordsContent(context, provider, entries, isMobile),
          ],
        ),
      ),
    );
  }

  Widget _buildFilterToolbar(
    BuildContext context,
    ChallanProvider provider,
    List<ChallanEntry> entries,
    List parties,
    bool isMobile,
  ) {
    return Card(
      child: Padding(
        padding: EdgeInsets.all(isMobile ? 12 : 16),
        child: Column(
          children: [
            if (isMobile)
              _buildMobileSearchRow(context, provider)
            else ...[
              Row(
                children: [
                  Expanded(
                    flex: 4,
                    child: AppSearchField(
                      controller: _searchController,
                      hintText: 'Search by Challan No, Party, GST Bill, or Cheque...',
                      currentQuery: provider.searchQuery,
                      tableItemCount: entries.length,
                      selectedTableIndex: _selectedRowIndex,
                      onSelectTableIndex: (idx) => setState(() => _selectedRowIndex = idx),
                      onChanged: (val) {
                        if (_selectedRowIndex != null) {
                          setState(() => _selectedRowIndex = null);
                        }
                        provider.setSearchQuery(val);
                      },
                      onClear: () {
                        _searchController.clear();
                        setState(() => _selectedRowIndex = null);
                        provider.setSearchQuery('');
                      },
                      onSubmitted: (_) {
                        final list = provider.filteredChallans;
                        if (_selectedRowIndex != null &&
                            _selectedRowIndex! >= 0 &&
                            _selectedRowIndex! < list.length) {
                          ChallanDialogsHelper.openViewDialog(context, list[_selectedRowIndex!]);
                        }
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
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
                      onChanged: provider.setSelectedPartyId,
                    ),
                  ),
                  const SizedBox(width: 8),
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
                            : AppColors.dividerLine(context, alpha: 0.3),
                      ),
                      backgroundColor: provider.selectedPartyIds.length > 1
                          ? AppColors.primary.withValues(alpha: 0.1)
                          : null,
                    ),
                  ),
                  const SizedBox(width: 12),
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
                      onChanged: provider.setPaymentOptionFilter,
                    ),
                  ),
                  const SizedBox(width: 12),
                  IconButton.filledTonal(
                    tooltip: AppStrings.resetAllFilters,
                    icon: const Icon(Icons.filter_alt_off, size: 18),
                    onPressed: () {
                      _searchController.clear();
                      provider.resetFilters();
                    },
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _buildFilterChipsWrap(context, provider),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildMobileSearchRow(BuildContext context, ChallanProvider provider) {
    int activeFilterCount = 0;
    if (provider.selectedPartyIds.isNotEmpty) activeFilterCount++;
    if (provider.paymentOptionFilter != null) activeFilterCount++;
    if (provider.statusFilter != null && provider.statusFilter != 'all') activeFilterCount++;
    if (provider.dateFilter != 'all') activeFilterCount++;

    return Row(
      children: [
        Expanded(
          child: AppSearchField(
            controller: _searchController,
            hintText: 'Search Challan, Party, GST...',
            currentQuery: provider.searchQuery,
            onChanged: provider.setSearchQuery,
            onClear: () {
              _searchController.clear();
              provider.setSearchQuery('');
            },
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
            backgroundColor:
                activeFilterCount > 0 ? AppColors.primary.withValues(alpha: 0.16) : null,
            foregroundColor: activeFilterCount > 0 ? AppColors.primary : null,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        ),
        if (activeFilterCount > 0 || provider.searchQuery.isNotEmpty) ...[
          const SizedBox(width: 6),
          IconButton.filledTonal(
            tooltip: AppStrings.resetFilters,
            icon: const Icon(Icons.filter_alt_off, size: 18),
            onPressed: () {
              _searchController.clear();
              provider.resetFilters();
            },
          ),
        ],
      ],
    );
  }

  Widget _buildFilterChipsWrap(BuildContext context, ChallanProvider provider) {
    return Wrap(
      spacing: 8,
      runSpacing: 10,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        const Text(
          AppStrings.statusLabel,
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.grey),
        ),
        _buildStatusChip(provider, 'all', AppStrings.filterAll),
        _buildStatusChip(provider, 'paid', AppStrings.filterPaid, color: AppColors.successText),
        _buildStatusChip(
          provider,
          'unpaid',
          AppStrings.filterUnpaidWarning,
          color: AppColors.warningText,
        ),
        if (provider.overdueCount > 0)
          _buildStatusChip(
            provider,
            'overdue',
            'Overdue (${provider.overdueCount}) 🚨',
            color: AppColors.overdueRed,
          ),
        _buildStatusChip(provider, 'bounced', AppStrings.filterBounced, color: AppColors.warningText),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 4),
          child: Text('•', style: TextStyle(color: AppColors.grey, fontWeight: FontWeight.bold)),
        ),
        const Text(
          AppStrings.periodLabel,
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.grey),
        ),
        _buildDateChip(provider, 'recent2days', 'Today & Yesterday'),
        _buildDateChip(provider, 'all', AppStrings.filterAllTime),
        _buildDateChip(provider, 'today', AppStrings.filterToday),
        _buildDateChip(provider, 'week', AppStrings.filterLast7Days),
        _buildDateChip(provider, 'month', AppStrings.filterLast30Days),
        _buildMonthChip(context, provider),
        _buildCustomRangeChip(context, provider),
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 4),
          child: Text('•', style: TextStyle(color: AppColors.grey, fontWeight: FontWeight.bold)),
        ),
        _buildSortChip(
          active: provider.sortField == ChallanSortField.date,
          ascending: provider.sortAscending,
          activeLabel:
              provider.sortAscending ? AppStrings.sortDateOldest : AppStrings.sortDateNewest,
          inactiveLabel: AppStrings.sortDateWise,
          inactiveIcon: Icons.calendar_today,
          onPressed: () => provider.setSortField(ChallanSortField.date),
        ),
        const SizedBox(width: 6),
        _buildSortChip(
          active: provider.sortField == ChallanSortField.challanNo,
          ascending: provider.sortAscending,
          activeLabel:
              provider.sortAscending ? AppStrings.sortChallanAsc : AppStrings.sortChallanDesc,
          inactiveLabel: AppStrings.sortChallanWise,
          inactiveIcon: Icons.tag,
          onPressed: () => provider.setSortField(ChallanSortField.challanNo),
        ),
      ],
    );
  }

  Widget _buildActiveFilterBanner(
    BuildContext context,
    ChallanProvider provider,
    int count,
    bool isMobile,
  ) {
    final exportLink = InkWell(
      onTap: () => ChallanDialogsHelper.openExportDialog(context),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.download_rounded, size: 15, color: AppColors.primary),
          const SizedBox(width: 4),
          Text(
            AppStrings.export,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: AppColors.primary,
            ),
          ),
        ],
      ),
    );

    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      borderRadius: 8,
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
                        'Showing: ${provider.activeFilterSummary} ($count)',
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    exportLink,
                  ],
                ),
              ],
            )
          : Row(
              children: [
                Icon(Icons.filter_list, size: 16, color: AppColors.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Showing: ${provider.activeFilterSummary} ($count records)',
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 12),
                exportLink,
              ],
            ),
    );
  }

  Widget _buildRecordsContent(
    BuildContext context,
    ChallanProvider provider,
    List<ChallanEntry> entries,
    bool isMobile,
  ) {
    final totalCount = entries.length;
    final effectiveSize = _pageSize <= 0 ? totalCount : _pageSize;
    final totalPages = totalCount == 0 ? 1 : (totalCount / effectiveSize).ceil();
    final safePage = _currentPage.clamp(0, totalPages - 1);
    final startIdx = safePage * effectiveSize;
    final endIdx = (startIdx + effectiveSize).clamp(0, totalCount);
    final pageEntries = (_pageSize <= 0 || totalCount <= _pageSize)
        ? entries
        : entries.sublist(startIdx, endIdx);

    final content = ChallanExcelTable(
      entries: pageEntries,
      startSerialIndex: startIdx,
      selectedRowIndex: _selectedRowIndex,
      sortField: provider.sortField,
      sortAscending: provider.sortAscending,
      showPartyColumn: true,
      checkedIds: _checkedChallanIds,
      onToggleCheck: (item) => setState(() {
        if (_checkedChallanIds.contains(item.id)) {
          _checkedChallanIds.remove(item.id);
        } else {
          _checkedChallanIds.add(item.id);
        }
      }),
      onToggleSelectAll: (selectAll) => setState(() {
        if (selectAll) {
          _checkedChallanIds.addAll(pageEntries.map((e) => e.id));
        } else {
          _checkedChallanIds.removeAll(pageEntries.map((e) => e.id));
        }
      }),
      onSelectRow: (idx) => setState(() => _selectedRowIndex = idx),
      onToggleSort: provider.setSortField,
      onView: (item) => ChallanDialogsHelper.openViewDialog(context, item),
      onEdit: (item) => ChallanDialogsHelper.openEditDialog(context, item),
      onPrint: (item) => ChallanDialogsHelper.openInvoiceDialog(context, item),
      onDelete: (item) => ChallanDialogsHelper.confirmDelete(context, item),
    );

    if (totalCount <= 50) return content;

    return Column(
      children: [
        content,
        const SizedBox(height: 12),
        TablePaginationFooter(
          totalCount: totalCount,
          currentPage: _currentPage,
          pageSize: _pageSize,
          onPageChanged: (p) => setState(() {
            _currentPage = p;
            _selectedRowIndex = null;
          }),
          onPageSizeChanged: (s) => setState(() {
            _pageSize = s;
            _currentPage = 0;
            _selectedRowIndex = null;
          }),
        ),
      ],
    );
  }

  Widget _buildStatusChip(
    ChallanProvider provider,
    String value,
    String label, {
    Color? color,
  }) {
    final isSelected = (provider.statusFilter ?? 'all') == value;
    return AppFilterChip(
      label: label,
      selected: isSelected,
      accentColor: color,
      onSelected: (_) => provider.setStatusFilter(value == 'all' ? null : value),
    );
  }

  Widget _buildDateChip(ChallanProvider provider, String value, String label) {
    return AppFilterChip(
      label: label,
      selected: provider.dateFilter == value,
      onSelected: (_) => provider.setDateFilter(value),
    );
  }

  Widget _buildMonthChip(BuildContext context, ChallanProvider provider) {
    final isSelected =
        provider.dateFilter == 'monthly_picker' && provider.selectedMonth != null;
    return ActionChip(
      avatar: Icon(Icons.calendar_month, size: 16, color: AppColors.primary),
      label: Text(
        isSelected
            ? 'Month: ${DateFormat('MMM yyyy').format(DateTime(provider.selectedYear!, provider.selectedMonth!))}'
            : AppStrings.filterPickMonth,
        style: TextStyle(
          fontSize: 12,
          fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
          color: isSelected ? AppColors.primary : null,
        ),
      ),
      backgroundColor: isSelected ? AppColors.primary.withValues(alpha: 0.15) : null,
      onPressed: () => _showMonthPicker(context, provider),
    );
  }

  Widget _buildCustomRangeChip(BuildContext context, ChallanProvider provider) {
    final isSelected = provider.dateFilter == 'custom' &&
        provider.customStartDate != null &&
        provider.customEndDate != null;
    return ActionChip(
      avatar: Icon(
        Icons.date_range,
        size: 16,
        color: provider.dateFilter == 'custom' ? AppColors.primary : AppColors.grey,
      ),
      label: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            isSelected
                ? 'From: ${DateFormat('dd/MM/yy').format(provider.customStartDate!)} To: ${DateFormat('dd/MM/yy').format(provider.customEndDate!)}'
                : AppStrings.filterCustomRange,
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
      backgroundColor:
          provider.dateFilter == 'custom' ? AppColors.primary.withValues(alpha: 0.15) : null,
      onPressed: () => _showCustomDateRangePicker(context, provider),
    );
  }

  Widget _buildSortChip({
    required bool active,
    required bool ascending,
    required String activeLabel,
    required String inactiveLabel,
    required IconData inactiveIcon,
    required VoidCallback onPressed,
  }) {
    return ActionChip(
      avatar: Icon(
        active ? (ascending ? Icons.arrow_upward : Icons.arrow_downward) : inactiveIcon,
        size: 15,
        color: active ? AppColors.primary : AppColors.grey,
      ),
      label: Text(
        active ? activeLabel : inactiveLabel,
        style: TextStyle(
          fontSize: 12,
          fontWeight: active ? FontWeight.bold : FontWeight.normal,
          color: active ? AppColors.primary : null,
        ),
      ),
      backgroundColor: active ? AppColors.primary.withValues(alpha: 0.15) : null,
      onPressed: onPressed,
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
                              const Text(
                                'Filter & Sort Challans',
                                style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                              ),
                            ],
                          ),
                          TextButton.icon(
                            onPressed: provider.resetFilters,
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
                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.grey),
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
                                    onChanged: provider.setSelectedPartyId,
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
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            const Text(
                              'Payment Mode',
                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.grey),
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
                              onChanged: provider.setPaymentOptionFilter,
                            ),
                            const SizedBox(height: 16),
                            _buildFilterChipsWrap(ctx, provider),
                          ],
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
