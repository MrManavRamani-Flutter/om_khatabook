part of 'payment_receive_view.dart';

class _PaymentReceiveLedgerTab extends StatefulWidget {
  const _PaymentReceiveLedgerTab();

  @override
  State<_PaymentReceiveLedgerTab> createState() =>
      _PaymentReceiveLedgerTabState();
}

class _PaymentReceiveLedgerTabState extends State<_PaymentReceiveLedgerTab> {
  final TextEditingController _searchCtrl = TextEditingController();
  String _query = '';
  String _modeFilter = 'all';
  String _firmFilter = 'ALL';
  String _partyFilter = 'ALL';
  String _bankFilter = 'ALL';
  String _periodFilter = 'all'; // all, today, yesterday, week, month, custom
  DateTime? _customStart;
  DateTime? _customEnd;
  int? _selectedIdx;

  final Set<PaymentReceiveField> _selectedFields = {
    PaymentReceiveField.mode,
    PaymentReceiveField.receivedDate,
    PaymentReceiveField.receivedChqNo,
    PaymentReceiveField.receivedBank,
    PaymentReceiveField.receivedChqAmt,
    PaymentReceiveField.partyName,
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
  };

  @override
  void dispose() {
    _searchCtrl.dispose();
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
          PaymentReceiveField.billAmt,
          PaymentReceiveField.depositDate,
          PaymentReceiveField.depositChqNo,
          PaymentReceiveField.depositBank,
          PaymentReceiveField.firmName,
        ]);
      } else if (preset == 'gst') {
        _selectedFields.addAll([
          PaymentReceiveField.receivedDate,
          PaymentReceiveField.partyName,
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
  }

  List<PaymentReceiveEntry> _filterEntries(List<PaymentReceiveEntry> all) {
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
      return true;
    }).toList()
      ..sort((a, b) => b.aavelDate.compareTo(a.aavelDate));
  }

  String _cellText(PaymentReceiveEntry e, PaymentReceiveField f) {
    final disNet = e.billAmount - e.discountAmount;
    switch (f) {
      case PaymentReceiveField.mode:
        return e.isCash ? 'CASH' : 'CHQ';
      case PaymentReceiveField.receivedDate:
        return Formatters.shortDate(e.aavelDate);
      case PaymentReceiveField.receivedChqNo:
        return e.aavelChqNo.isEmpty ? '-' : e.aavelChqNo;
      case PaymentReceiveField.receivedBank:
        return e.aavelBankName.isEmpty ? '-' : e.aavelBankName;
      case PaymentReceiveField.receivedChqAmt:
        return e.aavelChqAmount > 0 ? Formatters.currency(e.aavelChqAmount) : '-';
      case PaymentReceiveField.partyName:
        return e.partyName;
      case PaymentReceiveField.gstBillNo:
        return e.gstBillNo.isEmpty ? '-' : e.gstBillNo;
      case PaymentReceiveField.billAmt:
        return Formatters.currency(e.billAmount);
      case PaymentReceiveField.disPct:
        return '${e.discountPct % 1 == 0 ? e.discountPct.toStringAsFixed(0) : e.discountPct.toStringAsFixed(1)}%';
      case PaymentReceiveField.disAmt:
        return Formatters.currency(e.discountAmount, showDecimals: true);
      case PaymentReceiveField.afterDis:
        return Formatters.currency(disNet, showDecimals: true);
      case PaymentReceiveField.depositDate:
        return e.gaiDate != null ? Formatters.shortDate(e.gaiDate!) : '-';
      case PaymentReceiveField.depositChqNo:
        return e.gaiChqNo.isEmpty ? '-' : e.gaiChqNo;
      case PaymentReceiveField.depositBank:
        return e.gaiBankName.isEmpty ? '-' : e.gaiBankName;
      case PaymentReceiveField.gst5Pct:
        return Formatters.currency(e.gstFivePctAmount, showDecimals: true);
      case PaymentReceiveField.gstTotalAmt:
        return Formatters.currency(e.gstTotalAmount, showDecimals: true);
      case PaymentReceiveField.tdsAmt:
        return e.tdsAmount > 0
            ? '-${Formatters.currency(e.tdsAmount, showDecimals: true)}'
            : '-';
      case PaymentReceiveField.finalNetAmt:
        return Formatters.currency(e.effectiveFinalAmount, showDecimals: true);
      case PaymentReceiveField.firmName:
        return e.firmName.isEmpty ? '-' : e.firmName;
      case PaymentReceiveField.notes:
        return e.notes.isEmpty ? '-' : e.notes;
    }
  }

  void _openCustomPdfPreview(
    ChallanProvider provider,
    List<PaymentReceiveEntry> filtered,
  ) {
    final orderedFields = PaymentReceiveField.values
        .where(_selectedFields.contains)
        .toList();
    final filterParts = <String>[
      if (_modeFilter != 'all') _modeFilter.toUpperCase(),
      if (_firmFilter != 'ALL') 'Firm: $_firmFilter',
      if (_partyFilter != 'ALL') 'Party: $_partyFilter',
      if (_bankFilter != 'ALL') 'Bank: $_bankFilter',
      if (_periodFilter != 'all') 'Period: $_periodFilter',
    ];
    final filterLabel =
        filterParts.isEmpty ? 'All Records' : filterParts.join(' • ');

    showDialog(
      context: context,
      builder: (_) => ReportPdfPreviewDialog(
        dialogTitle: 'Custom Payment Receive Ledger PDF Preview',
        fileNamePrefix: 'OM_Mavtar_Payment_Ledger',
        pdfBuilder: () => ExportService.generateCustomPaymentReceivePdfData(
          entries: filtered,
          fields: orderedFields,
          companyName: provider.companyName,
          filterLabel: filterLabel,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ChallanProvider>();
    final allEntries = provider.paymentReceiveEntries;
    final filtered = _filterEntries(allEntries);
    final orderedFields = PaymentReceiveField.values
        .where(_selectedFields.contains)
        .toList();

    final partyNames = <String>{
      for (final e in allEntries)
        if (e.partyName.trim().isNotEmpty) e.partyName.trim(),
    }.toList()
      ..sort();

    final totalBill = filtered.fold(0.0, (s, e) => s + e.billAmount);
    final totalChqAmt = filtered.fold(0.0, (s, e) => s + e.aavelChqAmount);
    final totalTdsAmt = filtered.fold(0.0, (s, e) => s + e.tdsAmount);
    final totalFinalAmt = filtered.fold(0.0, (s, e) => s + e.effectiveFinalAmount);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // FILTERS BAR
        AppCard(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 10,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SizedBox(
                    width: 240,
                    child: AppSearchField(
                      controller: _searchCtrl,
                      hintText: 'Search party, bill, chq, bank...',
                      currentQuery: _query,
                      onChanged: (v) => setState(() => _query = v),
                      onClear: () {
                        _searchCtrl.clear();
                        setState(() => _query = '');
                      },
                    ),
                  ),
                  SizedBox(
                    width: 120,
                    child: DropdownButtonFormField<String>(
                      initialValue: _modeFilter,
                      isDense: true,
                      decoration: const InputDecoration(labelText: 'Mode', isDense: true),
                      items: const [
                        DropdownMenuItem(value: 'all', child: Text('All Modes')),
                        DropdownMenuItem(value: 'cash', child: Text('Cash')),
                        DropdownMenuItem(value: 'cheque', child: Text('Cheque')),
                      ],
                      onChanged: (v) => setState(() => _modeFilter = v ?? 'all'),
                    ),
                  ),
                  SizedBox(
                    width: 130,
                    child: DropdownButtonFormField<String>(
                      initialValue: _firmFilter,
                      isDense: true,
                      decoration: const InputDecoration(labelText: 'Firm', isDense: true),
                      items: [
                        const DropdownMenuItem(value: 'ALL', child: Text('All Firms')),
                        ...provider.firms.map(
                          (f) => DropdownMenuItem(
                            value: f.name.toUpperCase(),
                            child: Text(f.name.toUpperCase()),
                          ),
                        ),
                      ],
                      onChanged: (v) => setState(() => _firmFilter = v ?? 'ALL'),
                    ),
                  ),
                  SizedBox(
                    width: 200,
                    child: DropdownButtonFormField<String>(
                      initialValue: partyNames.contains(_partyFilter) ? _partyFilter : 'ALL',
                      isDense: true,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Party', isDense: true),
                      items: [
                        const DropdownMenuItem(value: 'ALL', child: Text('All Parties')),
                        ...partyNames.map(
                          (p) => DropdownMenuItem(
                            value: p,
                            child: Text(p, overflow: TextOverflow.ellipsis),
                          ),
                        ),
                      ],
                      onChanged: (v) => setState(() => _partyFilter = v ?? 'ALL'),
                    ),
                  ),
                  SizedBox(
                    width: 170,
                    child: DropdownButtonFormField<String>(
                      initialValue: _bankFilter,
                      isDense: true,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'Bank', isDense: true),
                      items: [
                        const DropdownMenuItem(value: 'ALL', child: Text('All Banks')),
                        ...provider.bankAccounts.map(
                          (b) => DropdownMenuItem(
                            value: b.bankName,
                            child: Text(b.bankName, overflow: TextOverflow.ellipsis),
                          ),
                        ),
                      ],
                      onChanged: (v) => setState(() => _bankFilter = v ?? 'ALL'),
                    ),
                  ),
                  SizedBox(
                    width: 145,
                    child: DropdownButtonFormField<String>(
                      initialValue: _periodFilter,
                      isDense: true,
                      decoration: const InputDecoration(labelText: 'Period', isDense: true),
                      items: const [
                        DropdownMenuItem(value: 'all', child: Text('All Time')),
                        DropdownMenuItem(value: 'today', child: Text('Today')),
                        DropdownMenuItem(value: 'yesterday', child: Text('Yesterday')),
                        DropdownMenuItem(value: 'week', child: Text('Last 7 Days')),
                        DropdownMenuItem(value: 'month', child: Text('Last 30 Days')),
                        DropdownMenuItem(value: 'custom', child: Text('Custom Range')),
                      ],
                      onChanged: (v) {
                        if (v == 'custom') {
                          _pickDateRange();
                        } else {
                          setState(() => _periodFilter = v ?? 'all');
                        }
                      },
                    ),
                  ),
                  AppPrimaryButton(
                    label: 'PDF Preview & Print (${orderedFields.length} cols)',
                    icon: Icons.picture_as_pdf_outlined,
                    onPressed: filtered.isEmpty || orderedFields.isEmpty
                        ? null
                        : () => _openCustomPdfPreview(provider, filtered),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              // FIELD SELECTOR (CHECKBOXES FOR LEDGER & PDF)
              Row(
                children: [
                  Text(
                    'Select Fields for Ledger & PDF (${orderedFields.length}/${PaymentReceiveField.values.length}):',
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                  ),
                  const Spacer(),
                  TextButton(
                    onPressed: () => _applyPreset('all'),
                    child: const Text('Select All', style: TextStyle(fontSize: 11.5)),
                  ),
                  TextButton(
                    onPressed: () => _applyPreset('default'),
                    child: const Text('Default', style: TextStyle(fontSize: 11.5)),
                  ),
                  TextButton(
                    onPressed: () => _applyPreset('cheque'),
                    child: const Text('Cheque Focus', style: TextStyle(fontSize: 11.5)),
                  ),
                  TextButton(
                    onPressed: () => _applyPreset('gst'),
                    child: const Text('GST Summary', style: TextStyle(fontSize: 11.5)),
                  ),
                ],
              ),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: PaymentReceiveField.values.map((f) {
                  final selected = _selectedFields.contains(f);
                  return FilterChip(
                    label: Text(f.label, style: const TextStyle(fontSize: 11.5)),
                    selected: selected,
                    visualDensity: VisualDensity.compact,
                    onSelected: (val) {
                      setState(() {
                        if (val) {
                          _selectedFields.add(f);
                        } else if (_selectedFields.length > 1) {
                          _selectedFields.remove(f);
                        }
                      });
                    },
                  );
                }).toList(),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),

        // LIVE CUSTOM LEDGER TABLE
        Expanded(
          child: orderedFields.isEmpty
              ? const Center(child: Text('Select at least 1 field above.'))
              : SingleChildScrollView(
                  child: AppExcelDataGrid<PaymentReceiveEntry>(
                    items: filtered,
                    selectedIndex: _selectedIdx,
                    onSelectIndex: (i) => setState(() => _selectedIdx = i),
                    minWidth: (orderedFields.length * 105.0).clamp(720.0, 1800.0),
                    emptyMessage: 'No Payment Receive entries match the selected filters.',
                    columns: orderedFields.map((f) {
                      final isWide = f == PaymentReceiveField.partyName ||
                          f == PaymentReceiveField.notes;
                      return AppExcelColumn<PaymentReceiveEntry>(
                        label: f.label.toUpperCase(),
                        fixedWidth: isWide ? null : 100,
                        flex: isWide ? 2 : 1,
                        align: f.isNumeric ? TextAlign.right : TextAlign.left,
                      cellBuilder: (c, e, _) => Text(
                        _cellText(e, f),
                        textAlign: f.isNumeric ? TextAlign.right : TextAlign.left,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: f == PaymentReceiveField.partyName ||
                                  f == PaymentReceiveField.finalNetAmt
                              ? FontWeight.w600
                              : FontWeight.normal,
                          color: f == PaymentReceiveField.finalNetAmt
                              ? (Theme.of(c).brightness == Brightness.dark
                                  ? Colors.white
                                  : Colors.black87)
                              : (f == PaymentReceiveField.tdsAmt
                                  ? AppColors.amberAccent
                                  : null),
                        ),
                      ),
                    );
                  }).toList(),
                  footer: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'LEDGER TOTAL (${filtered.length} entries)',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      Text(
                        'Rec. Chq Amt: ${Formatters.currency(totalChqAmt)}  •  Bill Amt: ${Formatters.currency(totalBill)}  •  TDS (-1%): ${Formatters.currency(totalTdsAmt, showDecimals: true)}  •  Final Amt: ${Formatters.currency(totalFinalAmt, showDecimals: true)}',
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
        ),
      ],
    );
  }
}
