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

}
