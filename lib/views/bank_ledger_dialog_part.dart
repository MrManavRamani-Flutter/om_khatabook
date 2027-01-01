part of 'banks_view.dart';

/// Full-screen Bank Account Ledger showing which Party deposited how much
/// Cheque amount into this specific bank account, with status filter & drill-down.
class BankLedgerDialog extends StatefulWidget {
  final BankAccount account;

  const BankLedgerDialog({super.key, required this.account});

  @override
  State<BankLedgerDialog> createState() => _BankLedgerDialogState();
}

class _BankLedgerDialogState extends State<BankLedgerDialog> {
  final _searchCtrl = TextEditingController();
  String _query = '';
  ChequeStatus? _statusFilter;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ChallanProvider>();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final allEntries = matchChallansForBankAccount(
      widget.account,
      provider.challans,
    );
    final payRecEntries = matchPaymentReceivesForBankAccount(
      widget.account,
      provider.paymentReceiveEntries,
    );

    double totalCleared = 0;
    double totalPending = 0;
    double totalBounced = 0;
    for (final c in allEntries) {
      final amt = c.chequeDetails?.chequeAmount ?? c.finalAmount;
      final st = c.chequeDetails?.status;
      if (st == ChequeStatus.cleared) {
        totalCleared += amt;
      } else if (st == ChequeStatus.bounced) {
        totalBounced += amt;
      } else {
        totalPending += amt;
      }
    }
    for (final p in payRecEntries) {
      totalCleared += p.billAmount;
    }

    final q = _query.trim().toLowerCase();
    final filtered = allEntries.where((c) {
      if (_statusFilter != null && c.chequeDetails?.status != _statusFilter) {
        return false;
      }
      if (q.isEmpty) return true;
      return c.partyName.toLowerCase().contains(q) ||
          c.challanNo.toLowerCase().contains(q) ||
          (c.chequeDetails?.chequeNo.toLowerCase().contains(q) ?? false);
    }).toList();

    return Dialog.fullscreen(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      child: Scaffold(
        appBar: AppBar(
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () => Navigator.of(context).pop(),
          ),
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.account.bankName,
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              Text(
                [
                  if (widget.account.accountName.isNotEmpty)
                    widget.account.accountName,
                  if (widget.account.accountNumber.isNotEmpty)
                    'A/c ${widget.account.accountNumber}',
                  if (widget.account.ifscCode.isNotEmpty)
                    'IFSC: ${widget.account.ifscCode}',
                ].join('  •  '),
                style: TextStyle(
                  fontSize: 11.5,
                  color: AppColors.mutedBodyText(context),
                ),
              ),
            ],
          ),
          actions: [
            TextButton.icon(
              onPressed: () => Navigator.of(context).pop(),
              icon: const Icon(Icons.close, size: 17),
              label: const Text(AppStrings.close),
            ),
            const SizedBox(width: 8),
          ],
        ),
        body: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // KPI SUMMARY ROW
              Row(
                children: [
                  Expanded(
                    child: AppKpiCard(
                      label: 'Cleared Deposits',
                      value: Formatters.currency(totalCleared),
                      icon: Icons.check_circle_outline,
                      color: AppColors.successText,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: AppKpiCard(
                      label: 'Pending Cheques',
                      value: Formatters.currency(totalPending),
                      icon: Icons.schedule,
                      color: AppColors.pendingText,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: AppKpiCard(
                      label: 'Bounced',
                      value: Formatters.currency(totalBounced),
                      icon: Icons.error_outline,
                      color: AppColors.warningText,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: AppKpiCard(
                      label: 'Total Entries',
                      value: '${allEntries.length}',
                      icon: Icons.receipt_long,
                      color: AppColors.primary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              // SEARCH + STATUS FILTER
              Row(
                children: [
                  Expanded(
                    child: AppSearchField(
                      controller: _searchCtrl,
                      hintText: 'Search Party Name, Challan #, or Cheque No...',
                      currentQuery: _query,
                      onChanged: (v) => setState(() => _query = v),
                      onClear: () {
                        _searchCtrl.clear();
                        setState(() => _query = '');
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Wrap(
                    spacing: 6,
                    children: [
                      ChoiceChip(
                        label: const Text('All', style: TextStyle(fontSize: 11.5)),
                        selected: _statusFilter == null,
                        onSelected: (_) => setState(() => _statusFilter = null),
                      ),
                      ...ChequeStatus.values.map(
                        (s) => ChoiceChip(
                          label: Text(s.label, style: const TextStyle(fontSize: 11.5)),
                          selected: _statusFilter == s,
                          onSelected: (_) => setState(() => _statusFilter = s),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 10),

              // PARTY-WISE DEPOSIT LIST
              Expanded(
                child: Builder(
                  builder: (ctx) {
                    final filteredPayRec = payRecEntries.where((p) {
                      if (_statusFilter != null &&
                          _statusFilter != ChequeStatus.cleared) {
                        return false;
                      }
                      if (q.isEmpty) return true;
                      return p.partyName.toLowerCase().contains(q) ||
                          p.gstBillNo.toLowerCase().contains(q) ||
                          p.aavelChqNo.toLowerCase().contains(q) ||
                          p.gaiChqNo.toLowerCase().contains(q);
                    }).toList();

                    if (filtered.isEmpty && filteredPayRec.isEmpty) {
                      return Center(
                        child: Text(
                          allEntries.isEmpty && payRecEntries.isEmpty
                              ? 'No Cheque entries deposited in this bank account yet.'
                              : 'No matching Cheque entries.',
                          style: TextStyle(color: AppColors.mutedBodyText(ctx)),
                        ),
                      );
                    }

                    return SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (filteredPayRec.isNotEmpty) ...[
                            Text(
                              'Payment Receive Cheques (${filteredPayRec.length})',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: AppColors.primary,
                              ),
                            ),
                            const SizedBox(height: 6),
                            AppExcelDataGrid<PaymentReceiveEntry>(
                              items: filteredPayRec,
                              minWidth: 780,
                              shrinkWrap: true,
                              columns: [
                                AppExcelColumn<PaymentReceiveEntry>(
                                  label: 'RECEIVED DATE',
                                  fixedWidth: 96,
                                  cellBuilder: (_, p, _) => Text(
                                    Formatters.shortDate(p.aavelDate),
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                ),
                                AppExcelColumn<PaymentReceiveEntry>(
                                  label: 'PARTY NAME',
                                  flex: 3,
                                  cellBuilder: (_, p, _) => Text(
                                    p.partyName,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                                AppExcelColumn<PaymentReceiveEntry>(
                                  label: 'GST BILL',
                                  fixedWidth: 92,
                                  cellBuilder: (_, p, _) => Text(
                                    p.gstBillNo.isEmpty ? '-' : p.gstBillNo,
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                ),
                                AppExcelColumn<PaymentReceiveEntry>(
                                  label: 'CHQ NO.',
                                  fixedWidth: 96,
                                  cellBuilder: (_, p, _) => Text(
                                    p.gaiChqNo.isNotEmpty
                                        ? p.gaiChqNo
                                        : (p.aavelChqNo.isEmpty ? '-' : p.aavelChqNo),
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.primary,
                                    ),
                                  ),
                                ),
                                AppExcelColumn<PaymentReceiveEntry>(
                                  label: 'FIRM',
                                  fixedWidth: 64,
                                  cellBuilder: (_, p, _) => Text(
                                    p.firmName.isEmpty ? '-' : p.firmName,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                                AppExcelColumn<PaymentReceiveEntry>(
                                  label: 'BILL AMT (₹)',
                                  flex: 2,
                                  align: TextAlign.right,
                                  cellBuilder: (_, p, _) => Text(
                                    Formatters.currency(p.billAmount),
                                    textAlign: TextAlign.right,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.successText,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                          ],
                          if (filtered.isNotEmpty) ...[
                            Text(
                              'Challan Cheques (${filtered.length})',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: AppColors.primary,
                              ),
                            ),
                            const SizedBox(height: 6),
                            AppDataTableShell(
                        minWidth: 780,
                        header: const Row(
                          children: [
                            SizedBox(width: 96, child: AppTableHeaderCell('DATE')),
                            SizedBox(width: 90, child: AppTableHeaderCell('CHALLAN #')),
                            Expanded(flex: 3, child: AppTableHeaderCell('PARTY NAME')),
                            Expanded(flex: 2, child: AppTableHeaderCell('CHEQUE NO.')),
                            SizedBox(width: 96, child: AppTableHeaderCell('CHQ DATE')),
                            SizedBox(
                              width: 145,
                              child: AppTableHeaderCell(
                                'STATUS',
                                alignment: Alignment.center,
                              ),
                            ),
                            Expanded(
                              flex: 2,
                              child: AppTableHeaderCell(
                                'AMOUNT (₹)',
                                alignment: Alignment.centerRight,
                              ),
                            ),
                          ],
                        ),
                        body: SizedBox(
                          height: (filtered.length * 44.0).clamp(120.0, 340.0),
                          child: ListView.separated(
                            itemCount: filtered.length,
                          separatorBuilder: (_, _) => Divider(
                            height: 1,
                            color: AppColors.dividerLine(context, alpha: 0.12),
                          ),
                          itemBuilder: (_, idx) {
                            final c = filtered[idx];
                            final chq = c.chequeDetails!;
                            final stColor = chq.status == ChequeStatus.cleared
                                ? AppColors.successText
                                : (chq.status == ChequeStatus.bounced
                                    ? AppColors.warningText
                                    : AppColors.pendingText);
                            return Material(
                              color: AppColors.tableRowBg(isDark, idx.isEven),
                              child: InkWell(
                                onTap: () => showDialog(
                                  context: context,
                                  builder: (_) => ViewChallanDialog(entry: c),
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 7,
                                  ),
                                  child: Row(
                                    children: [
                                      SizedBox(
                                        width: 96,
                                        child: Text(
                                          Formatters.date(c.date),
                                          style: const TextStyle(fontSize: 12),
                                        ),
                                      ),
                                      SizedBox(
                                        width: 90,
                                        child: Text(
                                          '#${c.challanNo}',
                                          style: const TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                      Expanded(
                                        flex: 3,
                                        child: Text(
                                          c.partyName,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            fontSize: 12.5,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                      Expanded(
                                        flex: 2,
                                        child: Text(
                                          chq.chequeNo,
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: AppColors.primary,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                      SizedBox(
                                        width: 96,
                                        child: Text(
                                          Formatters.date(chq.chequeDate),
                                          style: const TextStyle(fontSize: 12),
                                        ),
                                      ),
                                      SizedBox(
                                        width: 145,
                                        child: Row(
                                          mainAxisAlignment: MainAxisAlignment.center,
                                          children: [
                                            Container(
                                              padding: const EdgeInsets.symmetric(
                                                horizontal: 8,
                                                vertical: 2,
                                              ),
                                              decoration: BoxDecoration(
                                                color: stColor.withValues(alpha: 0.14),
                                                borderRadius: BorderRadius.circular(5),
                                              ),
                                              child: Text(
                                                chq.status.label,
                                                style: TextStyle(
                                                  fontSize: 10.5,
                                                  fontWeight: FontWeight.bold,
                                                  color: stColor,
                                                ),
                                              ),
                                            ),
                                            if (chq.status != ChequeStatus.cleared)
                                              IconButton(
                                                icon: const Icon(
                                                  Icons.check_circle_outline,
                                                  size: 16,
                                                  color: AppColors.successText,
                                                ),
                                                padding: EdgeInsets.zero,
                                                constraints: const BoxConstraints(
                                                  minWidth: 26,
                                                  minHeight: 26,
                                                ),
                                                tooltip: 'Mark Cheque Cleared',
                                                onPressed: () async {
                                                  final updated = c.copyWith(
                                                    chequeDetails: chq.copyWith(
                                                      status: ChequeStatus.cleared,
                                                    ),
                                                  );
                                                  await provider.updateChallan(updated);
                                                },
                                              ),
                                          ],
                                        ),
                                      ),
                                      Expanded(
                                        flex: 2,
                                        child: AppTableAmountCell(
                                          text: Formatters.currency(chq.chequeAmount),
                                          fontWeight: FontWeight.bold,
                                          color: stColor,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                        ),
                      ),
                          ],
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
    );
  }
}

