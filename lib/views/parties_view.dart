import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/challan_entry.dart';
import '../models/party.dart';
import '../providers/auth_provider.dart';
import '../providers/challan_provider.dart';
import '../services/export_service.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/add_edit_party_dialog.dart';
import '../widgets/app_snack_bar.dart';
import '../widgets/password_confirmation_dialog.dart';
import '../widgets/selectable_table_row.dart';
import '../widgets/table_pagination_footer.dart';
import 'party_ledger_detail_view.dart';

class PartiesView extends StatefulWidget {
  const PartiesView({super.key});

  @override
  State<PartiesView> createState() => _PartiesViewState();
}

class _PartiesViewState extends State<PartiesView> {
  String _searchQuery = '';
  String _statusFilter = 'all'; // 'all', 'due', 'settled'
  String _sortBy = 'name'; // 'name', 'billed_desc', 'due_desc'
  int? _selectedRowIndex = 0;
  int _currentPage = 0;
  int _pageSize = -1;

  void _openAddParty(BuildContext context) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const AddEditPartyDialog(),
    );
  }

  Future<void> _sharePartiesPdf(BuildContext context) async {
    final provider = context.read<ChallanProvider>();
    final parties = provider.parties;
    if (parties.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No parties to export')),
      );
      return;
    }
    try {
      final rows = <List<String>>[];
      for (int i = 0; i < parties.length; i++) {
        final p = parties[i];
        final partyChallans = provider.challans
            .where((c) => c.partyId == p.id || c.partyName.toLowerCase() == p.name.toLowerCase())
            .toList();
        final totalBilled = partyChallans.fold(0.0, (sum, c) => sum + c.finalAmount);
        final balanceDue = partyChallans.fold(0.0, (sum, c) => sum + (c.isFullyPaid ? 0.0 : c.remainingAmount));
        rows.add([
          '${i + 1}',
          p.name,
          p.phone.isNotEmpty ? p.phone : '-',
          p.gstNumber.isNotEmpty ? p.gstNumber : '-',
          p.defaultDiscountPercent > 0 ? '${p.defaultDiscountPercent.toStringAsFixed(p.defaultDiscountPercent % 1 == 0 ? 0 : 1)}%' : '-',
          '${partyChallans.length}',
          Formatters.currencyPdf(totalBilled),
          Formatters.currencyPdf(balanceDue),
        ]);
      }
      await ExportService.shareGenericTablePdf(
        title: 'PARTIES DIRECTORY',
        subtitle: '${parties.length} Registered Parties',
        headers: ['#', 'Party Name', 'Phone', 'GSTIN', 'Disc %', 'Challans', 'Total Billed', 'Balance Due'],
        rows: rows,
        filename: 'OM_Mavtar_Parties_${DateTime.now().millisecondsSinceEpoch}.pdf',
        companyName: provider.companyName,
        companyTagline: provider.companyTagline,
        landscape: true,
      );
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to export PDF: $e')),
        );
      }
    }
  }

  void _openEditParty(BuildContext context, Party party) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => AddEditPartyDialog(partyToEdit: party),
    );
  }

  Future<void> _confirmDelete(BuildContext context, Party party) async {
    final confirmed = await promptPasswordConfirmation(
      context,
      title: 'Confirm Delete Party',
      message: 'Enter password to move "${party.name}" to Recycle Bin.',
      actionLabel: 'Move to Bin',
      icon: Icons.delete_outline,
      iconColor: AppColors.warningText,
    );

    if (!confirmed || !context.mounted) return;

    context.read<ChallanProvider>().moveToBinParty(party.id);
    AppSnackBar.showRecycleBinSnackBar(
      context,
      message: '"${party.name}" moved to Recycle Bin',
      onUndo: () {
        context.read<ChallanProvider>().restoreParty(party.id);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ChallanProvider>();
    final auth = context.watch<AuthProvider>();
    final allParties = provider.parties;
    final challans = provider.challans;

    double partyBilled(Party p) {
      return challans.where((c) => c.partyId == p.id).fold(0.0, (s, c) => s + c.finalAmount);
    }

    double partyDue(Party p) {
      return challans.where((c) => c.partyId == p.id).fold(
            0.0,
            (s, c) =>
                s +
                (c.paymentOption == PaymentOption.cash
                    ? c.remainingAmount
                    : (c.chequeDetails?.status != ChequeStatus.cleared ? c.finalAmount : 0.0)),
          );
    }

    final filtered = allParties.where((p) {
      if (_searchQuery.isNotEmpty) {
        final q = _searchQuery.toLowerCase();
        final matchName = p.name.toLowerCase().contains(q);
        final matchPhone = p.phone.toLowerCase().contains(q);
        final matchAddress = p.address.toLowerCase().contains(q);
        final matchGst = p.gstNumber.toLowerCase().contains(q);
        if (!matchName && !matchPhone && !matchAddress && !matchGst) return false;
      }
      if (_statusFilter == 'due' && partyDue(p) <= 0.001) return false;
      if (_statusFilter == 'settled' && partyDue(p) > 0.001) return false;
      return true;
    }).toList();

    if (_sortBy == 'billed_desc') {
      filtered.sort((a, b) => partyBilled(b).compareTo(partyBilled(a)));
    } else if (_sortBy == 'due_desc') {
      filtered.sort((a, b) => partyDue(b).compareTo(partyDue(a)));
    } else {
      filtered.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    }

    final isMobile = MediaQuery.of(context).size.width < 768;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SingleChildScrollView(
        padding: EdgeInsets.all(isMobile ? 16 : 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // HEADER (RESPONSIVE)
            if (isMobile) ...[
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Parties Directory',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      letterSpacing: -0.5,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Manage registered parties, contact & GST info',
                    style: TextStyle(
                      fontSize: 12,
                      color: Theme.of(context)
                          .textTheme
                          .bodySmall
                          ?.color
                          ?.withValues(alpha: 0.7),
                    ),
                  ),
                  if (auth.canManageParties) ...[
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        OutlinedButton.icon(
                          onPressed: () => _sharePartiesPdf(context),
                          icon: const Icon(Icons.picture_as_pdf, size: 18),
                          label: const Text('Share PDF'),
                        ),
                        ElevatedButton.icon(
                          onPressed: () => _openAddParty(context),
                          icon: const Icon(Icons.person_add, size: 18),
                          label: const Text('Add New Party'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ] else ...[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Parties Directory',
                          style: TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            letterSpacing: -0.5,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Manage registered parties, contact & GST info',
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
                  const SizedBox(width: 12),
                  OutlinedButton.icon(
                    onPressed: () => _sharePartiesPdf(context),
                    icon: Icon(Icons.picture_as_pdf, size: 18, color: AppColors.primary),
                    label: const Text('Share PDF'),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                    ),
                  ),
                  if (auth.canManageParties) ...[
                    const SizedBox(width: 12),
                    ElevatedButton.icon(
                      onPressed: () => _openAddParty(context),
                      icon: const Icon(Icons.person_add, size: 20),
                      label: const Text('Add New Party'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
                      ),
                    ),
                  ],
                ],
              ),
            ],
            const SizedBox(height: 20),

            // SEARCH & FILTER BAR
            Card(
              child: Padding(
                padding: EdgeInsets.all(isMobile ? 12 : 16),
                child: isMobile
                    ? Builder(
                        builder: (ctx) {
                          int activeFilters = 0;
                          if (_statusFilter != 'all') activeFilters++;
                          if (_sortBy != 'name') activeFilters++;
                          return Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  decoration: InputDecoration(
                                    hintText: 'Search party, phone, GST...',
                                    prefixIcon: const Icon(Icons.search, size: 18),
                                    isDense: true,
                                    contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                                    suffixIcon: _searchQuery.isNotEmpty
                                        ? IconButton(
                                            icon: const Icon(Icons.clear, size: 16),
                                            onPressed: () => setState(() => _searchQuery = ''),
                                          )
                                        : null,
                                  ),
                                  onChanged: (val) => setState(() => _searchQuery = val),
                                ),
                              ),
                              const SizedBox(width: 8),
                              FilledButton.tonalIcon(
                                onPressed: () => _showMobilePartyFilterSheet(context),
                                icon: const Icon(Icons.tune_rounded, size: 17),
                                label: Text(
                                  activeFilters > 0 ? 'Filters ($activeFilters)' : 'Filters',
                                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                                ),
                                style: FilledButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                                  backgroundColor: activeFilters > 0
                                      ? AppColors.primary.withValues(alpha: 0.16)
                                      : null,
                                  foregroundColor: activeFilters > 0 ? AppColors.primary : null,
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                ),
                              ),
                              if (activeFilters > 0 || _searchQuery.isNotEmpty) ...[
                                const SizedBox(width: 6),
                                IconButton.filledTonal(
                                  tooltip: 'Reset Filters',
                                  icon: const Icon(Icons.filter_alt_off, size: 18),
                                  onPressed: () => setState(() {
                                    _searchQuery = '';
                                    _statusFilter = 'all';
                                    _sortBy = 'name';
                                  }),
                                ),
                              ],
                            ],
                          );
                        },
                      )
                    : SearchTableArrowWrapper(
                        itemCount: filtered.length,
                        selectedIndex: _selectedRowIndex,
                        onSelectIndex: (idx) => setState(() => _selectedRowIndex = idx),
                        onClear: () => setState(() {
                          _searchQuery = '';
                          _selectedRowIndex = null;
                        }),
                        child: TextField(
                          decoration: InputDecoration(
                            hintText: 'Search party by name, phone, city, or GSTIN...',
                            prefixIcon: const Icon(Icons.search, size: 20),
                            isDense: true,
                            suffixIcon: _searchQuery.isNotEmpty
                                ? IconButton(
                                    icon: const Icon(Icons.clear, size: 18),
                                    onPressed: () => setState(() {
                                      _searchQuery = '';
                                      _selectedRowIndex = null;
                                    }),
                                  )
                                : null,
                          ),
                          onChanged: (val) => setState(() {
                            _searchQuery = val;
                            _selectedRowIndex = null;
                          }),
                          onSubmitted: (_) {
                            if (_selectedRowIndex != null &&
                                _selectedRowIndex! >= 0 &&
                                _selectedRowIndex! < filtered.length) {
                              Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => PartyLedgerDetailView(
                                    partyId: filtered[_selectedRowIndex!].id,
                                  ),
                                ),
                              );
                            }
                          },
                        ),
                      ),
              ),
            ),
            const SizedBox(height: 14),

            // ACTION BAR: SHOWING COUNT & VIEW SWITCHER
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: Theme.of(context).cardColor.withValues(alpha: 0.6),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: Theme.of(context).dividerColor.withValues(alpha: 0.15),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.people,
                    size: 16,
                    color: AppColors.primary.withValues(alpha: 0.8),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _searchQuery.isNotEmpty
                          ? 'Search results for "$_searchQuery" (${filtered.length} parties)'
                          : 'Showing: All Registered Parties (${filtered.length} total)',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: Theme.of(context).textTheme.bodySmall?.color,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (!isMobile && filtered.isNotEmpty) ...[
                    const SizedBox(width: 12),
                    _buildViewModeSwitcher(context, provider),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),

            // LIST OF PARTIES (ALWAYS CLEAN CARDS ON MOBILE; TABLE / COMPACT / CARDS ON DESKTOP)
            if (filtered.isEmpty)
              Card(
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: isMobile ? 32 : 48, horizontal: 20),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.people_outline,
                          size: 52,
                          color: Theme.of(context).dividerColor.withValues(alpha: 0.5),
                        ),
                        const SizedBox(height: 12),
                        const Text(
                          'No parties found',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Tap "Add New Party" above to pre-register your business parties.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 13, color: Colors.grey),
                        ),
                      ],
                    ),
                  ),
                ),
              )
            else ...[
              Builder(
                builder: (context) {
                  final totalCount = filtered.length;
                  final effectiveSize = _pageSize <= 0 ? totalCount : _pageSize;
                  final totalPages = totalCount == 0 ? 1 : (totalCount / effectiveSize).ceil();
                  final safePage = _currentPage.clamp(0, totalPages - 1);
                  final startIdx = safePage * effectiveSize;
                  final endIdx = (startIdx + effectiveSize).clamp(0, totalCount);
                  final pageParties = (_pageSize <= 0 || totalCount <= _pageSize)
                      ? filtered
                      : filtered.sublist(startIdx, endIdx);

                  Widget content;
                  if (isMobile || provider.partyViewMode == LedgerViewMode.cards) {
                    content = _buildCardsView(context, pageParties, challans, provider);
                  } else if (provider.partyViewMode == LedgerViewMode.table) {
                    content = _buildExcelTableView(context, pageParties, challans, provider);
                  } else {
                    content = _buildCompactListView(context, pageParties, challans, provider);
                  }

                  if (totalCount <= 50) return content;

                  return Column(
                    children: [
                      content,
                      const SizedBox(height: 12),
                      TablePaginationFooter(
                        totalCount: totalCount,
                        currentPage: safePage,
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
                },
              ),
            ],
          ],
        ),
      ),
    );
  }

  // --- WINDOWS EXPLORER-STYLE VIEW MODE SWITCHER ---
  Widget _buildViewModeSwitcher(BuildContext context, ChallanProvider provider) {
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
            current: provider.partyViewMode,
            icon: Icons.table_chart_outlined,
            label: 'Excel Table',
            tooltip: 'Excel Grid View (Dense rows, view all parties at once)',
            onTap: () => provider.setPartyViewMode(LedgerViewMode.table),
          ),
          _buildViewModeButton(
            context,
            mode: LedgerViewMode.compact,
            current: provider.partyViewMode,
            icon: Icons.view_list_rounded,
            label: 'Compact',
            tooltip: 'Compact List View',
            onTap: () => provider.setPartyViewMode(LedgerViewMode.compact),
          ),
          _buildViewModeButton(
            context,
            mode: LedgerViewMode.cards,
            current: provider.partyViewMode,
            icon: Icons.view_agenda_outlined,
            label: 'Cards',
            tooltip: 'Large Cards View',
            onTap: () => provider.setPartyViewMode(LedgerViewMode.cards),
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
            color: isSelected ? primaryColor : Colors.transparent,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 15,
                color: isSelected
                    ? Colors.white
                    : Theme.of(context).textTheme.bodySmall?.color,
              ),
              const SizedBox(width: 5),
              Text(
                label,
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                  color: isSelected
                      ? Colors.white
                      : Theme.of(context).textTheme.bodySmall?.color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // --- 1. EXCEL TABLE DENSE GRID VIEW ---
  Widget _buildExcelTableView(
    BuildContext context,
    List<Party> parties,
    List<ChallanEntry> challans,
    ChallanProvider provider,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final totalBilledGrand = parties.fold(0.0, (sum, p) {
      final pChallans = challans.where((c) => c.partyId == p.id);
      return sum + pChallans.fold(0.0, (s, c) => s + c.finalAmount);
    });
    final totalDueGrand = parties.fold(0.0, (sum, p) {
      final pChallans = challans.where((c) => c.partyId == p.id);
      return sum +
          pChallans.fold(
              0.0,
              (s, c) =>
                  s +
                  (c.paymentOption == PaymentOption.cash
                      ? c.remainingAmount
                      : (c.chequeDetails?.status != ChequeStatus.cleared
                          ? c.finalAmount
                          : 0.0)));
    });

    return LayoutBuilder(
      builder: (context, constraints) {
        final tableWidth = constraints.maxWidth < 900 ? 900.0 : constraints.maxWidth;
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: SizedBox(
            width: tableWidth,
            child: Container(
              decoration: BoxDecoration(
                color: Theme.of(context).cardColor,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: Theme.of(context).dividerColor.withValues(alpha: 0.25),
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                children: [
                  // TABLE HEADER
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1A1A1A) : const Color(0xFFF5F5F5),
              border: Border(
                bottom: BorderSide(
                  color: Theme.of(context).dividerColor.withValues(alpha: 0.3),
                  width: 1.5,
                ),
              ),
            ),
            child: const Row(
              children: [
                SizedBox(
                  width: 44,
                  child: Center(
                    child: Text(
                      '#',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey),
                    ),
                  ),
                ),
                Expanded(
                  flex: 4,
                  child: Text(
                    'PARTY NAME',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey),
                  ),
                ),
                Expanded(
                  flex: 3,
                  child: Text(
                    'CONTACT / PHONE',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey),
                  ),
                ),
                Expanded(
                  flex: 3,
                  child: Text(
                    'CITY / ADDRESS',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey),
                  ),
                ),
                Expanded(
                  flex: 3,
                  child: Text(
                    'GSTIN',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey),
                  ),
                ),
                Expanded(
                  flex: 3,
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: Text(
                      'TOTAL BILLED',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey),
                    ),
                  ),
                ),
                Expanded(
                  flex: 3,
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: Text(
                      'BALANCE DUE',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey),
                    ),
                  ),
                ),
                SizedBox(
                  width: 75,
                  child: Center(
                    child: Text(
                      'CHALLANS',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey),
                    ),
                  ),
                ),
                SizedBox(
                  width: 54,
                  child: Center(
                    child: Text(
                      'MORE',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.grey),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // DATA ROWS
          KeyboardTableNavigator(
            itemCount: parties.length,
            selectedIndex: _selectedRowIndex,
            onSelectIndex: (idx) => setState(() => _selectedRowIndex = idx),
            onActivateIndex: (idx) {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => PartyLedgerDetailView(partyId: parties[idx].id),
                ),
              );
            },
            onEditIndex: (idx) => _openEditParty(context, parties[idx]),
            onDeleteIndex: (idx) => _confirmDelete(context, parties[idx]),
            child: ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: parties.length,
              separatorBuilder: (context, index) => Divider(
                height: 1,
                thickness: 1,
                color: Theme.of(context).dividerColor.withValues(alpha: 0.12),
              ),
              itemBuilder: (context, index) {
                final party = parties[index];
                final partyChallans = challans.where((c) => c.partyId == party.id).toList();
                final totalBilled = partyChallans.fold(0.0, (sum, c) => sum + c.finalAmount);
                final totalDue = partyChallans.fold(
                  0.0,
                  (sum, c) =>
                      sum +
                      (c.paymentOption == PaymentOption.cash
                          ? c.remainingAmount
                          : (c.chequeDetails?.status != ChequeStatus.cleared ? c.finalAmount : 0.0)),
                );

                final isAlternate = index % 2 == 1;

                final Color rowBg = isAlternate
                    ? (isDark ? const Color(0xFF1A1A1A) : const Color(0xFFFAFAFA))
                    : (isDark ? const Color(0xFF121212) : Colors.white);

                return SelectableTableRowBox(
                  isSelected: _selectedRowIndex == index,
                  baseColor: rowBg,
                  onTap: () {
                    setState(() => _selectedRowIndex = index);
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => PartyLedgerDetailView(partyId: party.id),
                      ),
                    );
                  },
                  child: Container(
                    height: 42,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Row(
                      children: [
                        // #
                        SizedBox(
                          width: 44,
                          child: Center(
                            child: Text(
                              '${index + 1}',
                              style: const TextStyle(fontSize: 11.5, color: Colors.grey),
                            ),
                          ),
                        ),
                        // PARTY NAME
                        Expanded(
                          flex: 4,
                          child: Text(
                            provider.formatCasedText(party.name),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        // CONTACT / PHONE
                        Expanded(
                          flex: 3,
                          child: Text(
                            party.phone.isNotEmpty ? party.phone : '-',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: party.phone.isNotEmpty
                                  ? Theme.of(context).textTheme.bodyMedium?.color
                                  : Colors.grey,
                            ),
                          ),
                        ),
                        // CITY / ADDRESS
                        Expanded(
                          flex: 3,
                          child: Text(
                            party.address.isNotEmpty ? provider.formatCasedText(party.address) : '-',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: party.address.isNotEmpty
                                  ? Theme.of(context).textTheme.bodyMedium?.color
                                  : Colors.grey,
                            ),
                          ),
                        ),
                        // GSTIN
                        Expanded(
                          flex: 3,
                          child: Text(
                            party.gstNumber.isNotEmpty ? party.gstNumber : '-',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: party.gstNumber.isNotEmpty ? FontWeight.w600 : FontWeight.normal,
                              color: party.gstNumber.isNotEmpty ? AppColors.primary : Colors.grey,
                            ),
                          ),
                        ),
                        // TOTAL BILLED
                        Expanded(
                          flex: 3,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: Align(
                              alignment: Alignment.centerRight,
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerRight,
                                child: Text(
                                  totalBilled > 0 ? Formatters.currency(totalBilled) : '-',
                                  maxLines: 1,
                                  softWrap: false,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        // BALANCE DUE
                        Expanded(
                          flex: 3,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: Align(
                              alignment: Alignment.centerRight,
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerRight,
                                child: Text(
                                  totalDue > 0 ? Formatters.currency(totalDue) : '-',
                                  maxLines: 1,
                                  softWrap: false,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: totalDue > 0 ? AppColors.warningText : Colors.grey,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        // CHALLANS
                        SizedBox(
                          width: 75,
                          child: Center(
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                              decoration: BoxDecoration(
                                color: partyChallans.isNotEmpty
                                    ? AppColors.primary.withValues(alpha: 0.12)
                                    : Theme.of(context).dividerColor.withValues(alpha: 0.1),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text(
                                '${partyChallans.length}',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: partyChallans.isNotEmpty ? AppColors.primary : Colors.grey,
                                ),
                              ),
                            ),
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
                                if (val == 'view') {
                                  Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) => PartyLedgerDetailView(partyId: party.id),
                                    ),
                                  );
                                }
                                if (val == 'edit') _openEditParty(context, party);
                                if (val == 'delete') _confirmDelete(context, party);
                              },
                              itemBuilder: (ctx) => [
                                const PopupMenuItem(
                                  value: 'view',
                                  child: Row(
                                    children: [
                                      Icon(Icons.visibility_outlined, size: 18),
                                      SizedBox(width: 10),
                                      Text('Open Party Ledger'),
                                    ],
                                  ),
                                ),
                                if (ctx.read<AuthProvider>().canManageParties) ...[
                                  PopupMenuItem(
                                    value: 'edit',
                                    child: Row(
                                      children: [
                                        Icon(Icons.edit_outlined, size: 18, color: AppColors.primary),
                                        const SizedBox(width: 10),
                                        const Text('Edit Party Details'),
                                      ],
                                    ),
                                  ),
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
                  width: 44,
                  child: Center(
                    child: Text(
                      'TOTAL',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: Theme.of(context).textTheme.bodySmall?.color,
                      ),
                    ),
                  ),
                ),
                Expanded(
                  flex: 13,
                  child: Text(
                    '${parties.length} Registered Parties',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                Expanded(
                  flex: 3,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerRight,
                        child: Text(
                          Formatters.currency(totalBilledGrand),
                          maxLines: 1,
                          softWrap: false,
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  flex: 3,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerRight,
                        child: Text(
                          Formatters.currency(totalDueGrand),
                          maxLines: 1,
                          softWrap: false,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.bold,
                            color: totalDueGrand > 0 ? AppColors.warningText : AppColors.successText,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 160), // spacing for Challans & Actions
              ],
            ),
          ),
        ],
      ),
    ),
  ),
);
      },
    );
  }

  // --- 2. COMPACT LIST VIEW ---
  Widget _buildCompactListView(
    BuildContext context,
    List<Party> parties,
    List<ChallanEntry> challans,
    ChallanProvider provider,
  ) {
    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: parties.length,
      separatorBuilder: (context, index) => const SizedBox(height: 6),
      itemBuilder: (context, index) {
        final party = parties[index];
        final partyChallans = challans.where((c) => c.partyId == party.id).toList();
        final totalBilled = partyChallans.fold(0.0, (sum, c) => sum + c.finalAmount);
        final totalDue = partyChallans.fold(
          0.0,
          (sum, c) =>
              sum +
              (c.paymentOption == PaymentOption.cash
                  ? c.remainingAmount
                  : (c.chequeDetails?.status != ChequeStatus.cleared ? c.finalAmount : 0.0)),
        );

        return Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
            side: BorderSide(
              color: totalDue > 0
                  ? AppColors.warningBorder
                  : Theme.of(context).dividerColor.withValues(alpha: 0.2),
            ),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => PartyLedgerDetailView(partyId: party.id),
                ),
              );
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 16,
                    backgroundColor: AppColors.primary.withValues(alpha: 0.12),
                    foregroundColor: AppColors.primary,
                    child: Text(
                      party.name.isNotEmpty ? party.name[0].toUpperCase() : 'P',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          provider.formatCasedText(party.name),
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Wrap(
                          spacing: 8,
                          runSpacing: 2,
                          children: [
                            if (party.phone.isNotEmpty)
                              Text('📞 ${party.phone}', style: const TextStyle(fontSize: 11, color: Colors.grey)),
                            if (party.address.isNotEmpty)
                              Text('📍 ${provider.formatCasedText(party.address)}', style: const TextStyle(fontSize: 11, color: Colors.grey)),
                            if (party.gstNumber.isNotEmpty)
                              Text('GST: ${party.gstNumber}', style: TextStyle(fontSize: 11, color: AppColors.primary, fontWeight: FontWeight.bold)),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        Formatters.currency(totalBilled),
                        style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold),
                      ),
                      Text(
                        totalDue > 0
                            ? 'Due: ${Formatters.currency(totalDue)}'
                            : (MediaQuery.of(context).size.width < 700
                                ? 'Settled'
                                : '${partyChallans.length} Challans • Settled'),
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: totalDue > 0 ? AppColors.warningText : Colors.grey,
                        ),
                      ),
                    ],
                  ),
                  if (context.watch<AuthProvider>().canManageParties) ...[
                    const SizedBox(width: 12),
                    _buildActionIcon(
                      icon: Icons.edit_outlined,
                      tooltip: 'Edit Party',
                      color: AppColors.primary,
                      onTap: () => _openEditParty(context, party),
                    ),
                    _buildActionIcon(
                      icon: Icons.delete_outline,
                      tooltip: 'Move to Bin',
                      color: AppColors.warningText,
                      onTap: () => _confirmDelete(context, party),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  // --- 3. CARDS VIEW (LARGE CARDS) ---
  Widget _buildCardsView(
    BuildContext context,
    List<Party> parties,
    List<ChallanEntry> challans,
    ChallanProvider provider,
  ) {
    final isMobileCard = MediaQuery.of(context).size.width < 700;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: parties.length,
      itemBuilder: (context, index) {
        final party = parties[index];
        final partyChallans = challans.where((c) => c.partyId == party.id).toList();
        final totalBilled = partyChallans.fold(0.0, (sum, c) => sum + c.finalAmount);
        final totalDue = partyChallans.fold(
          0.0,
          (sum, c) =>
              sum +
              (c.paymentOption == PaymentOption.cash
                  ? c.remainingAmount
                  : (c.chequeDetails?.status != ChequeStatus.cleared ? c.finalAmount : 0.0)),
        );

        return Container(
          margin: const EdgeInsets.symmetric(vertical: 5),
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: Theme.of(context).dividerColor.withValues(alpha: 0.2),
            ),
          ),
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(12),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => PartyLedgerDetailView(partyId: party.id),
                  ),
                );
              },
              child: Padding(
                padding: EdgeInsets.all(isMobileCard ? 12 : 16),
                child: isMobileCard
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              CircleAvatar(
                                radius: 20,
                                backgroundColor: AppColors.primary.withValues(alpha: 0.12),
                                foregroundColor: AppColors.primary,
                                child: Text(
                                  party.name.isNotEmpty ? party.name[0].toUpperCase() : 'P',
                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      provider.formatCasedText(party.name),
                                      style: const TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.bold,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    if (party.phone.isNotEmpty || party.gstNumber.isNotEmpty || party.address.isNotEmpty) ...[
                                      const SizedBox(height: 4),
                                      Wrap(
                                        spacing: 8,
                                        runSpacing: 4,
                                        crossAxisAlignment: WrapCrossAlignment.center,
                                        children: [
                                          if (party.gstNumber.isNotEmpty)
                                            Container(
                                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                              decoration: BoxDecoration(
                                                color: AppColors.primary.withValues(alpha: 0.1),
                                                borderRadius: BorderRadius.circular(4),
                                              ),
                                              child: Text(
                                                'GST: ${party.gstNumber}',
                                                style: TextStyle(
                                                  fontSize: 10.5,
                                                  fontWeight: FontWeight.bold,
                                                  color: AppColors.primary,
                                                ),
                                              ),
                                            ),
                                          if (party.phone.isNotEmpty)
                                            Text(
                                              party.phone,
                                              style: TextStyle(
                                                fontSize: 11.5,
                                                color: Theme.of(context).textTheme.bodySmall?.color,
                                              ),
                                            ),
                                          if (party.address.isNotEmpty)
                                            Text(
                                              provider.formatCasedText(party.address),
                                              style: TextStyle(
                                                fontSize: 11.5,
                                                color: Theme.of(context).textTheme.bodySmall?.color?.withValues(alpha: 0.75),
                                              ),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                        ],
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              if (context.watch<AuthProvider>().canManageParties)
                                PopupMenuButton<String>(
                                  padding: EdgeInsets.zero,
                                  constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
                                  icon: const Icon(Icons.more_vert, size: 20),
                                  onSelected: (val) {
                                    if (val == 'edit') _openEditParty(context, party);
                                    if (val == 'delete') _confirmDelete(context, party);
                                  },
                                  itemBuilder: (_) => const [
                                    PopupMenuItem(
                                      value: 'edit',
                                      child: Row(
                                        children: [
                                          Icon(Icons.edit_outlined, size: 18),
                                          SizedBox(width: 10),
                                          Text('Edit Party'),
                                        ],
                                      ),
                                    ),
                                    PopupMenuItem(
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
                              Icon(
                                Icons.chevron_right,
                                size: 20,
                                color: AppColors.primary,
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? Colors.white.withValues(alpha: 0.03)
                                  : const Color(0xFFF8FAFC),
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(
                                color: Theme.of(context).dividerColor.withValues(alpha: 0.12),
                              ),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'CHALLANS',
                                        style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.bold, color: Colors.grey),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '${partyChallans.length}',
                                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                                      ),
                                    ],
                                  ),
                                ),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.center,
                                    children: [
                                      const Text(
                                        'TOTAL BILLED',
                                        style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.bold, color: Colors.grey),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        Formatters.currency(totalBilled),
                                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ),
                                ),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      const Text(
                                        'BALANCE DUE',
                                        style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.bold, color: Colors.grey),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        totalDue > 0 ? Formatters.currency(totalDue) : 'Settled',
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.bold,
                                          color: totalDue > 0 ? AppColors.warningText : AppColors.successText,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      )
                    : Row(
                        children: [
                          CircleAvatar(
                            radius: 22,
                            backgroundColor: AppColors.primary.withValues(alpha: 0.12),
                            foregroundColor: AppColors.primary,
                            child: Text(
                              party.name.isNotEmpty ? party.name[0].toUpperCase() : 'P',
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  provider.formatCasedText(party.name),
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 4,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    if (party.phone.isNotEmpty)
                                      Text(
                                        '📞 ${party.phone}',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Theme.of(context).textTheme.bodySmall?.color,
                                        ),
                                      ),
                                    if (party.address.isNotEmpty)
                                      Text(
                                        '📍 ${provider.formatCasedText(party.address)}',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Theme.of(context).textTheme.bodySmall?.color?.withValues(alpha: 0.7),
                                        ),
                                      ),
                                    if (party.gstNumber.isNotEmpty)
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: AppColors.primary.withValues(alpha: 0.1),
                                          borderRadius: BorderRadius.circular(4),
                                        ),
                                        child: Text(
                                          'GSTIN: ${party.gstNumber}',
                                          style: TextStyle(
                                            fontSize: 11,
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
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                Formatters.currency(totalBilled),
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(
                                totalDue > 0
                                    ? '${partyChallans.length} Challans • Due: ${Formatters.currency(totalDue)}'
                                    : '${partyChallans.length} Challans • Settled',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: totalDue > 0 ? AppColors.warningText : Colors.grey,
                                ),
                              ),
                            ],
                          ),
                          if (context.watch<AuthProvider>().canManageParties) ...[
                            const SizedBox(width: 12),
                            IconButton(
                              icon: const Icon(Icons.edit_outlined, size: 18),
                              tooltip: 'Edit Party',
                              onPressed: () => _openEditParty(context, party),
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete_outline, size: 18, color: AppColors.warningText),
                              tooltip: 'Delete Party',
                              onPressed: () => _confirmDelete(context, party),
                            ),
                          ],
                          const SizedBox(width: 4),
                          Icon(
                            Icons.chevron_right,
                            size: 20,
                            color: AppColors.primary,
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
          child: Icon(icon, size: 16, color: color),
        ),
      ),
    );
  }

  void _showMobilePartyFilterSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetCtx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return Padding(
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
                          const SizedBox(width: 8),
                          const Text(
                            'Filter & Sort Parties',
                            style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                      TextButton.icon(
                        onPressed: () {
                          setState(() {
                            _statusFilter = 'all';
                            _sortBy = 'name';
                          });
                          setSheetState(() {});
                        },
                        icon: const Icon(Icons.refresh, size: 16),
                        label: const Text('Reset'),
                      ),
                    ],
                  ),
                  const Divider(),
                  const SizedBox(height: 8),
                  const Text(
                    'Balance Status',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.grey),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ChoiceChip(
                        label: const Text('All Parties'),
                        selected: _statusFilter == 'all',
                        onSelected: (_) {
                          setState(() => _statusFilter = 'all');
                          setSheetState(() {});
                        },
                      ),
                      ChoiceChip(
                        label: const Text('With Due Balance'),
                        selected: _statusFilter == 'due',
                        onSelected: (_) {
                          setState(() => _statusFilter = 'due');
                          setSheetState(() {});
                        },
                      ),
                      ChoiceChip(
                        label: const Text('Settled'),
                        selected: _statusFilter == 'settled',
                        onSelected: (_) {
                          setState(() => _statusFilter = 'settled');
                          setSheetState(() {});
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Sort By',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.grey),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ChoiceChip(
                        label: const Text('Name (A → Z)'),
                        selected: _sortBy == 'name',
                        onSelected: (_) {
                          setState(() => _sortBy = 'name');
                          setSheetState(() {});
                        },
                      ),
                      ChoiceChip(
                        label: const Text('Highest Billed'),
                        selected: _sortBy == 'billed_desc',
                        onSelected: (_) {
                          setState(() => _sortBy = 'billed_desc');
                          setSheetState(() {});
                        },
                      ),
                      ChoiceChip(
                        label: const Text('Highest Due'),
                        selected: _sortBy == 'due_desc',
                        onSelected: (_) {
                          setState(() => _sortBy = 'due_desc');
                          setSheetState(() {});
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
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
                      child: const Text('Apply Filters', style: TextStyle(fontWeight: FontWeight.bold)),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}
