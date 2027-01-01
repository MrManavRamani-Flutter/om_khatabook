import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';
import '../../models/payment_receive_entry.dart';
import '../../providers/challan_provider.dart';
import '../../services/export_service.dart';
import '../../services/storage_service.dart';
import '../../theme/app_colors.dart';
import '../common/app_ui.dart';

class PaymentReceivePdfBuilder extends StatefulWidget {
  const PaymentReceivePdfBuilder({super.key});

  @override
  State<PaymentReceivePdfBuilder> createState() =>
      _PaymentReceivePdfBuilderState();
}

class _PaymentReceivePdfBuilderState extends State<PaymentReceivePdfBuilder> {
  final TextEditingController _searchCtrl = TextEditingController();
  final TextEditingController _companyCtrl = TextEditingController();
  final TextEditingController _titleCtrl = TextEditingController(
    text: 'Payment Receive Ledger Statement',
  );
  final TextEditingController _subtitleCtrl = TextEditingController();
  final TextEditingController _footerCtrl = TextEditingController();

  String _query = '';
  String _modeFilter = 'all';
  String _statusFilter = 'all'; // 'all', 'paid', 'unpaid'
  String _firmFilter = 'ALL';
  String _partyFilter = 'ALL';
  String _bankFilter = 'ALL';
  String _periodFilter = 'all';
  DateTime? _customStart;
  DateTime? _customEnd;
  bool _showHeaderTotals = true;
  bool _initializedCompany = false;
  double _sidebarWidth = 320.0;
  double _previewZoom = 1.0;

  final List<PaymentReceiveField> _fieldOrder =
      List<PaymentReceiveField>.of(PaymentReceiveField.values);

  final Set<PaymentReceiveField> _selectedFields = {
    PaymentReceiveField.receivedDate,
    PaymentReceiveField.partyName,
    PaymentReceiveField.linkedChallans,
    PaymentReceiveField.gstBillNo,
    PaymentReceiveField.billAmt,
    PaymentReceiveField.disAmt,
    PaymentReceiveField.afterDis,
    PaymentReceiveField.gst5Pct,
    PaymentReceiveField.gstTotalAmt,
    PaymentReceiveField.tdsAmt,
    PaymentReceiveField.finalNetAmt,
    PaymentReceiveField.paidStatus,
    PaymentReceiveField.depositDate,
    PaymentReceiveField.depositBank,
    PaymentReceiveField.firmName,
  };

  @override
  void initState() {
    super.initState();
    _loadSavedFieldPreferences();
  }

  void _loadSavedFieldPreferences() {
    final storage = context.read<StorageService>();
    _previewZoom = storage.loadPaymentPdfPreviewZoom();
    _sidebarWidth = storage.loadPaymentPdfSidebarWidth();
    final savedOrder = storage.loadPaymentPdfFieldOrder();
    if (savedOrder != null && savedOrder.isNotEmpty) {
      final byName = {for (final f in PaymentReceiveField.values) f.name: f};
      final restored = <PaymentReceiveField>[];
      for (final name in savedOrder) {
        final f = byName[name];
        if (f != null && !restored.contains(f)) restored.add(f);
      }
      for (final f in PaymentReceiveField.values) {
        if (!restored.contains(f)) restored.add(f);
      }
      _fieldOrder
        ..clear()
        ..addAll(restored);
    }
    final savedSelected = storage.loadPaymentPdfSelectedFields();
    if (savedSelected != null && savedSelected.isNotEmpty) {
      final byName = {for (final f in PaymentReceiveField.values) f.name: f};
      final restoredSel = <PaymentReceiveField>{};
      for (final name in savedSelected) {
        final f = byName[name];
        if (f != null) restoredSel.add(f);
      }
      if (restoredSel.isNotEmpty) {
        _selectedFields
          ..clear()
          ..addAll(restoredSel);
      }
    }
  }

  void _persistFieldPreferences() {
    final storage = context.read<StorageService>();
    storage.savePaymentPdfFieldOrder(_fieldOrder.map((f) => f.name).toList());
    storage.savePaymentPdfSelectedFields(
      _selectedFields.map((f) => f.name).toList(),
    );
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _companyCtrl.dispose();
    _titleCtrl.dispose();
    _subtitleCtrl.dispose();
    _footerCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDateRange() async {
    final now = DateTime.now();
    final res = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(now.year + 2),
      initialDateRange: (_customStart != null && _customEnd != null)
          ? DateTimeRange(start: _customStart!, end: _customEnd!)
          : DateTimeRange(
              start: now.subtract(const Duration(days: 30)),
              end: now,
            ),
    );
    if (res != null && mounted) {
      setState(() {
        _periodFilter = 'custom';
        _customStart = res.start;
        _customEnd = res.end;
      });
    }
  }

  void _applyPreset(String preset) {
    setState(() {
      _selectedFields.clear();
      if (preset == 'all') {
        _selectedFields.addAll(PaymentReceiveField.values);
      } else if (preset == 'cheque') {
        _selectedFields.addAll([
          PaymentReceiveField.receivedDate,
          PaymentReceiveField.receivedChqNo,
          PaymentReceiveField.receivedBank,
          PaymentReceiveField.receivedChqAmt,
          PaymentReceiveField.partyName,
          PaymentReceiveField.linkedChallans,
          PaymentReceiveField.billAmt,
          PaymentReceiveField.depositDate,
          PaymentReceiveField.depositChqNo,
          PaymentReceiveField.depositBank,
          PaymentReceiveField.finalNetAmt,
          PaymentReceiveField.firmName,
        ]);
      } else if (preset == 'ledger') {
        _selectedFields.addAll([
          PaymentReceiveField.receivedDate,
          PaymentReceiveField.linkedChallans,
          PaymentReceiveField.partyName,
          PaymentReceiveField.designNo,
          PaymentReceiveField.description,
          PaymentReceiveField.challanAmount,
          PaymentReceiveField.gstBillNo,
          PaymentReceiveField.paidStatus,
          PaymentReceiveField.balanceDue,
          PaymentReceiveField.notes,
        ]);
      } else if (preset == 'gst') {
        _selectedFields.addAll([
          PaymentReceiveField.receivedDate,
          PaymentReceiveField.partyName,
          PaymentReceiveField.linkedChallans,
          PaymentReceiveField.gstBillNo,
          PaymentReceiveField.billAmt,
          PaymentReceiveField.disPct,
          PaymentReceiveField.disAmt,
          PaymentReceiveField.afterDis,
          PaymentReceiveField.gst5Pct,
          PaymentReceiveField.gstTotalAmt,
          PaymentReceiveField.tdsAmt,
          PaymentReceiveField.finalNetAmt,
          PaymentReceiveField.firmName,
        ]);
      } else {
        _selectedFields.addAll([
          PaymentReceiveField.mode,
          PaymentReceiveField.receivedDate,
          PaymentReceiveField.receivedChqNo,
          PaymentReceiveField.receivedBank,
          PaymentReceiveField.receivedChqAmt,
          PaymentReceiveField.partyName,
          PaymentReceiveField.linkedChallans,
          PaymentReceiveField.gstBillNo,
          PaymentReceiveField.billAmt,
          PaymentReceiveField.disAmt,
          PaymentReceiveField.afterDis,
          PaymentReceiveField.depositDate,
          PaymentReceiveField.depositBank,
          PaymentReceiveField.gst5Pct,
          PaymentReceiveField.gstTotalAmt,
          PaymentReceiveField.tdsAmt,
          PaymentReceiveField.finalNetAmt,
          PaymentReceiveField.firmName,
        ]);
      }
    });
    _persistFieldPreferences();
  }

  List<PaymentReceiveEntry> _filterEntries(
    List<PaymentReceiveEntry> all,
    ChallanProvider provider,
  ) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));
    final q = _query.trim().toLowerCase();

    return all.where((e) {
      if (_modeFilter != 'all' && e.paymentMode.toLowerCase() != _modeFilter) {
        return false;
      }
      if (_firmFilter != 'ALL' && e.firmName.toUpperCase() != _firmFilter) {
        return false;
      }
      if (_partyFilter != 'ALL' &&
          e.partyName.trim().toLowerCase() != _partyFilter.toLowerCase()) {
        return false;
      }
      if (_bankFilter != 'ALL') {
        final b = _bankFilter.toLowerCase();
        if (!e.aavelBankName.toLowerCase().contains(b) &&
            !e.gaiBankName.toLowerCase().contains(b)) {
          return false;
        }
      }
      final d = DateTime(e.aavelDate.year, e.aavelDate.month, e.aavelDate.day);
      if (_periodFilter == 'today' && d != today) return false;
      if (_periodFilter == 'yesterday' && d != yesterday) return false;
      if (_periodFilter == 'week' &&
          d.isBefore(today.subtract(const Duration(days: 7)))) {
        return false;
      }
      if (_periodFilter == 'month' &&
          d.isBefore(today.subtract(const Duration(days: 30)))) {
        return false;
      }
      if (_periodFilter == 'custom' &&
          _customStart != null &&
          _customEnd != null) {
        final s = DateTime(_customStart!.year, _customStart!.month, _customStart!.day);
        final end = DateTime(_customEnd!.year, _customEnd!.month, _customEnd!.day);
        if (d.isBefore(s) || d.isAfter(end)) return false;
      }
      if (q.isNotEmpty) {
        final matches = e.partyName.toLowerCase().contains(q) ||
            e.gstBillNo.toLowerCase().contains(q) ||
            e.aavelChqNo.toLowerCase().contains(q) ||
            e.aavelBankName.toLowerCase().contains(q) ||
            e.gaiChqNo.toLowerCase().contains(q) ||
            e.gaiBankName.toLowerCase().contains(q) ||
            e.firmName.toLowerCase().contains(q) ||
            e.notes.toLowerCase().contains(q);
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
  }

  String _buildFilterLabel() {
    final parts = <String>[
      if (_partyFilter != 'ALL') 'Party: $_partyFilter' else 'All Parties',
      if (_firmFilter != 'ALL') 'Firm: $_firmFilter' else 'All Firms',
      if (_modeFilter != 'all') _modeFilter.toUpperCase() else 'All Modes',
      if (_bankFilter != 'ALL') 'Bank: $_bankFilter',
      if (_periodFilter != 'all') 'Period: $_periodFilter',
    ];
    return parts.join(' | ');
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ChallanProvider>();
    if (!_initializedCompany) {
      _companyCtrl.text = provider.companyName;
      _initializedCompany = true;
    }

    final allEntries = provider.paymentReceiveEntries;
    final filtered = _filterEntries(allEntries, provider);
    final orderedFields = _fieldOrder
        .where(_selectedFields.contains)
        .toList();

    final partyNames = <String>{
      for (final e in allEntries)
        if (e.partyName.trim().isNotEmpty) e.partyName.trim(),
    }.toList()
      ..sort();

    final filterLabel = _buildFilterLabel();
    final previewKey = ValueKey(
      'pr_builder_${filtered.length}_$_modeFilter-$_statusFilter-$_firmFilter-$_partyFilter-$_bankFilter-$_periodFilter-${_customStart?.millisecondsSinceEpoch}-${_customEnd?.millisecondsSinceEpoch}-$_query-${orderedFields.map((e) => e.index).join(',')}-$_showHeaderTotals-${_companyCtrl.text}-${_titleCtrl.text}-${_subtitleCtrl.text}-${_footerCtrl.text}',
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final maxSidebar = (constraints.maxWidth * 0.55).clamp(260.0, 540.0);
        final safeSidebarW = _sidebarWidth.clamp(240.0, maxSidebar);
        return Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              width: safeSidebarW,
              child: AppCard(
            padding: const EdgeInsets.all(14),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(Icons.picture_as_pdf_rounded,
                          size: 18, color: AppColors.primary),
                      const SizedBox(width: 8),
                      const Text(
                        'PDF Report Builder',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Filters',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  AppSearchField(
                    controller: _searchCtrl,
                    hintText: 'Search party, bill, chq, bank...',
                    currentQuery: _query,
                    onChanged: (v) => setState(() => _query = v),
                    onClear: () {
                      _searchCtrl.clear();
                      setState(() => _query = '');
                    },
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    initialValue:
                        partyNames.contains(_partyFilter) ? _partyFilter : 'ALL',
                    isDense: true,
                    isExpanded: true,
                    decoration: const InputDecoration(
                        labelText: 'Party', isDense: true),
                    items: [
                      const DropdownMenuItem(
                          value: 'ALL', child: Text('All Parties')),
                      ...partyNames.map(
                        (p) => DropdownMenuItem(
                          value: p,
                          child: Text(p, overflow: TextOverflow.ellipsis),
                        ),
                      ),
                    ],
                    onChanged: (v) => setState(() => _partyFilter = v ?? 'ALL'),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: _firmFilter,
                          isDense: true,
                          decoration: const InputDecoration(
                              labelText: 'Firm', isDense: true),
                          items: [
                            const DropdownMenuItem(
                                value: 'ALL', child: Text('All Firms')),
                            ...provider.firms.map(
                              (f) => DropdownMenuItem(
                                value: f.name.toUpperCase(),
                                child: Text(f.name.toUpperCase()),
                              ),
                            ),
                          ],
                          onChanged: (v) =>
                              setState(() => _firmFilter = v ?? 'ALL'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          initialValue: _modeFilter,
                          isDense: true,
                          decoration: const InputDecoration(
                              labelText: 'Mode', isDense: true),
                          items: const [
                            DropdownMenuItem(
                                value: 'all', child: Text('All Modes')),
                            DropdownMenuItem(
                                value: 'cash', child: Text('Cash')),
                            DropdownMenuItem(
                                value: 'cheque', child: Text('Cheque')),
                          ],
                          onChanged: (v) =>
                              setState(() => _modeFilter = v ?? 'all'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    initialValue: _statusFilter,
                    isDense: true,
                    decoration: const InputDecoration(
                      labelText: 'Payment Status',
                      isDense: true,
                    ),
                    items: const [
                      DropdownMenuItem(
                          value: 'all', child: Text('All (Paid & Unpaid)')),
                      DropdownMenuItem(value: 'paid', child: Text('Paid Only')),
                      DropdownMenuItem(
                          value: 'unpaid', child: Text('Unpaid / Pending')),
                    ],
                    onChanged: (v) =>
                        setState(() => _statusFilter = v ?? 'all'),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    initialValue: _bankFilter,
                    isDense: true,
                    isExpanded: true,
                    decoration: const InputDecoration(
                        labelText: 'Bank', isDense: true),
                    items: [
                      const DropdownMenuItem(
                          value: 'ALL', child: Text('All Banks')),
                      ...provider.bankAccounts.map(
                        (b) => DropdownMenuItem(
                          value: b.bankName,
                          child: Text(b.bankName,
                              overflow: TextOverflow.ellipsis),
                        ),
                      ),
                    ],
                    onChanged: (v) => setState(() => _bankFilter = v ?? 'ALL'),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    initialValue: _periodFilter,
                    isDense: true,
                    decoration: const InputDecoration(
                        labelText: 'Date Period', isDense: true),
                    items: const [
                      DropdownMenuItem(value: 'all', child: Text('All Dates')),
                      DropdownMenuItem(value: 'today', child: Text('Today')),
                      DropdownMenuItem(
                          value: 'yesterday', child: Text('Yesterday')),
                      DropdownMenuItem(
                          value: 'week', child: Text('Last 7 Days')),
                      DropdownMenuItem(
                          value: 'month', child: Text('Last 30 Days')),
                      DropdownMenuItem(
                          value: 'custom', child: Text('Custom Date Range')),
                    ],
                    onChanged: (v) {
                      if (v == 'custom') {
                        _pickDateRange();
                      } else {
                        setState(() => _periodFilter = v ?? 'all');
                      }
                    },
                  ),
                  const Divider(height: 24),
                  Text(
                    'Editable Header & Footer',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: AppColors.primary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _companyCtrl,
                    style: const TextStyle(fontSize: 12.5),
                    decoration: const InputDecoration(
                      labelText: 'Company / Header Name',
                      isDense: true,
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _titleCtrl,
                    style: const TextStyle(fontSize: 12.5),
                    decoration: const InputDecoration(
                      labelText: 'Report Title',
                      isDense: true,
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _subtitleCtrl,
                    style: const TextStyle(fontSize: 12.5),
                    decoration: const InputDecoration(
                      labelText: 'Custom Subtitle (Optional)',
                      hintText: 'Auto from filters',
                      isDense: true,
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _footerCtrl,
                    style: const TextStyle(fontSize: 12.5),
                    decoration: const InputDecoration(
                      labelText: 'PDF Footer Note',
                      hintText: 'System Generated Statement',
                      isDense: true,
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                  const Divider(height: 24),
                  Text(
                    'Layout & Visible PDF Columns',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: AppColors.primary,
                    ),
                  ),
                  SwitchListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Show Header KPI Totals',
                        style: TextStyle(fontSize: 12.5)),
                    value: _showHeaderTotals,
                    onChanged: (v) => setState(() => _showHeaderTotals = v),
                  ),
                  Wrap(
                    spacing: 4,
                    children: [
                      TextButton(
                        onPressed: () => _applyPreset('all'),
                        child: const Text('All', style: TextStyle(fontSize: 11)),
                      ),
                      TextButton(
                        onPressed: () => _applyPreset('default'),
                        child: const Text('Default',
                            style: TextStyle(fontSize: 11)),
                      ),
                      TextButton(
                        onPressed: () => _applyPreset('ledger'),
                        child: const Text('Ledger',
                            style: TextStyle(fontSize: 11)),
                      ),
                      TextButton(
                        onPressed: () => _applyPreset('cheque'),
                        child: const Text('Cheque',
                            style: TextStyle(fontSize: 11)),
                      ),
                      TextButton(
                        onPressed: () => _applyPreset('gst'),
                        child: const Text('GST', style: TextStyle(fontSize: 11)),
                      ),
                      TextButton(
                        onPressed: () {
                          setState(() {
                            _fieldOrder
                              ..clear()
                              ..addAll(PaymentReceiveField.values);
                          });
                          _persistFieldPreferences();
                        },
                        child: const Text('Reset Order',
                            style: TextStyle(fontSize: 11)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Drag handle to reorder columns (${orderedFields.length}/${_fieldOrder.length} active)',
                    style: TextStyle(
                      fontSize: 10.5,
                      color: AppColors.mutedBodyText(context),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    height: 300,
                    decoration: BoxDecoration(
                      border: Border.all(
                        color: AppColors.dividerLine(context, alpha: 0.25),
                      ),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: ReorderableListView.builder(
                      buildDefaultDragHandles: false,
                      itemCount: _fieldOrder.length,
                      onReorder: (oldIndex, newIndex) {
                        setState(() {
                          if (newIndex > oldIndex) newIndex--;
                          final item = _fieldOrder.removeAt(oldIndex);
                          _fieldOrder.insert(newIndex, item);
                        });
                        _persistFieldPreferences();
                      },
                      itemBuilder: (context, index) {
                        final f = _fieldOrder[index];
                        final selected = _selectedFields.contains(f);
                        return Container(
                          key: ValueKey('pr_field_${f.name}'),
                          decoration: BoxDecoration(
                            border: Border(
                              bottom: BorderSide(
                                color: AppColors.dividerLine(context, alpha: 0.1),
                              ),
                            ),
                          ),
                          child: Row(
                            children: [
                              ReorderableDragStartListener(
                                index: index,
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 8,
                                  ),
                                  child: Icon(
                                    Icons.drag_indicator_rounded,
                                    size: 16,
                                    color: AppColors.mutedBodyText(context),
                                  ),
                                ),
                              ),
                              Checkbox(
                                value: selected,
                                visualDensity: VisualDensity.compact,
                                onChanged: (val) {
                                  setState(() {
                                    if (val == true) {
                                      _selectedFields.add(f);
                                    } else if (_selectedFields.length > 1) {
                                      _selectedFields.remove(f);
                                    }
                                  });
                                  _persistFieldPreferences();
                                },
                              ),
                              Expanded(
                                child: Text(
                                  f.label,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: selected
                                        ? FontWeight.w600
                                        : FontWeight.normal,
                                    color: selected
                                        ? null
                                        : AppColors.mutedBodyText(context),
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.arrow_upward_rounded,
                                    size: 14),
                                visualDensity: VisualDensity.compact,
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(
                                  minWidth: 26,
                                  minHeight: 26,
                                ),
                                tooltip: 'Move up',
                                onPressed: index > 0
                                    ? () {
                                        setState(() {
                                          final item =
                                              _fieldOrder.removeAt(index);
                                          _fieldOrder.insert(index - 1, item);
                                        });
                                        _persistFieldPreferences();
                                      }
                                    : null,
                              ),
                              IconButton(
                                icon: const Icon(Icons.arrow_downward_rounded,
                                    size: 14),
                                visualDensity: VisualDensity.compact,
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(
                                  minWidth: 26,
                                  minHeight: 26,
                                ),
                                tooltip: 'Move down',
                                onPressed: index < _fieldOrder.length - 1
                                    ? () {
                                        setState(() {
                                          final item =
                                              _fieldOrder.removeAt(index);
                                          _fieldOrder.insert(index + 1, item);
                                        });
                                        _persistFieldPreferences();
                                      }
                                    : null,
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        MouseRegion(
          cursor: SystemMouseCursors.resizeColumn,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onHorizontalDragUpdate: (details) {
              setState(() {
                _sidebarWidth = (_sidebarWidth + details.delta.dx)
                    .clamp(240.0, maxSidebar);
              });
            },
            onHorizontalDragEnd: (_) {
              context
                  .read<StorageService>()
                  .savePaymentPdfSidebarWidth(_sidebarWidth);
            },
            child: Container(
              width: 12,
              alignment: Alignment.center,
              child: Container(
                width: 3,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.dividerLine(context, alpha: 0.45),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
          ),
        ),
        Expanded(
          child: AppCard(
            padding: const EdgeInsets.all(0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.06),
                    border: Border(
                      bottom: BorderSide(
                        color: AppColors.dividerLine(context, alpha: 0.18),
                      ),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.preview_outlined,
                        size: 16,
                        color: AppColors.primary,
                      ),
                      const SizedBox(width: 6),
                      const Text(
                        'PDF Preview',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const Spacer(),
                      IconButton(
                        tooltip: 'Smaller Preview',
                        icon: const Icon(Icons.zoom_out_rounded, size: 18),
                        visualDensity: VisualDensity.compact,
                        onPressed: _previewZoom > 0.55
                            ? () {
                                setState(
                                  () => _previewZoom =
                                      (_previewZoom - 0.1).clamp(0.5, 1.3),
                                );
                                context
                                    .read<StorageService>()
                                    .savePaymentPdfPreviewZoom(_previewZoom);
                              }
                            : null,
                      ),
                      Text(
                        '${(_previewZoom * 100).round()}%',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Larger Preview',
                        icon: const Icon(Icons.zoom_in_rounded, size: 18),
                        visualDensity: VisualDensity.compact,
                        onPressed: _previewZoom < 1.25
                            ? () {
                                setState(
                                  () => _previewZoom =
                                      (_previewZoom + 0.1).clamp(0.5, 1.3),
                                );
                                context
                                    .read<StorageService>()
                                    .savePaymentPdfPreviewZoom(_previewZoom);
                              }
                            : null,
                      ),
                      const SizedBox(width: 6),
                      TextButton.icon(
                        onPressed: (_previewZoom != 1.0 ||
                                _sidebarWidth != 320.0)
                            ? () {
                                setState(() {
                                  _previewZoom = 1.0;
                                  _sidebarWidth = 320.0;
                                });
                                final storage = context.read<StorageService>();
                                storage.savePaymentPdfPreviewZoom(1.0);
                                storage.savePaymentPdfSidebarWidth(320.0);
                              }
                            : null,
                        icon: const Icon(Icons.restart_alt_rounded, size: 15),
                        label: const Text(
                          'Reset Size',
                          style: TextStyle(fontSize: 11.5),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: LayoutBuilder(
                    builder: (previewCtx, previewConstraints) {
                      final maxPageW = (previewConstraints.maxWidth - 28) *
                          _previewZoom;
                      return ClipRRect(
                        borderRadius: const BorderRadius.vertical(
                          bottom: Radius.circular(12),
                        ),
                        child: PdfPreview(
                          key: previewKey,
                          initialPageFormat: PdfPageFormat.a4.landscape,
                          maxPageWidth: maxPageW.clamp(320.0, 1400.0),
                          canChangeOrientation: false,
                          canChangePageFormat: false,
                          canDebug: false,
                          allowPrinting: true,
                          allowSharing: true,
                          pdfFileName:
                              'OM_Mavtar_Payment_Ledger_${DateTime.now().millisecondsSinceEpoch}.pdf',
                          build: (_) =>
                              ExportService.generateCustomPaymentReceivePdfData(
                            entries: filtered,
                            fields: orderedFields,
                            challans: provider.challans,
                            companyName: _companyCtrl.text,
                            reportTitle: _titleCtrl.text,
                            customSubtitle: _subtitleCtrl.text,
                            footerNote: _footerCtrl.text,
                            showHeaderTotals: _showHeaderTotals,
                            filterLabel: filterLabel,
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
      },
    );
  }
}
