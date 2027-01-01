import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../models/payment_receive_entry.dart';
import '../providers/challan_provider.dart';
import '../services/export_service.dart';
import '../services/storage_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_design_tokens.dart';
import '../utils/app_shortcuts.dart';
import '../utils/formatters.dart';
import '../widgets/app_snack_bar.dart';
import '../widgets/common/app_ui.dart';
import '../widgets/password_confirmation_dialog.dart';
import '../widgets/payment_receive/payment_receive_entry_dialog.dart';
import '../widgets/payment_receive/payment_receive_pdf_builder.dart';
import 'banks_view.dart';

class PaymentReceiveView extends StatefulWidget {
  const PaymentReceiveView({super.key});

  @override
  State<PaymentReceiveView> createState() => _PaymentReceiveViewState();
}

class _PaymentReceiveViewState extends State<PaymentReceiveView> {
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();

  String _searchQuery = '';
  String _modeFilter = 'all'; // 'all', 'cash', 'cheque'
  String _statusFilter = 'all'; // 'all', 'paid', 'unpaid'
  String _firmFilter = 'ALL'; // 'ALL' or firm name
  String _bankFilter = 'ALL'; // 'ALL' or deposit bank name
  int _activeTab = 0; // 0 = Register, 1 = Ledger & PDF, 2 = Banks & Firms
  int? _selectedIndex;
  final Set<String> _checkedIds = {};
  static const String _gridPersistenceKey = 'payment_receive_register_v1';
  static const List<String> _allGridColumns = [
    'SEL',
    'MODE',
    'RECEIVED DATE',
    'CHQ NO.',
    'RECEIVED BANK',
    'CHQ AMT',
    'PARTY NAME',
    'GST / CHALLANS',
    'BILL AMT',
    'DIS. AMT',
    'AFTER DIS',
    'DEPOSIT DATE',
    'DEP. CHQ',
    'DEPOSIT BANK',
    'GST +5%',
    'WITH GST',
    'TDS (-1%)',
    'FINAL AMT',
    'FIRM',
    'ACTIONS',
  ];
  final Set<String> _hiddenColumns = {};
  final List<String> _columnOrder = List<String>.of(_allGridColumns);
  int _gridRevision = 0;

  @override
  void initState() {
    super.initState();
    AppShortcuts.registerSearchFocus(_searchFocusNode);
    try {
      final storage = context.read<StorageService>();
      final savedHidden = storage.loadGridHiddenColumns(_gridPersistenceKey);
      if (savedHidden != null) {
        _hiddenColumns.addAll(savedHidden);
      }
      final savedOrder = storage.loadGridColumnOrder(_gridPersistenceKey);
      if (savedOrder != null && savedOrder.isNotEmpty) {
        final merged = <String>[
          for (final l in savedOrder)
            if (_allGridColumns.contains(l)) l,
          for (final l in _allGridColumns)
            if (!savedOrder.contains(l)) l,
        ];
        _columnOrder
          ..clear()
          ..addAll(merged);
      }
    } catch (_) {}
  }

  int get _activeFilterCount {
    int c = 0;
    if (_searchQuery.trim().isNotEmpty) c++;
    if (_modeFilter != 'all') c++;
    if (_statusFilter != 'all') c++;
    if (_firmFilter != 'ALL') c++;
    if (_bankFilter != 'ALL') c++;
    return c;
  }

  void _openFiltersDrawer(ChallanProvider provider) {
    showAppRightFilterDrawer(
      context,
      title: 'Payment Filters & Columns',
      onReset: () {
        setState(() {
          _searchController.clear();
          _searchQuery = '';
          _modeFilter = 'all';
          _statusFilter = 'all';
          _firmFilter = 'ALL';
          _bankFilter = 'ALL';
        });
      },
      builder: (ctx, setDrawerState) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppSearchField(
              controller: _searchController,
              focusNode: _searchFocusNode,
              currentQuery: _searchQuery,
              hintText: 'Search party, bill no, chq no, bank, firm...',
              onChanged: (v) {
                setState(() => _searchQuery = v);
                setDrawerState(() {});
              },
              onClear: () {
                _searchController.clear();
                setState(() => _searchQuery = '');
                setDrawerState(() {});
              },
            ),
            const SizedBox(height: 14),
            Text(
              'Payment Mode',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                AppFilterChip(
                  label: 'All',
                  selected: _modeFilter == 'all',
                  onSelected: (_) {
                    setState(() => _modeFilter = 'all');
                    setDrawerState(() {});
                  },
                ),
                AppFilterChip(
                  label: 'Cash',
                  selected: _modeFilter == 'cash',
                  onSelected: (_) {
                    setState(() => _modeFilter = 'cash');
                    setDrawerState(() {});
                  },
                ),
                AppFilterChip(
                  label: 'Cheque',
                  selected: _modeFilter == 'cheque',
                  onSelected: (_) {
                    setState(() => _modeFilter = 'cheque');
                    setDrawerState(() {});
                  },
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              'Payment Status',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                AppFilterChip(
                  label: 'All Status',
                  selected: _statusFilter == 'all',
                  onSelected: (_) {
                    setState(() => _statusFilter = 'all');
                    setDrawerState(() {});
                  },
                ),
                AppFilterChip(
                  label: 'Paid',
                  selected: _statusFilter == 'paid',
                  onSelected: (_) {
                    setState(() => _statusFilter = 'paid');
                    setDrawerState(() {});
                  },
                ),
                AppFilterChip(
                  label: 'Unpaid',
                  selected: _statusFilter == 'unpaid',
                  onSelected: (_) {
                    setState(() => _statusFilter = 'unpaid');
                    setDrawerState(() {});
                  },
                ),
              ],
            ),
            const SizedBox(height: 14),
            DropdownButtonFormField<String>(
              initialValue: (_firmFilter == 'ALL' ||
                      provider.firms.any((f) => f.name == _firmFilter))
                  ? _firmFilter
                  : 'ALL',
              isDense: true,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: 'Firm (${provider.firms.length})',
                isDense: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              items: [
                const DropdownMenuItem(value: 'ALL', child: Text('All Firms')),
                ...provider.firms.map(
                  (f) => DropdownMenuItem(
                    value: f.name,
                    child: Text(f.name, overflow: TextOverflow.ellipsis),
                  ),
                ),
              ],
              onChanged: (v) {
                setState(() => _firmFilter = v ?? 'ALL');
                setDrawerState(() {});
              },
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              initialValue: (_bankFilter == 'ALL' ||
                      provider.bankAccounts
                          .any((b) => b.bankName == _bankFilter))
                  ? _bankFilter
                  : 'ALL',
              isDense: true,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: 'Deposit Bank',
                isDense: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              items: [
                const DropdownMenuItem(value: 'ALL', child: Text('All Banks')),
                ...provider.bankAccounts.map(
                  (b) => DropdownMenuItem(
                    value: b.bankName,
                    child: Text(
                      b.displayLabel,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ],
              onChanged: (v) {
                setState(() => _bankFilter = v ?? 'ALL');
                setDrawerState(() {});
              },
            ),
            const Divider(height: 24),
            AppGridColumnsSection(
              allColumns: _columnOrder,
              hiddenColumns: _hiddenColumns,
              onToggleColumn: (label) {
                setState(() {
                  if (_hiddenColumns.contains(label)) {
                    _hiddenColumns.remove(label);
                  } else {
                    _hiddenColumns.add(label);
                  }
                });
                try {
                  context.read<StorageService>().saveGridHiddenColumns(
                        _gridPersistenceKey,
                        _hiddenColumns.toList(),
                      );
                } catch (_) {}
                setDrawerState(() {});
              },
              onReorderColumn: (oldIndex, newIndex) {
                setState(() {
                  if (newIndex > oldIndex) newIndex--;
                  final item = _columnOrder.removeAt(oldIndex);
                  _columnOrder.insert(newIndex, item);
                });
                try {
                  context.read<StorageService>().saveGridColumnOrder(
                        _gridPersistenceKey,
                        _columnOrder,
                      );
                } catch (_) {}
                setDrawerState(() {});
              },
              onResetColumns: () async {
                setState(() {
                  _hiddenColumns.clear();
                  _columnOrder
                    ..clear()
                    ..addAll(_allGridColumns);
                  _gridRevision++;
                });
                try {
                  await context
                      .read<StorageService>()
                      .resetGridPreferences(_gridPersistenceKey);
                } catch (_) {}
                setDrawerState(() {});
              },
            ),
          ],
        );
      },
    );
  }

  @override
  void dispose() {
    AppShortcuts.unregisterSearchFocus(_searchFocusNode);
    _searchController.dispose();
    _searchFocusNode.dispose();
    super.dispose();
  }

  Future<void> _openEntryDialog([PaymentReceiveEntry? entry]) async {
    await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => PaymentReceiveEntryDialog(entryToEdit: entry),
    );
  }

  Future<void> _deleteEntry(PaymentReceiveEntry entry) async {
    final confirmed = await promptPasswordConfirmation(
      context,
      title: 'Move Payment Receive to Recycle Bin',
      message:
          'Move payment receive for "${entry.partyName}" (${Formatters.currency(entry.effectiveFinalAmount)}) to Recycle Bin?',
    );
    if (!confirmed || !mounted) return;
    await context.read<ChallanProvider>().deletePaymentReceiveEntry(entry.id);
    if (mounted) {
      setState(() => _checkedIds.remove(entry.id));
      AppSnackBar.show(context, message: 'Moved to Recycle Bin');
    }
  }

  Future<void> _bulkDeleteSelected() async {
    final ids = _checkedIds.toList();
    if (ids.isEmpty) return;
    final confirmed = await promptPasswordConfirmation(
      context,
      title: 'Move ${ids.length} Entries to Recycle Bin',
      message:
          'Move ${ids.length} selected Payment Receive entries to Recycle Bin? You can restore them anytime.',
      actionLabel: 'Move to Bin',
      icon: Icons.delete_outline,
      iconColor: AppColors.warningText,
    );
    if (!confirmed || !mounted) return;
    await context
        .read<ChallanProvider>()
        .deleteMultiplePaymentReceiveEntries(ids);
    if (mounted) {
      setState(() => _checkedIds.clear());
      AppSnackBar.show(
        context,
        message: 'Moved ${ids.length} entries to Recycle Bin',
      );
    }
  }

  Future<void> _exportExcel(
    ChallanProvider provider,
    List<PaymentReceiveEntry> entries,
  ) async {
    final path = await ExportService.generatePaymentReceiveExcel(
      entries: entries,
      title: provider.companyName,
    );
    if (mounted) {
      AppSnackBar.show(
        context,
        message: 'Excel saved: $path',
        backgroundColor: AppColors.excel,
      );
    }
  }

  void _exportPdf(
    ChallanProvider provider,
    List<PaymentReceiveEntry> entries,
  ) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog.fullscreen(
        backgroundColor: Theme.of(ctx).scaffoldBackgroundColor,
        child: Scaffold(
          appBar: AppBar(
            leading: IconButton(
              icon: const Icon(Icons.arrow_back),
              onPressed: () => Navigator.of(ctx).pop(),
            ),
            title: const Text(
              'Payment Receive PDF Report Builder',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
          ),
          body: const Padding(
            padding: EdgeInsets.all(14),
            child: PaymentReceivePdfBuilder(),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ChallanProvider>();
    final allEntries = provider.paymentReceiveEntries;

    final filtered = allEntries.where((e) {
      if (_modeFilter != 'all' && e.paymentMode.toLowerCase() != _modeFilter) {
        return false;
      }
      if (_firmFilter != 'ALL' && e.firmName.toUpperCase() != _firmFilter) {
        return false;
      }
      if (_bankFilter != 'ALL') {
        final target = _bankFilter.toLowerCase();
        final matchAavel = e.aavelBankName.toLowerCase().contains(target);
        final matchGai = e.gaiBankName.toLowerCase().contains(target);
        if (!matchAavel && !matchGai) return false;
      }
      if (_searchQuery.trim().isNotEmpty) {
        final q = _searchQuery.trim().toLowerCase();
        final matches = e.partyName.toLowerCase().contains(q) ||
            e.gstBillNo.toLowerCase().contains(q) ||
            e.aavelChqNo.toLowerCase().contains(q) ||
            e.aavelBankName.toLowerCase().contains(q) ||
            e.gaiChqNo.toLowerCase().contains(q) ||
            e.gaiBankName.toLowerCase().contains(q) ||
            e.firmName.toLowerCase().contains(q) ||
            e.notes.toLowerCase().contains(q) ||
            e.linkedChallanNos.any((n) => n.toLowerCase().contains(q));
        if (!matches) return false;
      }
      if (_statusFilter != 'all') {
        final linked = provider.challans
            .where((c) => e.linkedChallanIds.contains(c.id))
            .toList();
        final isPaid = linked.isNotEmpty
            ? linked.every((c) => c.isFullyPaid)
            : (e.isCash ||
                e.gaiDate != null ||
                e.gaiBankName.trim().isNotEmpty ||
                e.gaiChqNo.trim().isNotEmpty);
        if (_statusFilter == 'paid' && !isPaid) return false;
        if (_statusFilter == 'unpaid' && isPaid) return false;
      }
      return true;
    }).toList()
      ..sort((a, b) => b.aavelDate.compareTo(a.aavelDate));

    final double totalBillAmt =
        filtered.fold(0.0, (sum, e) => sum + e.billAmount);
    final double totalDisFivePct =
        filtered.fold(0.0, (sum, e) => sum + e.discountAmount);
    final double totalDisNet =
        filtered.fold(0.0, (sum, e) => sum + (e.billAmount - e.discountAmount));
    final double totalGstFivePct =
        filtered.fold(0.0, (sum, e) => sum + e.gstFivePctAmount);
    final double totalGstAmt =
        filtered.fold(0.0, (sum, e) => sum + e.gstTotalAmount);
    final double totalTdsAmt =
        filtered.fold(0.0, (sum, e) => sum + e.tdsAmount);
    final double totalFinalNetAmt =
        filtered.fold(0.0, (sum, e) => sum + e.effectiveFinalAmount);
    final int cashCount = filtered.where((e) => e.isCash).length;
    final int chqCount = filtered.length - cashCount;

    return Focus(
      autofocus: false,
      child: CallbackShortcuts(
        bindings: {
          ...AppShortcuts.bothModifiers(
            LogicalKeyboardKey.keyR,
            () => _openEntryDialog(),
            shift: true,
          ),
          ...AppShortcuts.bothModifiers(
            LogicalKeyboardKey.keyN,
            () => _openEntryDialog(),
            shift: true,
          ),
        },
        child: Padding(
          padding: const EdgeInsets.all(AppDesignTokens.gapLg),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppSectionHeader(
                title: _activeTab == 0
                    ? 'Payment Receive Register'
                    : (_activeTab == 1
                        ? 'Payment Receive Ledger & Custom PDF'
                        : 'Banks & Firms Master'),
                subtitle: _activeTab == 0
                    ? 'Single-row Cash & Cheque payment receive register with Dis %, Deposit details & GST +5%'
                    : (_activeTab == 1
                        ? 'Filter records, pick exact columns, preview & export custom Ledger PDF'
                        : 'Manage Deposit Bank Accounts and 18+ GST Firms'),
                actions: [
                  SegmentedButton<int>(
                    segments: [
                      const ButtonSegment(
                        value: 0,
                        label: Text('Register'),
                        icon: Icon(Icons.payments_outlined, size: 16),
                      ),
                      const ButtonSegment(
                        value: 1,
                        label: Text('Ledger & PDF'),
                        icon: Icon(Icons.view_column_outlined, size: 16),
                      ),
                      ButtonSegment(
                        value: 2,
                        label: Text('Banks & Firms (${provider.bankAccounts.length}/${provider.firms.length})'),
                        icon: const Icon(Icons.account_balance_outlined, size: 16),
                      ),
                    ],
                    selected: {_activeTab},
                    onSelectionChanged: (s) => setState(() => _activeTab = s.first),
                  ),
                  if (_activeTab == 0) ...[
                    AppRightFilterButton(
                      activeCount: _activeFilterCount,
                      onPressed: () => _openFiltersDrawer(provider),
                    ),
                    AppSecondaryButton(
                      label: 'Excel',
                      icon: Icons.table_view_outlined,
                      onPressed: filtered.isEmpty
                          ? null
                          : () => _exportExcel(provider, filtered),
                    ),
                    AppSecondaryButton(
                      label: 'PDF',
                      icon: Icons.picture_as_pdf_outlined,
                      onPressed: filtered.isEmpty
                          ? null
                          : () => _exportPdf(provider, filtered),
                    ),
                    AppPrimaryButton(
                      label: 'Add Payment Receive (Ctrl+Shift+R)',
                      icon: Icons.add,
                      onPressed: () => _openEntryDialog(),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 10),
              if (_activeTab == 2)
                const Expanded(child: BanksView())
              else if (_activeTab == 1)
                const Expanded(child: PaymentReceivePdfBuilder())
              else ...[

              // KPI Row
              LayoutBuilder(
                builder: (context, constraints) {
                  return Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      SizedBox(
                        width: 220,
                        child: AppKpiCard(
                          label: 'TOTAL BILL AMT (${filtered.length})',
                          value: Formatters.currency(totalBillAmt),
                          subtitle: 'Cash: $cashCount • Cheque: $chqCount',
                          icon: Icons.receipt_long_outlined,
                          color: AppColors.primary,
                        ),
                      ),
                      SizedBox(
                        width: 210,
                        child: AppKpiCard(
                          label: 'TOTAL DISCOUNT',
                          value: Formatters.currency(totalDisFivePct),
                          subtitle: 'After Dis: ${Formatters.currency(totalDisNet)}',
                          icon: Icons.discount_outlined,
                          color: AppColors.amberAccent,
                        ),
                      ),
                      SizedBox(
                        width: 210,
                        child: AppKpiCard(
                          label: 'TOTAL GST (+5%)',
                          value: Formatters.currency(totalGstFivePct),
                          subtitle: 'Tax component',
                          icon: Icons.account_balance_outlined,
                          color: AppColors.infoBlue,
                        ),
                      ),
                      SizedBox(
                        width: 240,
                        child: AppKpiCard(
                          label: 'TOTAL FINAL AMT',
                          value: Formatters.currency(totalFinalNetAmt),
                          subtitle: totalTdsAmt > 0
                              ? 'With GST: ${Formatters.currency(totalGstAmt)} • TDS: -${Formatters.currency(totalTdsAmt)}'
                              : 'After Dis + GST 5%',
                          icon: Icons.payments_outlined,
                          color: Theme.of(context).brightness == Brightness.dark
                              ? Colors.white
                              : AppColors.successText,
                        ),
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 10),

              if (_checkedIds.isNotEmpty) ...[
                AppCard(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  borderColor: AppColors.warningText.withValues(alpha: 0.45),
                  child: Row(
                    children: [
                      Icon(Icons.checklist_rounded, size: 18, color: AppColors.primary),
                      const SizedBox(width: 8),
                      Text(
                        '${_checkedIds.length} selected',
                        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(width: 12),
                      TextButton(
                        onPressed: () => setState(() {
                          if (_checkedIds.length == filtered.length) {
                            _checkedIds.clear();
                          } else {
                            _checkedIds
                              ..clear()
                              ..addAll(filtered.map((e) => e.id));
                          }
                        }),
                        child: Text(
                          _checkedIds.length == filtered.length ? 'Unselect All' : 'Select All (${filtered.length})',
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                      const Spacer(),
                      TextButton(
                        onPressed: () => setState(() => _checkedIds.clear()),
                        child: const Text('Clear', style: TextStyle(fontSize: 12)),
                      ),
                      const SizedBox(width: 8),
                      AppDangerButton(
                        label: 'Delete Selected (${_checkedIds.length})',
                        icon: Icons.delete_outline,
                        filled: true,
                        onPressed: _bulkDeleteSelected,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
              ],

              // Single-row Excel Data Grid
              Expanded(
                child: AppExcelDataGrid<PaymentReceiveEntry>(
                  key: ValueKey('pr_grid_$_gridRevision'),
                  persistenceKey: _gridPersistenceKey,
                  fitToWidth: true,
                  externalHiddenColumns: _hiddenColumns,
                  externalColumnOrder: _columnOrder,
                  items: filtered,
                  selectedIndex: _selectedIndex,
                  onSelectIndex: (idx) =>
                      setState(() => _selectedIndex = idx),
                  onActivate: (item) =>
                      _checkedIds.length > 1 ? null : _openEntryDialog(item),
                  onEdit: (item) =>
                      _checkedIds.length > 1 ? null : _openEntryDialog(item),
                  onDelete: _deleteEntry,
                  minWidth: 1820,
                  emptyMessage:
                      'No Payment Receive entries yet. Click "Add Payment Receive" or press Ctrl+Shift+R.',
                    columns: [
                      AppExcelColumn<PaymentReceiveEntry>(
                        label: 'SEL',
                        fixedWidth: 40,
                        align: TextAlign.center,
                        cellBuilder: (c, e, _) => Checkbox(
                          value: _checkedIds.contains(e.id),
                          visualDensity: VisualDensity.compact,
                          onChanged: (v) {
                            setState(() {
                              if (v == true) {
                                _checkedIds.add(e.id);
                              } else {
                                _checkedIds.remove(e.id);
                              }
                            });
                          },
                        ),
                      ),
                      AppExcelColumn<PaymentReceiveEntry>(
                        label: 'MODE',
                        fixedWidth: 66,
                        cellBuilder: (c, e, _) => Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: (e.isCash
                                    ? AppColors.successText
                                    : AppColors.infoBlue)
                                .withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            e.isCash ? 'CASH' : 'CHQ',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color:
                                  e.isCash ? AppColors.successText : AppColors.infoBlue,
                            ),
                          ),
                        ),
                      ),
                      AppExcelColumn<PaymentReceiveEntry>(
                        label: 'RECEIVED DATE',
                        fixedWidth: 92,
                        cellBuilder: (c, e, _) => FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            Formatters.shortDate(e.aavelDate),
                            maxLines: 1,
                            style: const TextStyle(fontSize: 11.5),
                          ),
                        ),
                      ),
                      AppExcelColumn<PaymentReceiveEntry>(
                        label: 'CHQ NO.',
                        fixedWidth: 78,
                        cellBuilder: (c, e, _) => Text(
                          e.aavelChqNo.isEmpty ? '-' : e.aavelChqNo,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 11.5),
                        ),
                      ),
                      AppExcelColumn<PaymentReceiveEntry>(
                        label: 'RECEIVED BANK',
                        fixedWidth: 105,
                        cellBuilder: (c, e, _) => Text(
                          e.aavelBankName.isEmpty ? '-' : e.aavelBankName,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 11.5),
                        ),
                      ),
                      AppExcelColumn<PaymentReceiveEntry>(
                        label: 'CHQ AMT',
                        fixedWidth: 88,
                        align: TextAlign.right,
                        cellBuilder: (c, e, _) => FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerRight,
                          child: Text(
                            e.aavelChqAmount > 0
                                ? Formatters.currency(e.aavelChqAmount, showDecimals: false)
                                : '-',
                            maxLines: 1,
                            textAlign: TextAlign.right,
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                      AppExcelColumn<PaymentReceiveEntry>(
                        label: 'PARTY NAME',
                        flex: 3,
                        cellBuilder: (c, e, _) => Text(
                          e.partyName,
                          softWrap: true,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      AppExcelColumn<PaymentReceiveEntry>(
                        label: 'GST / CHALLANS',
                        fixedWidth: 130,
                        cellBuilder: (c, e, _) {
                          final gst = e.gstBillNo.isEmpty ? '-' : e.gstBillNo;
                          final chStr = e.linkedChallanNos.isNotEmpty
                              ? 'Ch. #${e.linkedChallanNos.join(', #')}'
                              : '';
                          return Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                gst,
                                softWrap: true,
                                style: const TextStyle(fontSize: 11),
                              ),
                              if (chStr.isNotEmpty)
                                Text(
                                  chStr,
                                  softWrap: true,
                                  style: TextStyle(
                                    fontSize: 10,
                                    color: AppColors.primary,
                                  ),
                                ),
                            ],
                          );
                        },
                      ),
                      AppExcelColumn<PaymentReceiveEntry>(
                        label: 'BILL AMT',
                        fixedWidth: 92,
                        align: TextAlign.right,
                        cellBuilder: (c, e, _) => FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerRight,
                          child: Text(
                            Formatters.currency(e.billAmount, showDecimals: false),
                            maxLines: 1,
                            textAlign: TextAlign.right,
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                      AppExcelColumn<PaymentReceiveEntry>(
                        label: 'DIS. AMT',
                        fixedWidth: 100,
                        align: TextAlign.right,
                        cellBuilder: (c, e, _) {
                          final pctStr = e.discountPct % 1 == 0
                              ? e.discountPct.toStringAsFixed(0)
                              : e.discountPct.toStringAsFixed(1);
                          return FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerRight,
                            child: Text(
                              '${Formatters.currency(e.discountAmount, showDecimals: true)} ($pctStr%)',
                              maxLines: 1,
                              textAlign: TextAlign.right,
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppColors.amberAccent,
                              ),
                            ),
                          );
                        },
                      ),
                      AppExcelColumn<PaymentReceiveEntry>(
                        label: 'AFTER DIS',
                        fixedWidth: 88,
                        align: TextAlign.right,
                        cellBuilder: (c, e, _) => FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerRight,
                          child: Text(
                            Formatters.currency(
                              e.billAmount - e.discountAmount,
                              showDecimals: true,
                            ),
                            maxLines: 1,
                            textAlign: TextAlign.right,
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                      AppExcelColumn<PaymentReceiveEntry>(
                        label: 'DEPOSIT DATE',
                        fixedWidth: 88,
                        cellBuilder: (c, e, _) => FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            e.gaiDate != null
                                ? Formatters.shortDate(e.gaiDate!)
                                : '-',
                            maxLines: 1,
                            style: const TextStyle(fontSize: 11.5),
                          ),
                        ),
                      ),
                      AppExcelColumn<PaymentReceiveEntry>(
                        label: 'DEP. CHQ',
                        fixedWidth: 76,
                        cellBuilder: (c, e, _) => Text(
                          e.gaiChqNo.isEmpty ? '-' : e.gaiChqNo,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 11.5),
                        ),
                      ),
                      AppExcelColumn<PaymentReceiveEntry>(
                        label: 'DEPOSIT BANK',
                        fixedWidth: 96,
                        cellBuilder: (c, e, _) => Text(
                          e.gaiBankName.isEmpty ? '-' : e.gaiBankName,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 11.5),
                        ),
                      ),
                      AppExcelColumn<PaymentReceiveEntry>(
                        label: 'GST +5%',
                        fixedWidth: 80,
                        align: TextAlign.right,
                        cellBuilder: (c, e, _) => FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerRight,
                          child: Text(
                            Formatters.currency(
                              e.gstFivePctAmount,
                              showDecimals: true,
                            ),
                            maxLines: 1,
                            textAlign: TextAlign.right,
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: AppColors.infoBlue,
                            ),
                          ),
                        ),
                      ),
                      AppExcelColumn<PaymentReceiveEntry>(
                        label: 'WITH GST',
                        fixedWidth: 92,
                        align: TextAlign.right,
                        cellBuilder: (c, e, _) => FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerRight,
                          child: Text(
                            Formatters.currency(
                              e.gstTotalAmount,
                              showDecimals: true,
                            ),
                            maxLines: 1,
                            textAlign: TextAlign.right,
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                      AppExcelColumn<PaymentReceiveEntry>(
                        label: 'TDS (-1%)',
                        fixedWidth: 78,
                        align: TextAlign.right,
                        cellBuilder: (c, e, _) => FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerRight,
                          child: Text(
                            e.tdsAmount > 0
                                ? '-${Formatters.currency(e.tdsAmount, showDecimals: true)}'
                                : '-',
                            maxLines: 1,
                            textAlign: TextAlign.right,
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: AppColors.amberAccent,
                            ),
                          ),
                        ),
                      ),
                      AppExcelColumn<PaymentReceiveEntry>(
                        label: 'FINAL AMT',
                        fixedWidth: 98,
                        align: TextAlign.right,
                        cellBuilder: (c, e, _) => FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerRight,
                          child: Text(
                            Formatters.currency(
                              e.effectiveFinalAmount,
                              showDecimals: true,
                            ),
                            maxLines: 1,
                            textAlign: TextAlign.right,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: Theme.of(c).brightness == Brightness.dark
                                  ? Colors.white
                                  : Colors.black87,
                            ),
                          ),
                        ),
                      ),
                      AppExcelColumn<PaymentReceiveEntry>(
                        label: 'FIRM',
                        fixedWidth: 52,
                        cellBuilder: (c, e, _) => Text(
                          e.firmName.isEmpty ? '-' : e.firmName,
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      AppExcelColumn<PaymentReceiveEntry>(
                        label: 'ACTIONS',
                        fixedWidth: 74,
                        cellBuilder: (c, e, _) {
                          final hideEdit = _checkedIds.length > 1;
                          return Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (!hideEdit)
                                InkWell(
                                  onTap: () => _openEntryDialog(e),
                                  child: Padding(
                                    padding: const EdgeInsets.all(4),
                                    child: Icon(
                                      Icons.edit_outlined,
                                      size: 16,
                                      color: AppColors.primary,
                                    ),
                                  ),
                                ),
                              InkWell(
                                onTap: () => _deleteEntry(e),
                                child: const Padding(
                                  padding: EdgeInsets.all(4),
                                  child: Icon(
                                    Icons.delete_outline,
                                    size: 16,
                                    color: AppColors.overdueRed,
                                  ),
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ],
                    footer: Wrap(
                      spacing: 18,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          'TOTAL (${filtered.length})',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          'Bill: ${Formatters.currency(totalBillAmt)}',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          'Dis: ${Formatters.currency(totalDisFivePct, showDecimals: true)}',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.bold,
                            color: AppColors.amberAccent,
                          ),
                        ),
                        Text(
                          'After Dis: ${Formatters.currency(totalDisNet, showDecimals: true)}',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          'GST +5%: ${Formatters.currency(totalGstFivePct, showDecimals: true)}',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.bold,
                            color: AppColors.infoBlue,
                          ),
                        ),
                        Text(
                          'With GST: ${Formatters.currency(totalGstAmt, showDecimals: true)}',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (totalTdsAmt > 0)
                          Text(
                            'TDS: -${Formatters.currency(totalTdsAmt, showDecimals: true)}',
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.bold,
                              color: AppColors.amberAccent,
                            ),
                          ),
                        Text(
                          'Final: ${Formatters.currency(totalFinalNetAmt, showDecimals: true)}',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: Theme.of(context).brightness == Brightness.dark
                                ? Colors.white
                                : Colors.black87,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
