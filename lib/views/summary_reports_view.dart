import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../constants/app_strings.dart';
import '../models/challan_entry.dart';
import '../providers/auth_provider.dart';
import '../providers/challan_provider.dart';
import '../services/export_service.dart';
import '../services/whatsapp_share_service.dart';
import '../theme/app_colors.dart';
import '../utils/formatters.dart';
import '../utils/owner_conclusion_engine.dart';
import '../widgets/billing_progress_chart_card.dart';
import '../widgets/common/app_ui.dart';
import '../widgets/export_report_dialog.dart';
import '../widgets/report_pdf_preview_dialog.dart';
import '../widgets/app_snack_bar.dart';
import 'pdf_bill_studio_view.dart';

class SummaryReportsView extends StatefulWidget {
  const SummaryReportsView({super.key});

  @override
  State<SummaryReportsView> createState() => _SummaryReportsViewState();
}

class _SummaryReportsViewState extends State<SummaryReportsView> {
  int _activeTab = 0; // 0 = Reports, 1 = PDF Bill Studio

  void _openCustomReportDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (_) => const ExportReportDialog(),
    );
  }

  Future<void> _quickExportPdf(BuildContext context) async {
    final provider = context.read<ChallanProvider>();
    final entries = provider.filteredChallans;
    if (entries.isEmpty) {
      AppSnackBar.showRaw(context, 
        const SnackBar(
          content: Text('No records match the current filter for PDF export.'),
        ),
      );
      return;
    }

    await showDialog<void>(
      context: context,
      builder: (_) => ReportPdfPreviewDialog(
        entries: entries,
        title: provider.companyName,
        filterSummary: provider.activeFilterSummary,
        sortAscending: provider.sortAscending,
      ),
    );
  }

  Future<void> _quickExportExcel(BuildContext context) async {
    final provider = context.read<ChallanProvider>();
    try {
      final path = await ExportService.generateAndSaveExcel(
        entries: provider.filteredChallans,
        filterSummary: provider.activeFilterSummary,
        sortAscending: provider.sortAscending,
      );
      if (context.mounted) {
        AppSnackBar.showRaw(context, 
          SnackBar(
            content: Text('Excel (.xlsx) saved to: $path'),
            backgroundColor: AppColors.primary,
            action: SnackBarAction(
              label: 'Copy Path',
              textColor: AppColors.white,
              onPressed: () => Clipboard.setData(ClipboardData(text: path)),
            ),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        AppSnackBar.showRaw(context, 
          SnackBar(content: Text('Excel export error: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ChallanProvider>();
    final auth = context.read<AuthProvider>();
    final challans = provider.challans;
    final isMobile = MediaQuery.of(context).size.width < 768;

    final totalChallan = provider.totalChallanAmount;
    final totalFinal = provider.totalFinalAmount;
    final totalGst = provider.totalGstAmount;
    final totalUnpaid = provider.totalUnpaidAmount;
    final pnl = provider.computeProfitLoss();
    final conclusion = OwnerConclusionEngine.analyze(
      challans: challans,
      cashbookBalance: provider.cashBookBalance,
      netProfitLoss: pnl.netAmount,
    );

    final cashChallans =
        challans.where((c) => c.paymentOption == PaymentOption.cash).toList();
    final chequeChallans =
        challans.where((c) => c.paymentOption == PaymentOption.cheque).toList();

    final cashPaidAmt = cashChallans.fold(0.0, (s, c) => s + c.paidAmount);
    final cashUnpaidAmt =
        cashChallans.fold(0.0, (s, c) => s + c.remainingAmount);

    final chequeClearedAmt = chequeChallans
        .where((c) => c.chequeDetails?.status == ChequeStatus.cleared)
        .fold(0.0, (s, c) => s + c.finalAmount);
    final chequePendingAmt = chequeChallans
        .where((c) => c.chequeDetails?.status == ChequeStatus.pending)
        .fold(0.0, (s, c) => s + c.finalAmount);

    final exportButtons = auth.canExportReports
        ? [
            AppSecondaryButton(
              icon: Icons.picture_as_pdf,
              label: AppStrings.quickPdf,
              onPressed: () => _quickExportPdf(context),
            ),
            AppSecondaryButton(
              icon: Icons.table_chart,
              iconColor: AppColors.excelDark,
              label: AppStrings.quickExcel,
              onPressed: () => _quickExportExcel(context),
            ),
            AppPrimaryButton(
              icon: Icons.tune,
              label: AppStrings.customReportGenerator,
              onPressed: () => _openCustomReportDialog(context),
            ),
          ]
        : const <Widget>[];

    final paymentReceiveGst = provider.paymentReceiveEntries
        .fold<double>(0.0, (s, e) => s + e.gstFivePctAmount);
    final metricTiles = [
      AppKpiCard(
        label: AppStrings.colTotalBilled,
        value: Formatters.currency(totalFinal),
        subtitle: 'Gross Challan: ${Formatters.currency(totalChallan)}',
        icon: Icons.account_balance_wallet,
        color: AppColors.primary,
      ),
      AppKpiCard(
        label: 'PAYMENT RECEIVE GST',
        value: Formatters.currency(
          paymentReceiveGst > 0 ? paymentReceiveGst : totalGst,
        ),
        subtitle:
            '${provider.paymentReceiveEntries.length} Payments • ${challans.where((c) => c.gstBillNo.isNotEmpty).length} GST Bills',
        icon: Icons.calculate,
        color: AppColors.purpleAccent,
      ),
      AppKpiCard(
        label: AppStrings.pendingUnpaidDuesLabel,
        value: Formatters.currency(totalUnpaid),
        subtitle: '${provider.unpaidWarningCount} Pending Action',
        icon: Icons.warning_amber_rounded,
        color: AppColors.warningText,
      ),
    ];

    final cashCard = AppCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.money, color: AppColors.primary),
              const SizedBox(width: 10),
              const Text(
                AppStrings.cashTransactionsTitle,
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _buildStatRow('Total Cash Challans', '${cashChallans.length} Entries'),
          const Divider(height: 16),
          _buildStatRow(
            'Cash Received & Cleared',
            Formatters.currency(cashPaidAmt),
            valueColor: AppColors.successText,
          ),
          const Divider(height: 16),
          _buildStatRow(
            '⚠️ Cash Pending / Unpaid',
            Formatters.currency(cashUnpaidAmt),
            valueColor: AppColors.warningText,
            isBold: true,
          ),
        ],
      ),
    );

    final chequeCard = AppCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.account_balance, color: AppColors.primary),
              const SizedBox(width: 10),
              const Text(
                AppStrings.chequeTransactionsTitle,
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const SizedBox(height: 16),
          _buildStatRow(
            'Total Cheque Challans',
            '${chequeChallans.length} Entries',
          ),
          const Divider(height: 16),
          _buildStatRow(
            'Cheques Cleared',
            Formatters.currency(chequeClearedAmt),
            valueColor: AppColors.successText,
          ),
          const Divider(height: 16),
          _buildStatRow(
            '⏳ Pending Clearance',
            Formatters.currency(chequePendingAmt),
            valueColor: AppColors.pendingText,
            isBold: true,
          ),
        ],
      ),
    );

    return Scaffold(
      backgroundColor: AppColors.transparent,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(
              isMobile ? 14 : 24,
              isMobile ? 14 : 24,
              isMobile ? 14 : 24,
              12,
            ),
            child: AppSectionHeader(
              title: _activeTab == 0
                  ? AppStrings.reportsTitle
                  : 'PDF Bill Format & Owner Studio',
              subtitle: _activeTab == 0
                  ? AppStrings.reportsCardSubtitle
                  : 'Customize Invoice / Challan PDF layout, logo & owner details',
              actions: [
                SegmentedButton<int>(
                  segments: const [
                    ButtonSegment(
                      value: 0,
                      label: Text('Reports'),
                      icon: Icon(Icons.bar_chart_outlined, size: 16),
                    ),
                    ButtonSegment(
                      value: 1,
                      label: Text('PDF Studio'),
                      icon: Icon(Icons.picture_as_pdf_outlined, size: 16),
                    ),
                  ],
                  selected: {_activeTab},
                  onSelectionChanged: (s) => setState(() => _activeTab = s.first),
                ),
                if (_activeTab == 0) ...exportButtons,
              ],
            ),
          ),
          if (_activeTab == 1)
            const Expanded(child: PdfBillStudioView())
          else
            Expanded(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  isMobile ? 14 : 24,
                  4,
                  isMobile ? 14 : 24,
                  isMobile ? 14 : 24,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (isMobile) ...[
              metricTiles[0],
              const SizedBox(height: 12),
              metricTiles[1],
              const SizedBox(height: 12),
              metricTiles[2],
            ] else
              Row(
                children: [
                  Expanded(child: metricTiles[0]),
                  const SizedBox(width: 14),
                  Expanded(child: metricTiles[1]),
                  const SizedBox(width: 14),
                  Expanded(child: metricTiles[2]),
                ],
              ),
            const SizedBox(height: 20),
            if (isMobile) ...[
              cashCard,
              const SizedBox(height: 16),
              chequeCard,
            ] else
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: cashCard),
                  const SizedBox(width: 20),
                  Expanded(child: chequeCard),
                ],
              ),
            const SizedBox(height: 20),
            _buildOwnerConclusionSection(context, conclusion, isMobile),
            const SizedBox(height: 20),
            BillingProgressChartCard(challans: challans),
          ],
        ),
      ),
            ),
        ],
      ),
    );
  }

  Widget _buildOwnerConclusionSection(
    BuildContext context,
    OwnerConclusionReport report,
    bool isMobile,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final hasSevere = report.overdue60PlusCount > 0;
    final bannerColor =
        hasSevere ? AppColors.warningAccent : AppColors.cashInGreen;

    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.insights_rounded, color: AppColors.primary, size: 20),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Owner Insights & Business Conclusion',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                ),
              ),
              if (report.partyAgingRows.isNotEmpty) ...[
                IconButton(
                  tooltip: 'Export Party Aging PDF',
                  icon: Icon(
                    Icons.picture_as_pdf_outlined,
                    size: 18,
                    color: AppColors.primary,
                  ),
                  constraints: const BoxConstraints(),
                  padding: const EdgeInsets.all(4),
                  onPressed: () {
                    final provider = context.read<ChallanProvider>();
                    final rows = report.partyAgingRows
                        .map(
                          (r) => [
                            r.partyName,
                            'Rs. ${Formatters.currencyPdf(r.bucket0to30)}',
                            'Rs. ${Formatters.currencyPdf(r.bucket31to60)}',
                            'Rs. ${Formatters.currencyPdf(r.bucket61to90 + r.bucket90Plus)}',
                            'Rs. ${Formatters.currencyPdf(r.totalPending)}',
                          ],
                        )
                        .toList();
                    ExportService.shareGenericTablePdf(
                      title: 'PARTY PENDING AGING REPORT',
                      subtitle: '${report.partyAgingRows.length} Parties • Priority Follow-Up',
                      headers: ['Party Name', '0-30 Days', '31-60 Days', '60+ Days', 'Total Pending'],
                      rows: rows,
                      filename: 'OM_Mavtar_Party_Aging_${DateTime.now().millisecondsSinceEpoch}.pdf',
                      companyName: provider.companyName,
                      companyTagline: provider.companyTagline,
                    );
                  },
                ),
                const SizedBox(width: 8),
              ],
              AppStatusBadge(
                label: '${report.collectionPercent.toStringAsFixed(1)}% Collected',
                color: bannerColor,
                backgroundColor: bannerColor.withValues(alpha: 0.12),
                borderColor: bannerColor.withValues(alpha: 0.35),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: bannerColor.withValues(alpha: isDark ? 0.16 : 0.08),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: bannerColor.withValues(alpha: 0.35)),
            ),
            child: Text(
              report.executiveHeadline,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: bannerColor,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 12,
            runSpacing: 8,
            children: [
              AppStatusBadge(
                label: 'Cashbook In-Hand: ${Formatters.currency(report.cashbookBalance)}',
                color: AppColors.cashInGreen,
              ),
              AppStatusBadge(
                label: 'P&L Net: ${Formatters.currency(report.netProfitLoss)}',
                color: report.netProfitLoss >= 0
                    ? AppColors.cashInGreen
                    : AppColors.warningAccent,
              ),
              AppStatusBadge(
                label:
                    'GST (${report.gstChallanCount}): ${Formatters.currency(report.gstTotalAmount)}',
                color: AppColors.purpleAccent,
              ),
              AppStatusBadge(
                label:
                    'Non-GST (${report.nonGstChallanCount}): ${Formatters.currency(report.nonGstTotalAmount)}',
                color: AppColors.primary,
              ),
              for (final entry in report.gstPrefixTotals.entries)
                AppStatusBadge(
                  label: '${entry.key}: ${Formatters.currency(entry.value)}',
                  color: AppColors.primary,
                ),
            ],
          ),
          if (report.partyAgingRows.isNotEmpty) ...[
            const SizedBox(height: 14),
            const Text(
              'Party Pending Aging Buckets (Priority Follow-Up)',
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            ...report.partyAgingRows.take(6).map(
                  (row) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(
                      children: [
                        Expanded(
                          flex: 3,
                          child: Text(
                            row.partyName,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Text(
                            '0-30d: ${Formatters.currency(row.bucket0to30)}',
                            textAlign: TextAlign.right,
                            style: const TextStyle(fontSize: 11),
                          ),
                        ),
                        if (!isMobile) ...[
                          Expanded(
                            child: Text(
                              '31-60d: ${Formatters.currency(row.bucket31to60)}',
                              textAlign: TextAlign.right,
                              style: const TextStyle(fontSize: 11),
                            ),
                          ),
                          Expanded(
                            child: Text(
                              '60+d: ${Formatters.currency(row.bucket61to90 + row.bucket90Plus)}',
                              textAlign: TextAlign.right,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: (row.bucket61to90 + row.bucket90Plus) > 0
                                    ? AppColors.warningAccent
                                    : null,
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(width: 6),
                        IconButton(
                          tooltip: 'Send WhatsApp / Telegram Reminder',
                          icon: const Icon(
                            Icons.chat_outlined,
                            size: 16,
                            color: AppColors.cashInGreen,
                          ),
                          constraints: const BoxConstraints(),
                          padding: const EdgeInsets.all(4),
                          onPressed: () {
                            final provider = context.read<ChallanProvider>();
                            final party = provider.parties
                                .where((p) =>
                                    p.name.toLowerCase() ==
                                    row.partyName.toLowerCase())
                                .firstOrNull;
                            final overdue60 =
                                row.bucket61to90 + row.bucket90Plus;
                            final dateStr = Formatters.date(DateTime.now());
                            final amtStr = Formatters.currency(row.totalPending);
                            final msgEn = StringBuffer()
                              ..writeln('*${provider.companyName}*')
                              ..writeln('Date: $dateStr')
                              ..writeln('Namaste *${row.partyName}*,')
                              ..writeln(
                                'Gentle payment reminder: Total Pending Amount is *$amtStr*.',
                              );
                            if (overdue60 > 0) {
                              msgEn.writeln(
                                'Overdue (>60 Days): *${Formatters.currency(overdue60)}*.',
                              );
                            }
                            msgEn.writeln(
                                'Kindly arrange payment at the earliest. Thank you!');

                            final msgHi = StringBuffer()
                              ..writeln('*${provider.companyName}*')
                              ..writeln('दिनांक: $dateStr')
                              ..writeln('नमस्ते *${row.partyName}* जी,')
                              ..writeln(
                                'भुगतान अनुस्मारक: आपकी कुल बकाया राशि *$amtStr* है।',
                              );
                            if (overdue60 > 0) {
                              msgHi.writeln(
                                'अतिदेय (>60 दिन): *${Formatters.currency(overdue60)}*।',
                              );
                            }
                            msgHi.writeln(
                                'कृपया शीघ्र भुगतान करने की कृपा करें। धन्यवाद!');

                            final msgGu = StringBuffer()
                              ..writeln('*${provider.companyName}*')
                              ..writeln('તારીખ: $dateStr')
                              ..writeln('નમસ્તે *${row.partyName}* જી,')
                              ..writeln(
                                'ચુકવણી રિમાઇન્ડર: તમારી કુલ બાકી રકમ *$amtStr* છે.',
                              );
                            if (overdue60 > 0) {
                              msgGu.writeln(
                                'ઓવરડ્યુ (>60 દિવસ): *${Formatters.currency(overdue60)}*.',
                              );
                            }
                            msgGu.writeln(
                                'કૃપા કરીને વહેલી તકે ચુકવણી કરવા વિનંતી. આભાર!');

                            WhatsAppShareService.launchWhatsAppText(
                              context,
                              msgEn.toString(),
                              hindiText: msgHi.toString(),
                              gujaratiText: msgGu.toString(),
                              senderPhone: provider.companyPhone,
                              receiverPhone: party?.phone,
                              date: DateTime.now(),
                              amount: row.totalPending,
                              successMessage:
                                  'Reminder ready & copied for ${row.partyName}.',
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ),
          ],
          if (report.topDesigns.isNotEmpty) ...[
            const SizedBox(height: 12),
            const Text(
              'Top Designs (By Revenue)',
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: report.topDesigns
                  .map(
                    (d) => AppStatusBadge(
                      label:
                          'D#${d.designNo} • ${d.challanCount}x • ${Formatters.currency(d.totalRevenue)}',
                      color: AppColors.primary,
                    ),
                  )
                  .toList(),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildStatRow(
    String label,
    String value, {
    Color? valueColor,
    bool isBold = false,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(fontSize: 13, color: AppColors.grey)),
        Text(
          value,
          style: TextStyle(
            fontSize: 14,
            fontWeight: isBold ? FontWeight.bold : FontWeight.w600,
            color: valueColor,
          ),
        ),
      ],
    );
  }
}
