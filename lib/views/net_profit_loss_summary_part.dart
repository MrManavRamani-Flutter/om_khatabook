part of 'net_profit_loss_view.dart';

extension _NetProfitLossSummaryExt on _NetProfitLossViewState {
  Widget _buildPartyWiseChallanSummaryCard(
    BuildContext context,
    ProfitLossCalculation calc,
    bool isDark,
  ) {
    final list = calc.partyWiseSummary;
    final totalFinal = list.fold<double>(0.0, (s, e) => s + e.finalAmount);
    final totalReceived = list.fold<double>(0.0, (s, e) => s + e.receivedAmount);
    final totalPending = list.fold<double>(0.0, (s, e) => s + e.pendingAmount);

    return AppCard(
      padding: const EdgeInsets.all(16),
      borderRadius: 14,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.groups_rounded, size: 18, color: AppColors.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Party-Wise Challan Summary (${list.length} Parties)',
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                ),
              ),
              Text(
                'Final • Received • Pending',
                style: TextStyle(
                  fontSize: 11.5,
                  color: AppColors.mutedBodyText(context),
                ),
              ),
              if (list.isNotEmpty) ...[
                const SizedBox(width: 8),
                IconButton(
                  tooltip: 'Export Party-Wise Summary PDF',
                  icon: Icon(Icons.picture_as_pdf_outlined, size: 18, color: AppColors.primary),
                  constraints: const BoxConstraints(),
                  padding: const EdgeInsets.all(4),
                  onPressed: () {
                    final provider = context.read<ChallanProvider>();
                    final rows = <List<String>>[
                      for (int i = 0; i < list.length; i++)
                        [
                          '${i + 1}',
                          list[i].partyName,
                          '${list[i].challanCount}',
                          'Rs. ${Formatters.currencyPdf(list[i].finalAmount)}',
                          'Rs. ${Formatters.currencyPdf(list[i].receivedAmount)}',
                          'Rs. ${Formatters.currencyPdf(list[i].pendingAmount)}',
                        ],
                      [
                        '',
                        'TOTAL',
                        '${list.fold<int>(0, (s, e) => s + e.challanCount)}',
                        'Rs. ${Formatters.currencyPdf(totalFinal)}',
                        'Rs. ${Formatters.currencyPdf(totalReceived)}',
                        'Rs. ${Formatters.currencyPdf(totalPending)}',
                      ],
                    ];
                    ExportService.shareGenericTablePdf(
                      title: 'PARTY-WISE CHALLAN SUMMARY',
                      subtitle: '${list.length} Parties • Final / Received / Pending',
                      headers: ['#', 'Party Name', 'Challans', 'Final Amt', 'Received', 'Pending'],
                      rows: rows,
                      filename: 'OM_Mavtar_Party_Wise_PnL_${DateTime.now().millisecondsSinceEpoch}.pdf',
                      companyName: provider.companyName,
                      companyTagline: provider.companyTagline,
                    );
                  },
                ),
              ],
            ],
          ),
          const SizedBox(height: 12),
          if (list.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Center(
                child: Text(
                  'No challan parties found for the selected filter.',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: AppColors.mutedBodyText(context),
                  ),
                ),
              ),
            )
          else ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.tableHeaderBg(isDark),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Row(
                children: [
                  Expanded(
                    flex: 4,
                    child: Text('PARTY NAME', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                  ),
                  SizedBox(
                    width: 70,
                    child: Text('CHALLANS', textAlign: TextAlign.right, style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                  ),
                  Expanded(
                    flex: 2,
                    child: Text('FINAL AMT', textAlign: TextAlign.right, style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                  ),
                  Expanded(
                    flex: 2,
                    child: Text('RECEIVED', textAlign: TextAlign.right, style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                  ),
                  Expanded(
                    flex: 2,
                    child: Text('PENDING (BAKI)', textAlign: TextAlign.right, style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 4),
            for (final p in list)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(color: AppColors.dividerLine(context, alpha: 0.12)),
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      flex: 4,
                      child: Text(
                        p.partyName,
                        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    SizedBox(
                      width: 70,
                      child: Text(
                        '${p.challanCount}',
                        textAlign: TextAlign.right,
                        style: TextStyle(fontSize: 12, color: AppColors.mutedBodyText(context)),
                      ),
                    ),
                    Expanded(
                      flex: 2,
                      child: Text(
                        Formatters.currency(p.finalAmount),
                        textAlign: TextAlign.right,
                        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold),
                      ),
                    ),
                    Expanded(
                      flex: 2,
                      child: Text(
                        Formatters.currency(p.receivedAmount),
                        textAlign: TextAlign.right,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.cashInGreen,
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 2,
                      child: Text(
                        Formatters.currency(p.pendingAmount),
                        textAlign: TextAlign.right,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.bold,
                          color: p.pendingAmount > 0
                              ? AppColors.warningAccent
                              : AppColors.cashInGreen,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.08),
                borderRadius: const BorderRadius.vertical(bottom: Radius.circular(8)),
              ),
              child: Row(
                children: [
                  const Expanded(
                    flex: 4,
                    child: Text('TOTAL', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold)),
                  ),
                  SizedBox(
                    width: 70,
                    child: Text(
                      '${list.fold<int>(0, (s, e) => s + e.challanCount)}',
                      textAlign: TextAlign.right,
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                    ),
                  ),
                  Expanded(
                    flex: 2,
                    child: Text(
                      Formatters.currency(totalFinal),
                      textAlign: TextAlign.right,
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.primary),
                    ),
                  ),
                  Expanded(
                    flex: 2,
                    child: Text(
                      Formatters.currency(totalReceived),
                      textAlign: TextAlign.right,
                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: AppColors.cashInGreen),
                    ),
                  ),
                  Expanded(
                    flex: 2,
                    child: Text(
                      Formatters.currency(totalPending),
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: totalPending > 0 ? AppColors.warningAccent : AppColors.cashInGreen,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildChallanRecordsCard(
    BuildContext context,
    ChallanProvider provider,
    bool isDark,
  ) {
    final cleanQuery = _searchController.text.trim().toLowerCase();
    final partFilter = _selectedParticularFilter?.trim().toLowerCase();
    final filteredChallans = provider.challans.where((c) {
      if (_selectedMonthKeys.isNotEmpty) {
        final key = '${c.date.year}-${c.date.month.toString().padLeft(2, '0')}';
        if (!_selectedMonthKeys.contains(key)) return false;
      }
      if (partFilter != null && partFilter.isNotEmpty) {
        if (c.partyName.trim().toLowerCase() != partFilter) return false;
      }
      if (cleanQuery.isNotEmpty) {
        final matchParty = c.partyName.toLowerCase().contains(cleanQuery);
        final matchNo = c.challanNo.toLowerCase().contains(cleanQuery);
        final matchDesign = c.designNo.toLowerCase().contains(cleanQuery);
        if (!matchParty && !matchNo && !matchDesign) return false;
      }
      return true;
    }).toList()
      ..sort((a, b) => b.date.compareTo(a.date));

    final visibleChallans = filteredChallans.take(50).toList();
    final totFinal =
        filteredChallans.fold<double>(0.0, (s, c) => s + c.finalAmount);
    final totRec = filteredChallans.fold<double>(0.0, (s, c) {
      final isRealized = c.paymentOption == PaymentOption.cash ||
          c.chequeDetails?.status == ChequeStatus.cleared;
      return s + (isRealized ? c.paidAmount : 0.0);
    });
    final totPend =
        filteredChallans.fold<double>(0.0, (s, c) => s + c.remainingAmount);

    return AppCard(
      padding: const EdgeInsets.all(16),
      borderRadius: 14,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.receipt_long_rounded, size: 18, color: AppColors.primary),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Challans in Profit & Loss (${filteredChallans.length} Challans)',
                  style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                ),
              ),
              if (filteredChallans.length > 50)
                Text(
                  'Showing latest 50 of ${filteredChallans.length}',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: AppColors.mutedBodyText(context),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (visibleChallans.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Center(
                child: Text(
                  'No challans found for the selected P&L filter.',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: AppColors.mutedBodyText(context),
                  ),
                ),
              ),
            )
          else ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.tableHeaderBg(isDark),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Row(
                children: [
                  SizedBox(
                    width: 88,
                    child: Text('DATE',
                        style: TextStyle(
                            fontSize: 11, fontWeight: FontWeight.bold)),
                  ),
                  SizedBox(
                    width: 72,
                    child: Text('CH. NO',
                        style: TextStyle(
                            fontSize: 11, fontWeight: FontWeight.bold)),
                  ),
                  Expanded(
                    flex: 3,
                    child: Text('PARTY NAME',
                        style: TextStyle(
                            fontSize: 11, fontWeight: FontWeight.bold)),
                  ),
                  SizedBox(
                    width: 66,
                    child: Text('MODE',
                        style: TextStyle(
                            fontSize: 11, fontWeight: FontWeight.bold)),
                  ),
                  Expanded(
                    flex: 2,
                    child: Text('FINAL AMT',
                        textAlign: TextAlign.right,
                        style: TextStyle(
                            fontSize: 11, fontWeight: FontWeight.bold)),
                  ),
                  Expanded(
                    flex: 2,
                    child: Text('RECEIVED',
                        textAlign: TextAlign.right,
                        style: TextStyle(
                            fontSize: 11, fontWeight: FontWeight.bold)),
                  ),
                  Expanded(
                    flex: 2,
                    child: Text('PENDING',
                        textAlign: TextAlign.right,
                        style: TextStyle(
                            fontSize: 11, fontWeight: FontWeight.bold)),
                  ),
                  SizedBox(width: 40),
                ],
              ),
            ),
            const SizedBox(height: 4),
            for (final c in visibleChallans)
              InkWell(
                onTap: () => showDialog(
                  context: context,
                  builder: (_) => ViewChallanDialog(entry: c),
                ),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(
                          color: AppColors.dividerLine(context, alpha: 0.12)),
                    ),
                  ),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 88,
                        child: Text(
                          Formatters.shortDate(c.date),
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                      SizedBox(
                        width: 72,
                        child: Text(
                          '#${c.challanNo}',
                          style: const TextStyle(
                              fontSize: 12, fontWeight: FontWeight.w600),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Expanded(
                        flex: 3,
                        child: Text(
                          c.partyName,
                          style: const TextStyle(
                              fontSize: 12.5, fontWeight: FontWeight.w600),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      SizedBox(
                        width: 66,
                        child: Text(
                          c.paymentOption == PaymentOption.cash
                              ? 'Cash'
                              : 'Cheque',
                          style: TextStyle(
                              fontSize: 11.5,
                              color: AppColors.mutedBodyText(context)),
                        ),
                      ),
                      Expanded(
                        flex: 2,
                        child: Text(
                          Formatters.currency(c.finalAmount),
                          textAlign: TextAlign.right,
                          style: const TextStyle(
                              fontSize: 12, fontWeight: FontWeight.bold),
                        ),
                      ),
                      Expanded(
                        flex: 2,
                        child: Text(
                          Formatters.currency(
                            (c.paymentOption == PaymentOption.cash ||
                                    c.chequeDetails?.status ==
                                        ChequeStatus.cleared)
                                ? c.paidAmount
                                : 0.0,
                          ),
                          textAlign: TextAlign.right,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.cashInGreen,
                          ),
                        ),
                      ),
                      Expanded(
                        flex: 2,
                        child: Text(
                          Formatters.currency(c.remainingAmount),
                          textAlign: TextAlign.right,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: c.remainingAmount > 0
                                ? AppColors.warningAccent
                                : AppColors.cashInGreen,
                          ),
                        ),
                      ),
                      SizedBox(
                        width: 40,
                        child: IconButton(
                          tooltip: 'View Challan #${c.challanNo}',
                          icon: const Icon(Icons.visibility_outlined, size: 16),
                          style: IconButton.styleFrom(
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            minimumSize: const Size(28, 28),
                            padding: const EdgeInsets.all(4),
                          ),
                          onPressed: () => showDialog(
                            context: context,
                            builder: (_) => ViewChallanDialog(entry: c),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.08),
                borderRadius:
                    const BorderRadius.vertical(bottom: Radius.circular(8)),
              ),
              child: Row(
                children: [
                  Expanded(
                    flex: 5,
                    child: Text(
                      'TOTAL (${filteredChallans.length} Challans)',
                      style: const TextStyle(
                          fontSize: 12.5, fontWeight: FontWeight.bold),
                    ),
                  ),
                  Expanded(
                    flex: 2,
                    child: Text(
                      Formatters.currency(totFinal),
                      textAlign: TextAlign.right,
                      style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: AppColors.primary),
                    ),
                  ),
                  Expanded(
                    flex: 2,
                    child: Text(
                      Formatters.currency(totRec),
                      textAlign: TextAlign.right,
                      style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: AppColors.cashInGreen),
                    ),
                  ),
                  Expanded(
                    flex: 2,
                    child: Text(
                      Formatters.currency(totPend),
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: totPend > 0
                            ? AppColors.warningAccent
                            : AppColors.cashInGreen,
                      ),
                    ),
                  ),
                  const SizedBox(width: 40),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
