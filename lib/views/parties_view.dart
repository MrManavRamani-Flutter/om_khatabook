import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../constants/app_strings.dart';
import '../models/party.dart';
import '../providers/auth_provider.dart';
import '../providers/challan_provider.dart';
import '../services/export_service.dart';
import '../theme/app_colors.dart';
import '../utils/formatters.dart';
import '../widgets/add_edit_party_dialog.dart';
import '../widgets/app_snack_bar.dart';
import '../widgets/common/app_ui.dart';
import '../widgets/parties/party_excel_table.dart';
import '../widgets/parties/party_stats_summary.dart';
import '../widgets/password_confirmation_dialog.dart';
import '../widgets/table_pagination_footer.dart';
import 'party_ledger_detail_view.dart';

class PartiesView extends StatefulWidget {
  const PartiesView({super.key});

  @override
  State<PartiesView> createState() => _PartiesViewState();
}

class _PartiesViewState extends State<PartiesView> {
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  String _statusFilter = 'all';
  String _sortBy = 'name';
  int? _selectedRowIndex = 0;
  int _currentPage = 0;
  final Set<String> _checkedPartyIds = {};
  int _pageSize = 50;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _openAddParty(BuildContext context) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const AddEditPartyDialog(),
    );
  }

  void _openEditParty(BuildContext context, Party party) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => AddEditPartyDialog(partyToEdit: party),
    );
  }

  void _openPartyLedger(BuildContext context, Party party) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => PartyLedgerDetailView(partyId: party.id)),
    );
  }

  Future<void> _sharePartiesPdf(
    BuildContext context,
    Map<String, PartyLedgerStats> statsByPartyId,
  ) async {
    final provider = context.read<ChallanProvider>();
    final parties = provider.parties;
    if (parties.isEmpty) {
      AppSnackBar.showRaw(context, 
        const SnackBar(content: Text('No parties to export')),
      );
      return;
    }
    try {
      final rows = <List<String>>[];
      for (int i = 0; i < parties.length; i++) {
        final p = parties[i];
        final st = statsByPartyId[p.id] ?? const PartyLedgerStats();
        rows.add([
          '${i + 1}',
          p.name,
          p.phone.isNotEmpty ? p.phone : '-',
          p.gstNumber.isNotEmpty ? p.gstNumber : '-',
          p.defaultDiscountPercent > 0
              ? '${p.defaultDiscountPercent.toStringAsFixed(p.defaultDiscountPercent % 1 == 0 ? 0 : 1)}%'
              : '-',
          '${st.challanCount}',
          Formatters.currencyPdf(st.totalBilled),
          Formatters.currencyPdf(st.totalDue),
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
        AppSnackBar.showRaw(context, 
          SnackBar(content: Text('Failed to export PDF: $e')),
        );
      }
    }
  }

  Future<void> _confirmDelete(BuildContext context, Party party) async {
    final confirmed = await promptPasswordConfirmation(
      context,
      title: 'Confirm Delete Party',
      message: 'Enter password to move "${party.name}" to Recycle Bin.',
      actionLabel: AppStrings.moveToBin,
      icon: Icons.delete_outline,
      iconColor: AppColors.warningText,
    );
    if (!confirmed || !context.mounted) return;

    context.read<ChallanProvider>().moveToBinParty(party.id);
    AppSnackBar.showRecycleBinSnackBar(
      context,
      message: '"${party.name}" moved to Recycle Bin',
      onUndo: () => context.read<ChallanProvider>().restoreParty(party.id),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ChallanProvider>();
    final auth = context.read<AuthProvider>();
    final allParties = provider.parties;
    final statsByPartyId = PartyLedgerStats.computeMap(provider.challans);

    final filtered = allParties.where((p) {
      if (_searchQuery.isNotEmpty) {
        final q = _searchQuery.toLowerCase();
        if (!p.name.toLowerCase().contains(q) &&
            !p.phone.toLowerCase().contains(q) &&
            !p.address.toLowerCase().contains(q) &&
            !p.gstNumber.toLowerCase().contains(q)) {
          return false;
        }
      }
      final due = statsByPartyId[p.id]?.totalDue ?? 0.0;
      if (_statusFilter == 'due' && due <= 0.001) return false;
      if (_statusFilter == 'settled' && due > 0.001) return false;
      return true;
    }).toList();

    if (_sortBy == 'billed_desc') {
      filtered.sort(
        (a, b) => (statsByPartyId[b.id]?.totalBilled ?? 0.0)
            .compareTo(statsByPartyId[a.id]?.totalBilled ?? 0.0),
      );
    } else if (_sortBy == 'due_desc') {
      filtered.sort(
        (a, b) => (statsByPartyId[b.id]?.totalDue ?? 0.0)
            .compareTo(statsByPartyId[a.id]?.totalDue ?? 0.0),
      );
    } else {
      filtered.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    }

    final isMobile = MediaQuery.of(context).size.width < 768;

    return Scaffold(
      backgroundColor: AppColors.transparent,
      body: SingleChildScrollView(
        padding: EdgeInsets.all(isMobile ? 16 : 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppSectionHeader(
              title: AppStrings.partiesDirectoryTitle,
              subtitle: AppStrings.partiesDirectorySubtitle,
              actions: [
                AppRightFilterButton(
                  activeCount: (_searchQuery.trim().isNotEmpty ? 1 : 0) +
                      (_statusFilter != 'all' ? 1 : 0) +
                      (_sortBy != 'name' ? 1 : 0),
                  label: 'Filters',
                  onPressed: () {
                    showAppRightFilterDrawer(
                      context,
                      title: 'Party Filters',
                      onReset: () {
                        setState(() {
                          _searchController.clear();
                          _searchQuery = '';
                          _statusFilter = 'all';
                          _sortBy = 'name';
                          _selectedRowIndex = null;
                        });
                      },
                      builder: (ctx, setDrawerState) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            AppSearchField(
                              controller: _searchController,
                              hintText:
                                  'Search party by name, phone, city, or GSTIN...',
                              currentQuery: _searchQuery,
                              onChanged: (val) {
                                setState(() {
                                  _searchQuery = val;
                                  _selectedRowIndex = null;
                                });
                                setDrawerState(() {});
                              },
                              onClear: () {
                                _searchController.clear();
                                setState(() {
                                  _searchQuery = '';
                                  _selectedRowIndex = null;
                                });
                                setDrawerState(() {});
                              },
                            ),
                            const SizedBox(height: 14),
                            _buildMobileFilterBar(ctx),
                          ],
                        );
                      },
                    );
                  },
                ),
                AppSecondaryButton(
                  label: AppStrings.sharePdf,
                  icon: Icons.picture_as_pdf,
                  onPressed: () => _sharePartiesPdf(context, statsByPartyId),
                ),
                if (auth.canManageParties)
                  AppPrimaryButton(
                    label: AppStrings.addNewParty,
                    icon: Icons.person_add,
                    onPressed: () => _openAddParty(context),
                  ),
              ],
            ),
            const SizedBox(height: 14),

            AppCard(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              borderRadius: 10,
              color: Theme.of(context).cardColor.withValues(alpha: 0.6),
              child: Row(
                children: [
                  Icon(Icons.people, size: 16, color: AppColors.primary.withValues(alpha: 0.8)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _searchQuery.isNotEmpty
                          ? 'Search results for "$_searchQuery" (${filtered.length} parties)'
                          : 'Showing: All Registered Parties (${filtered.length} total)',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.mutedBodyText(context, alpha: 1.0),
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            if (_checkedPartyIds.isNotEmpty) ...[
              AppCard(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                borderColor: AppColors.warningText.withValues(alpha: 0.45),
                child: Row(
                  children: [
                    Icon(Icons.checklist_rounded, size: 18, color: AppColors.primary),
                    const SizedBox(width: 8),
                    Text(
                      '${_checkedPartyIds.length} Party(s) selected',
                      style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold),
                    ),
                    const Spacer(),
                    TextButton(
                      onPressed: () => setState(() => _checkedPartyIds.clear()),
                      child: const Text('Clear', style: TextStyle(fontSize: 12)),
                    ),
                    const SizedBox(width: 8),
                    if (auth.canManageParties)
                      AppDangerButton(
                        label: 'Delete Selected (${_checkedPartyIds.length})',
                        icon: Icons.delete_outline,
                        filled: true,
                        onPressed: () async {
                          final ids = _checkedPartyIds.toList();
                          final ok = await promptPasswordConfirmation(
                            context,
                            title: 'Move ${ids.length} Parties to Recycle Bin',
                            message:
                                'Move ${ids.length} selected Parties to Recycle Bin? You can restore them anytime.',
                            actionLabel: 'Move to Bin',
                            icon: Icons.delete_outline,
                            iconColor: AppColors.warningText,
                          );
                          if (!ok || !context.mounted) return;
                          await provider.moveMultiplePartiesToBin(ids);
                          if (!context.mounted) return;
                          setState(() => _checkedPartyIds.clear());
                          AppSnackBar.show(
                            context,
                            message: 'Moved ${ids.length} Parties to Recycle Bin.',
                          );
                        },
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
            ],

            if (filtered.isEmpty)
              AppEmptyState(
                icon: Icons.people_outline,
                title: AppStrings.noPartiesFound,
                subtitle: 'Tap "Add New Party" above to pre-register your business parties.',
                action: auth.canManageParties
                    ? AppPrimaryButton(
                        label: AppStrings.addNewParty,
                        icon: Icons.person_add,
                        onPressed: () => _openAddParty(context),
                      )
                    : null,
              )
            else
              _buildPartiesContent(context, provider, filtered, statsByPartyId, isMobile),
          ],
        ),
      ),
    );
  }

  Widget _buildMobileFilterBar(BuildContext context) {
    int activeFilters = 0;
    if (_statusFilter != 'all') activeFilters++;
    if (_sortBy != 'name') activeFilters++;
    return Row(
      children: [
        Expanded(
          child: AppSearchField(
            controller: _searchController,
            hintText: 'Search party, phone, GST...',
            currentQuery: _searchQuery,
            onChanged: (val) => setState(() => _searchQuery = val),
            onClear: () {
              _searchController.clear();
              setState(() => _searchQuery = '');
            },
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
            backgroundColor: activeFilters > 0 ? AppColors.primary.withValues(alpha: 0.16) : null,
            foregroundColor: activeFilters > 0 ? AppColors.primary : null,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        ),
        if (activeFilters > 0 || _searchQuery.isNotEmpty) ...[
          const SizedBox(width: 6),
          IconButton.filledTonal(
            tooltip: AppStrings.resetFilters,
            icon: const Icon(Icons.filter_alt_off, size: 18),
            onPressed: () {
              _searchController.clear();
              setState(() {
                _searchQuery = '';
                _statusFilter = 'all';
                _sortBy = 'name';
              });
            },
          ),
        ],
      ],
    );
  }

  Widget _buildPartiesContent(
    BuildContext context,
    ChallanProvider provider,
    List<Party> filtered,
    Map<String, PartyLedgerStats> statsByPartyId,
    bool isMobile,
  ) {
    final totalCount = filtered.length;
    final effectiveSize = _pageSize <= 0 ? totalCount : _pageSize;
    final totalPages = totalCount == 0 ? 1 : (totalCount / effectiveSize).ceil();
    final safePage = _currentPage.clamp(0, totalPages - 1);
    final startIdx = safePage * effectiveSize;
    final endIdx = (startIdx + effectiveSize).clamp(0, totalCount);
    final pageParties = (_pageSize <= 0 || totalCount <= _pageSize)
        ? filtered
        : filtered.sublist(startIdx, endIdx);

    final content = PartyExcelTable(
      parties: pageParties,
      statsByPartyId: statsByPartyId,
      startSerialIndex: startIdx,
      selectedRowIndex: _selectedRowIndex,
      checkedIds: _checkedPartyIds,
      onToggleCheck: (party) => setState(() {
        if (_checkedPartyIds.contains(party.id)) {
          _checkedPartyIds.remove(party.id);
        } else {
          _checkedPartyIds.add(party.id);
        }
      }),
      onToggleSelectAll: (selectAll) => setState(() {
        if (selectAll) {
          _checkedPartyIds.addAll(pageParties.map((e) => e.id));
        } else {
          _checkedPartyIds.removeAll(pageParties.map((e) => e.id));
        }
      }),
      onSelectRow: (idx) => setState(() => _selectedRowIndex = idx),
      onOpenLedger: (party) => _openPartyLedger(context, party),
      onEdit: (party) => _openEditParty(context, party),
      onDelete: (party) => _confirmDelete(context, party),
    );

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
                  const Text('Balance Status', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.grey)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      AppFilterChip(
                        label: 'All Parties',
                        selected: _statusFilter == 'all',
                        onSelected: (_) {
                          setState(() => _statusFilter = 'all');
                          setSheetState(() {});
                        },
                      ),
                      AppFilterChip(
                        label: 'With Due Balance',
                        selected: _statusFilter == 'due',
                        onSelected: (_) {
                          setState(() => _statusFilter = 'due');
                          setSheetState(() {});
                        },
                      ),
                      AppFilterChip(
                        label: 'Settled',
                        selected: _statusFilter == 'settled',
                        onSelected: (_) {
                          setState(() => _statusFilter = 'settled');
                          setSheetState(() {});
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  const Text('Sort By', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: AppColors.grey)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      AppFilterChip(
                        label: 'Name (A → Z)',
                        selected: _sortBy == 'name',
                        onSelected: (_) {
                          setState(() => _sortBy = 'name');
                          setSheetState(() {});
                        },
                      ),
                      AppFilterChip(
                        label: 'Highest Billed',
                        selected: _sortBy == 'billed_desc',
                        onSelected: (_) {
                          setState(() => _sortBy = 'billed_desc');
                          setSheetState(() {});
                        },
                      ),
                      AppFilterChip(
                        label: 'Highest Due',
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
                    child: AppPrimaryButton(
                      label: 'Apply Filters',
                      onPressed: () => Navigator.of(sheetCtx).pop(),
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
