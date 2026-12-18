import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../constants/app_strings.dart';
import '../models/challan_entry.dart';
import '../models/party.dart';
import '../providers/auth_provider.dart';
import '../providers/challan_provider.dart';
import '../theme/app_colors.dart';
import '../utils/formatters.dart';
import '../widgets/add_edit_party_dialog.dart';
import '../widgets/challan/challan_ui.dart';
import '../widgets/common/app_ui.dart';
import '../widgets/table_pagination_footer.dart';

class PartyLedgerDetailView extends StatefulWidget {
  final String partyId;

  const PartyLedgerDetailView({super.key, required this.partyId});

  @override
  State<PartyLedgerDetailView> createState() => _PartyLedgerDetailViewState();
}

class _PartyLedgerDetailViewState extends State<PartyLedgerDetailView> {
  String _searchQuery = '';
  PaymentOption? _paymentOptionFilter;
  String? _statusFilter;
  String _dateFilter = 'all';
  DateTime? _customStartDate;
  DateTime? _customEndDate;
  int? _selectedMonth;
  int? _selectedYear;
  ChallanSortField _sortField = ChallanSortField.date;
  bool _sortAscending = false;
  int? _selectedRowIndex = 0;
  int _currentPage = 0;
  int _pageSize = 50;
  bool _overdueExpanded = false;
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _resetFilters() {
    setState(() {
      _searchQuery = '';
      _searchController.clear();
      _paymentOptionFilter = null;
      _statusFilter = null;
      _dateFilter = 'all';
      _customStartDate = null;
      _customEndDate = null;
      _selectedMonth = null;
      _selectedYear = null;
      _sortField = ChallanSortField.date;
      _sortAscending = false;
      _currentPage = 0;
      _selectedRowIndex = 0;
    });
  }

  void _toggleSort(ChallanSortField field) {
    setState(() {
      if (_sortField == field) {
        _sortAscending = !_sortAscending;
      } else {
        _sortField = field;
        _sortAscending = field == ChallanSortField.challanNo;
      }
    });
  }

  void _showMonthPicker(BuildContext context, List<ChallanEntry> partyChallans) {
    final Set<String> seen = {};
    final List<DateTime> months = [];
    for (var c in partyChallans) {
      final key = '${c.date.year}-${c.date.month}';
      if (seen.add(key)) {
        months.add(DateTime(c.date.year, c.date.month, 1));
      }
    }
    months.sort((a, b) => b.compareTo(a));
    if (months.isEmpty) {
      final now = DateTime.now();
      months.add(DateTime(now.year, now.month, 1));
    }

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            Icon(Icons.calendar_month, color: AppColors.primary),
            const SizedBox(width: 8),
            const Text('Select Ledger Month'),
          ],
        ),
        content: SizedBox(
          width: 320,
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: months.length,
            itemBuilder: (context, i) {
              final m = months[i];
              final label = DateFormat('MMMM yyyy').format(m);
              final isCurrent = _dateFilter == 'monthly_picker' &&
                  _selectedMonth == m.month &&
                  _selectedYear == m.year;

              return ListTile(
                leading: Icon(
                  isCurrent ? Icons.check_circle : Icons.calendar_today_outlined,
                  color: isCurrent ? AppColors.primary : AppColors.grey,
                  size: 20,
                ),
                title: Text(
                  label,
                  style: TextStyle(
                    fontWeight: isCurrent ? FontWeight.bold : FontWeight.normal,
                    color: isCurrent ? AppColors.primary : null,
                  ),
                ),
                onTap: () {
                  setState(() {
                    _dateFilter = 'monthly_picker';
                    _selectedMonth = m.month;
                    _selectedYear = m.year;
                  });
                  Navigator.of(ctx).pop();
                },
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () {
              setState(() {
                _dateFilter = 'all';
                _selectedMonth = null;
                _selectedYear = null;
              });
              Navigator.of(ctx).pop();
            },
            child: const Text('Show All Months'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text(AppStrings.cancel),
          ),
        ],
      ),
    );
  }

  Future<void> _showCustomDateRangePicker(BuildContext context) async {
    final picked = await ChallanDialogsHelper.pickCustomDateRange(
      context,
      initialStart: _customStartDate,
      initialEnd: _customEndDate,
    );
    if (picked != null && mounted) {
      setState(() {
        _dateFilter = 'custom';
        _customStartDate = picked.start;
        _customEndDate = picked.end;
        _selectedMonth = null;
        _selectedYear = null;
      });
    }
  }

  List<ChallanEntry> _applyLocalFilters(List<ChallanEntry> allPartyChallans) {
    final now = DateTime.now();
    final filtered = allPartyChallans.where((item) {
      if (_searchQuery.isNotEmpty) {
        final q = _searchQuery.toLowerCase();
        final matchChallan = item.challanNo.toLowerCase().contains(q);
        final matchGst = item.gstBillNo.toLowerCase().contains(q);
        final matchNotes = item.notes.toLowerCase().contains(q);
        final matchDesign = item.designNo.toLowerCase().contains(q);
        final matchCheque = item.chequeDetails?.chequeNo.toLowerCase().contains(q) ?? false;
        final matchBank = item.chequeDetails?.bankName.toLowerCase().contains(q) ?? false;
        if (!matchChallan &&
            !matchGst &&
            !matchNotes &&
            !matchDesign &&
            !matchCheque &&
            !matchBank) {
          return false;
        }
      }
      if (_paymentOptionFilter != null && item.paymentOption != _paymentOptionFilter) {
        return false;
      }
      if (_statusFilter != null && _statusFilter != 'all') {
        if (_statusFilter == 'unpaid' && !item.isPending && !item.hasWarning) return false;
        if (_statusFilter == 'overdue' && (item.isFullyPaid || !item.isPaymentOverdue)) {
          return false;
        }
        if (_statusFilter == 'paid' && !item.isFullyPaid) return false;
        if (_statusFilter == 'bounced' && item.chequeDetails?.status != ChequeStatus.bounced) {
          return false;
        }
      }
      if (_dateFilter == 'today') {
        if (item.date.year != now.year ||
            item.date.month != now.month ||
            item.date.day != now.day) {
          return false;
        }
      } else if (_dateFilter == 'week') {
        if (item.date.isBefore(now.subtract(const Duration(days: 7)))) return false;
      } else if (_dateFilter == 'month') {
        if (item.date.isBefore(now.subtract(const Duration(days: 30)))) return false;
      } else if (_dateFilter == 'monthly_picker' &&
          _selectedMonth != null &&
          _selectedYear != null) {
        if (item.date.month != _selectedMonth || item.date.year != _selectedYear) {
          return false;
        }
      } else if (_dateFilter == 'custom' &&
          _customStartDate != null &&
          _customEndDate != null) {
        final start = DateTime(_customStartDate!.year, _customStartDate!.month, _customStartDate!.day);
        final end = DateTime(
          _customEndDate!.year,
          _customEndDate!.month,
          _customEndDate!.day,
          23,
          59,
          59,
          999,
        );
        if (item.date.isBefore(start) || item.date.isAfter(end)) return false;
      }
      return true;
    }).toList();

    if (_sortField == ChallanSortField.challanNo) {
      filtered.sort(
        (a, b) => Formatters.compareChallanNumbers(
          a.challanNo,
          b.challanNo,
          ascending: _sortAscending,
        ),
      );
    } else {
      filtered.sort(
        (a, b) => _sortAscending ? a.date.compareTo(b.date) : b.date.compareTo(a.date),
      );
    }
    return filtered;
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ChallanProvider>();
    final auth = context.watch<AuthProvider>();

    final partyList = provider.parties.where((p) => p.id == widget.partyId).toList();
    if (partyList.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('Party Not Found')),
        body: Center(
          child: AppEmptyState(
            icon: Icons.person_off,
            title: 'Party record does not exist or has been deleted.',
            subtitle: '',
            action: AppPrimaryButton(
              label: 'Back to Parties Directory',
              icon: Icons.arrow_back,
              onPressed: () => Navigator.of(context).pop(),
            ),
          ),
        ),
      );
    }

    final party = partyList.first;
    final allPartyChallans = provider.challans.where((c) => c.partyId == party.id).toList();

    double totalChallanAmt = 0, totalGstAmt = 0, totalUnpaid = 0, totalReceived = 0;
    int unpaidCount = 0;
    final overduePartyChallans = <ChallanEntry>[];
    double overdueTotal = 0;

    for (final c in allPartyChallans) {
      totalChallanAmt += c.challanAmount;
      totalGstAmt += c.gstAmount;
      if (c.paymentOption == PaymentOption.cash) {
        totalReceived += c.paidAmount;
        if (c.remainingAmount > 0.001) {
          totalUnpaid += c.remainingAmount;
          unpaidCount++;
        }
      } else if (c.chequeDetails?.status == ChequeStatus.cleared) {
        totalReceived += c.finalAmount;
      } else {
        totalUnpaid += c.finalAmount;
        unpaidCount++;
      }
      if (!c.isFullyPaid && c.isPaymentOverdue) {
        overduePartyChallans.add(c);
        overdueTotal += c.paymentOption == PaymentOption.cash ? c.remainingAmount : c.finalAmount;
      }
    }

    final filtered = _applyLocalFilters(allPartyChallans);
    final isMobile = MediaQuery.of(context).size.width < 768;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: 'Back to Parties Directory',
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              provider.formatCasedText(party.name),
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
            ),
            Text(
              '${AppStrings.partyLedgerPrefix} • ${allPartyChallans.length} Entries',
              style: TextStyle(
                fontSize: 12,
                color: AppColors.mutedBodyText(context),
              ),
            ),
          ],
        ),
        actions: [
          if (auth.canExportReports)
            isMobile
                ? IconButton(
                    icon: Icon(Icons.picture_as_pdf, color: AppColors.primary),
                    tooltip: 'Export Party Ledger',
                    onPressed: () =>
                        ChallanDialogsHelper.openExportDialog(context, initialPartyId: widget.partyId),
                  )
                : AppSecondaryButton(
                    label: 'Export Party Ledger',
                    icon: Icons.picture_as_pdf,
                    onPressed: () =>
                        ChallanDialogsHelper.openExportDialog(context, initialPartyId: widget.partyId),
                  ),
          if (auth.canCreateChallan) ...[
            const SizedBox(width: 6),
            isMobile
                ? IconButton(
                    icon: Icon(Icons.add_circle, color: AppColors.primary),
                    tooltip: 'Add Challan',
                    onPressed: () => ChallanDialogsHelper.openAddDialog(context, initialParty: party),
                  )
                : AppPrimaryButton(
                    label: 'Add Challan',
                    icon: Icons.add_circle,
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    onPressed: () => ChallanDialogsHelper.openAddDialog(context, initialParty: party),
                  ),
          ],
          const SizedBox(width: 12),
        ],
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.all(isMobile ? 12 : 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildPartyHeaderCard(context, provider, party),
            const SizedBox(height: 16),
            ChallanKpiGrid(
              totalChallanAmount: totalChallanAmt,
              totalPaidOrReceivedAmount: totalReceived,
              secondCardTitle: 'TOTAL RECEIVED / PAID',
              totalGstAmount: totalGstAmt,
              totalUnpaidAmount: totalUnpaid,
              unpaidCount: unpaidCount,
            ),
            const SizedBox(height: 12),
            if (overduePartyChallans.isNotEmpty) ...[
              ChallanOverdueBanner(
                overdueList: overduePartyChallans,
                overdueTotal: overdueTotal,
                isExpanded: _overdueExpanded,
                isOverdueFilterActive: _statusFilter == 'overdue',
                onToggleExpanded: () => setState(() => _overdueExpanded = !_overdueExpanded),
                onToggleOverdueFilter: () => setState(
                  () => _statusFilter = _statusFilter == 'overdue' ? null : 'overdue',
                ),
                onEditChallan: (item) => ChallanDialogsHelper.openEditDialog(context, item),
              ),
              const SizedBox(height: 12),
            ],
            _buildFilterToolbar(context, allPartyChallans, overduePartyChallans.length, filtered, isMobile),
            const SizedBox(height: 12),
            _buildSummaryHeader(context, provider, filtered.length, isMobile),
            const SizedBox(height: 12),
            if (filtered.isEmpty)
              AppEmptyState(
                icon: Icons.receipt_long_outlined,
                title: allPartyChallans.isEmpty
                    ? 'No transactions found for ${party.name}'
                    : AppStrings.noChallansMatch,
                subtitle: 'Tap "Add Challan" to record a new entry for this party.',
                action: auth.canCreateChallan
                    ? AppPrimaryButton(
                        label: 'Add Challan',
                        icon: Icons.add,
                        onPressed: () =>
                            ChallanDialogsHelper.openAddDialog(context, initialParty: party),
                      )
                    : null,
              )
            else
              _buildRecordsContent(context, provider, filtered, isMobile),
          ],
        ),
      ),
    );
  }

  Widget _buildPartyHeaderCard(
    BuildContext context,
    ChallanProvider provider,
    Party party,
  ) {
    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          CircleAvatar(
            radius: 26,
            backgroundColor: AppColors.primary.withValues(alpha: 0.12),
            foregroundColor: AppColors.primary,
            child: Text(
              party.name.isNotEmpty ? party.name[0].toUpperCase() : 'P',
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 10,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      provider.formatCasedText(party.name),
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                    if (party.gstNumber.isNotEmpty)
                      AppStatusBadge(
                        label: 'GSTIN: ${party.gstNumber}',
                        color: AppColors.primary,
                        borderColor: AppColors.primary.withValues(alpha: 0.3),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 16,
                  runSpacing: 4,
                  children: [
                    if (party.phone.isNotEmpty)
                      _MetaIconText(icon: Icons.phone, text: party.phone),
                    if (party.address.isNotEmpty)
                      _MetaIconText(icon: Icons.location_on, text: party.address),
                    _MetaIconText(
                      icon: Icons.calendar_today,
                      text: 'Registered: ${Formatters.date(party.createdAt)}',
                    ),
                  ],
                ),
              ],
            ),
          ),
          AppSecondaryButton(
            label: 'Edit Party Info',
            icon: Icons.edit,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            onPressed: () => showDialog(
              context: context,
              builder: (_) => AddEditPartyDialog(partyToEdit: party),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterToolbar(
    BuildContext context,
    List<ChallanEntry> allPartyChallans,
    int overdueCount,
    List<ChallanEntry> filtered,
    bool isMobile,
  ) {
    return Card(
      child: Padding(
        padding: EdgeInsets.all(isMobile ? 12 : 16),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  flex: 4,
                  child: AppSearchField(
                    controller: _searchController,
                    hintText: 'Search Challan No, GST Bill, Design, or Cheque...',
                    currentQuery: _searchQuery,
                    tableItemCount: filtered.length,
                    selectedTableIndex: _selectedRowIndex,
                    onSelectTableIndex: (idx) => setState(() => _selectedRowIndex = idx),
                    onChanged: (val) => setState(() {
                      _searchQuery = val;
                      _selectedRowIndex = null;
                    }),
                    onClear: () {
                      _searchController.clear();
                      setState(() {
                        _searchQuery = '';
                        _selectedRowIndex = null;
                      });
                    },
                  ),
                ),
                if (!isMobile) ...[
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: DropdownButtonFormField<PaymentOption?>(
                      initialValue: _paymentOptionFilter,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Payment Mode', isDense: true),
                      items: const [
                        DropdownMenuItem(value: null, child: Text('All Modes')),
                        DropdownMenuItem(value: PaymentOption.cash, child: Text('Cash Only')),
                        DropdownMenuItem(value: PaymentOption.cheque, child: Text('Cheque Only')),
                      ],
                      onChanged: (val) => setState(() => _paymentOptionFilter = val),
                    ),
                  ),
                ],
                const SizedBox(width: 8),
                IconButton.filledTonal(
                  tooltip: AppStrings.resetAllFilters,
                  icon: const Icon(Icons.filter_alt_off, size: 18),
                  onPressed: _resetFilters,
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                AppFilterChip(
                  label: AppStrings.filterAll,
                  selected: (_statusFilter ?? 'all') == 'all',
                  onSelected: (_) => setState(() => _statusFilter = null),
                ),
                AppFilterChip(
                  label: AppStrings.filterPaid,
                  selected: _statusFilter == 'paid',
                  accentColor: AppColors.successText,
                  onSelected: (_) => setState(() => _statusFilter = 'paid'),
                ),
                AppFilterChip(
                  label: AppStrings.filterUnpaidWarning,
                  selected: _statusFilter == 'unpaid',
                  accentColor: AppColors.warningText,
                  onSelected: (_) => setState(() => _statusFilter = 'unpaid'),
                ),
                if (overdueCount > 0)
                  AppFilterChip(
                    label: 'Overdue ($overdueCount) 🚨',
                    selected: _statusFilter == 'overdue',
                    accentColor: AppColors.overdueRed,
                    onSelected: (_) => setState(() => _statusFilter = 'overdue'),
                  ),
                AppFilterChip(
                  label: AppStrings.filterBounced,
                  selected: _statusFilter == 'bounced',
                  accentColor: AppColors.warningText,
                  onSelected: (_) => setState(() => _statusFilter = 'bounced'),
                ),
                const Text('•', style: TextStyle(color: AppColors.grey)),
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
                  label: AppStrings.filterLast7Days,
                  selected: _dateFilter == 'week',
                  onSelected: (_) => setState(() => _dateFilter = 'week'),
                ),
                AppFilterChip(
                  label: AppStrings.filterLast30Days,
                  selected: _dateFilter == 'month',
                  onSelected: (_) => setState(() => _dateFilter = 'month'),
                ),
                ActionChip(
                  avatar: Icon(Icons.calendar_month, size: 16, color: AppColors.primary),
                  label: Text(
                    _dateFilter == 'monthly_picker' && _selectedMonth != null
                        ? DateFormat('MMM yyyy').format(DateTime(_selectedYear!, _selectedMonth!))
                        : AppStrings.filterPickMonth,
                    style: const TextStyle(fontSize: 12),
                  ),
                  onPressed: () => _showMonthPicker(context, allPartyChallans),
                ),
                ActionChip(
                  avatar: Icon(Icons.date_range, size: 16, color: AppColors.primary),
                  label: Text(
                    _dateFilter == 'custom' && _customStartDate != null && _customEndDate != null
                        ? '${DateFormat('dd/MM/yy').format(_customStartDate!)} - ${DateFormat('dd/MM/yy').format(_customEndDate!)}'
                        : AppStrings.filterCustomRange,
                    style: const TextStyle(fontSize: 12),
                  ),
                  onPressed: () => _showCustomDateRangePicker(context),
                ),
                ActionChip(
                  avatar: Icon(
                    _sortField == ChallanSortField.date
                        ? (_sortAscending ? Icons.arrow_upward : Icons.arrow_downward)
                        : Icons.calendar_today,
                    size: 15,
                    color: _sortField == ChallanSortField.date ? AppColors.primary : AppColors.grey,
                  ),
                  label: Text(
                    _sortField == ChallanSortField.date
                        ? (_sortAscending ? AppStrings.sortDateOldest : AppStrings.sortDateNewest)
                        : AppStrings.sortDateWise,
                    style: const TextStyle(fontSize: 12),
                  ),
                  onPressed: () => _toggleSort(ChallanSortField.date),
                ),
                ActionChip(
                  avatar: Icon(
                    _sortField == ChallanSortField.challanNo
                        ? (_sortAscending ? Icons.arrow_upward : Icons.arrow_downward)
                        : Icons.tag,
                    size: 15,
                    color: _sortField == ChallanSortField.challanNo
                        ? AppColors.primary
                        : AppColors.grey,
                  ),
                  label: Text(
                    _sortField == ChallanSortField.challanNo
                        ? (_sortAscending ? AppStrings.sortChallanAsc : AppStrings.sortChallanDesc)
                        : AppStrings.sortChallanWise,
                    style: const TextStyle(fontSize: 12),
                  ),
                  onPressed: () => _toggleSort(ChallanSortField.challanNo),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSummaryHeader(
    BuildContext context,
    ChallanProvider provider,
    int count,
    bool isMobile,
  ) {
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      borderRadius: 8,
      child: Row(
        children: [
          Icon(Icons.filter_list, size: 16, color: AppColors.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Showing $count party challan entries',
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (count > 0 && !isMobile)
            ChallanViewModeSwitcher(
              currentMode: provider.viewMode,
              onModeChanged: provider.setViewMode,
            ),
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

    Widget content;
    if (isMobile || provider.viewMode == LedgerViewMode.cards) {
      content = ListView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: pageEntries.length,
        itemBuilder: (context, index) {
          final item = pageEntries[index];
          return ChallanCardItem(
            item: item,
            showPartyName: false,
            onView: () => ChallanDialogsHelper.openViewDialog(context, item),
            onEdit: () => ChallanDialogsHelper.openEditDialog(context, item),
            onPrint: () => ChallanDialogsHelper.openInvoiceDialog(
              context,
              item,
              partyIdHint: widget.partyId,
            ),
            onDelete: () => ChallanDialogsHelper.confirmDelete(context, item),
          );
        },
      );
    } else if (provider.viewMode == LedgerViewMode.compact) {
      content = ListView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: pageEntries.length,
        itemBuilder: (context, index) {
          final item = pageEntries[index];
          return ChallanCompactItem(
            item: item,
            showPartyName: false,
            onView: () => ChallanDialogsHelper.openViewDialog(context, item),
            onEdit: () => ChallanDialogsHelper.openEditDialog(context, item),
            onPrint: () => ChallanDialogsHelper.openInvoiceDialog(
              context,
              item,
              partyIdHint: widget.partyId,
            ),
            onDelete: () => ChallanDialogsHelper.confirmDelete(context, item),
          );
        },
      );
    } else {
      content = ChallanExcelTable(
        entries: pageEntries,
        startSerialIndex: startIdx,
        selectedRowIndex: _selectedRowIndex,
        sortField: _sortField,
        sortAscending: _sortAscending,
        showPartyColumn: false,
        onSelectRow: (idx) => setState(() => _selectedRowIndex = idx),
        onToggleSort: _toggleSort,
        onView: (item) => ChallanDialogsHelper.openViewDialog(context, item),
        onEdit: (item) => ChallanDialogsHelper.openEditDialog(context, item),
        onPrint: (item) => ChallanDialogsHelper.openInvoiceDialog(
          context,
          item,
          partyIdHint: widget.partyId,
        ),
        onDelete: (item) => ChallanDialogsHelper.confirmDelete(context, item),
      );
    }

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
}

class _MetaIconText extends StatelessWidget {
  final IconData icon;
  final String text;
  const _MetaIconText({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13.5, color: AppColors.grey),
        const SizedBox(width: 4),
        Text(
          text,
          style: TextStyle(fontSize: 12.5, color: AppColors.mutedBodyText(context)),
        ),
      ],
    );
  }
}
