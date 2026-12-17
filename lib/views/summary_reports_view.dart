import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../constants/app_strings.dart';
import '../models/challan_entry.dart';
import '../providers/auth_provider.dart';
import '../providers/challan_provider.dart';
import '../services/export_service.dart';
import '../theme/app_colors.dart';
import '../utils/formatters.dart';
import '../widgets/billing_progress_chart_card.dart';
import '../widgets/common/app_ui.dart';
import '../widgets/export_report_dialog.dart';
import '../widgets/report_pdf_preview_dialog.dart';

class SummaryReportsView extends StatelessWidget {
  const SummaryReportsView({super.key});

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
      ScaffoldMessenger.of(context).showSnackBar(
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
        ScaffoldMessenger.of(context).showSnackBar(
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
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Excel export error: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ChallanProvider>();
    final auth = context.watch<AuthProvider>();
    final challans = provider.challans;
    final isMobile = MediaQuery.of(context).size.width < 768;

    final totalChallan = provider.totalChallanAmount;
    final totalFinal = provider.totalFinalAmount;
    final totalGst = provider.totalGstAmount;
    final totalUnpaid = provider.totalUnpaidAmount;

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

    final metricTiles = [
      AppKpiCard(
        label: AppStrings.colTotalBilled,
        value: Formatters.currency(totalFinal),
        subtitle: 'Gross Challan: ${Formatters.currency(totalChallan)}',
        icon: Icons.account_balance_wallet,
        color: AppColors.primary,
      ),
      AppKpiCard(
        label: AppStrings.totalGstBilledLabel,
        value: Formatters.currency(totalGst),
        subtitle: '${challans.where((c) => c.gstBillNo.isNotEmpty).length} Invoices',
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
      body: SingleChildScrollView(
        padding: EdgeInsets.all(isMobile ? 14 : 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AppSectionHeader(
              title: AppStrings.reportsTitle,
              subtitle: AppStrings.reportsCardSubtitle,
              actions: exportButtons,
            ),
            const SizedBox(height: 20),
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
            BillingProgressChartCard(challans: challans),
          ],
        ),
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
