import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../constants/app_strings.dart';
import '../models/challan_entry.dart';
import '../models/party.dart';
import '../providers/auth_provider.dart';
import '../providers/challan_provider.dart';
import '../theme/app_colors.dart';
import '../utils/formatters.dart';
import 'add_edit_challan_dialog.dart';
import 'branding_dialogs.dart';
import 'challan/challan_status_badge.dart';
import 'common/app_ui.dart';
import 'invoice_preview_dialog.dart';
import 'password_confirmation_dialog.dart';

/// Full-screen Formal Commercial Bill / Delivery Challan Detail View.
/// Matches the active app theme (Dark/Light) and spans full screen width.
class ViewChallanDialog extends StatelessWidget {
  final ChallanEntry entry;

  const ViewChallanDialog({super.key, required this.entry});

  Future<void> _showDeleteConfirm(BuildContext context) async {
    final confirmed = await promptPasswordConfirmation(
      context,
      title: 'Confirm Delete Challan',
      message:
          'Enter your password to confirm permanently deleting Challan #${entry.challanNo} for ${entry.partyName}.',
      actionLabel: 'Delete Challan',
      icon: Icons.delete_forever,
      iconColor: AppColors.warningText,
    );

    if (!confirmed || !context.mounted) return;

    context.read<ChallanProvider>().deleteChallan(entry.id);
    Navigator.of(context).pop();
  }

  void _openEdit(BuildContext context) {
    final nav = Navigator.of(context);
    final rootContext = nav.context;
    nav.pop();
    showDialog(
      context: rootContext,
      barrierDismissible: false,
      builder: (_) => AddEditChallanDialog(entryToEdit: entry),
    );
  }

  Party? _resolveParty(ChallanProvider provider) {
    try {
      return provider.parties.firstWhere(
        (p) =>
            p.id == entry.partyId ||
            p.name.trim().toUpperCase() == entry.partyName.trim().toUpperCase(),
      );
    } catch (_) {
      return null;
    }
  }

  void _openInvoiceDialog(BuildContext context) {
    final provider = context.read<ChallanProvider>();
    showDialog(
      context: context,
      builder: (_) => InvoicePreviewDialog(
        entry: entry,
        party: _resolveParty(provider),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ChallanProvider>();
    final auth = context.watch<AuthProvider>();
    final party = _resolveParty(provider);
    final challanLogs =
        provider.auditLogs.where((l) => l.entityId == entry.id).toList();
    final hasWarning = entry.hasWarning;
    final isCash = entry.paymentOption == PaymentOption.cash;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final screenWidth = MediaQuery.of(context).size.width;
    final isMobile = screenWidth < 768;

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): () =>
            Navigator.of(context).pop(),
      },
      child: Dialog.fullscreen(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        child: Scaffold(
          appBar: AppBar(
            leading: IconButton(
              icon: const Icon(Icons.arrow_back),
              onPressed: () => Navigator.of(context).pop(),
            ),
            title: Row(
              children: [
                Text(
                  'Challan #${entry.challanNo}',
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  'Dated: ${Formatters.date(entry.date)}',
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.mutedBodyText(context),
                  ),
                ),
              ],
            ),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 16),
                child: Center(child: ChallanStatusBadge(item: entry)),
              ),
            ],
          ),
          body: SingleChildScrollView(
            padding: EdgeInsets.all(isMobile ? 10 : 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildStatusBanner(context, isCash, hasWarning),
                const SizedBox(height: 12),
                _buildFormalBillSheet(
                  context: context,
                  provider: provider,
                  party: party,
                  isCash: isCash,
                  isDark: isDark,
                  isMobile: isMobile,
                ),
                if (auth.canViewAuditLogs && challanLogs.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  _buildModificationHistory(context, challanLogs),
                ],
              ],
            ),
          ),
          bottomNavigationBar: _buildBottomActionBar(context, auth, isMobile),
        ),
      ),
    );
  }

  Widget _buildStatusBanner(
    BuildContext context,
    bool isCash,
    bool hasWarning,
  ) {
    final Color color;
    final Color bg;
    final Color border;
    final IconData icon;
    final String text;

    if (entry.isPartiallyPaid) {
      color = AppColors.pendingText;
      bg = AppColors.pendingBgLight;
      border = AppColors.pendingBorderSoft;
      icon = Icons.pie_chart;
      text =
          'Partial Payment: Paid ${Formatters.currency(entry.paidAmount)} • Due ${Formatters.currency(entry.remainingAmount)}';
    } else if (hasWarning) {
      color = AppColors.warningText;
      bg = AppColors.warningBgLight;
      border = AppColors.warningBorder;
      icon = Icons.warning_amber_rounded;
      text = 'Cash Payment: Pending / Due';
    } else if (isCash && entry.isCashPaid) {
      color = AppColors.successText;
      bg = AppColors.successBgLight;
      border = AppColors.successBorder;
      icon = Icons.check_circle_outline;
      text = 'Cash Payment: Fully Paid';
    } else {
      color = AppColors.pendingText;
      bg = AppColors.pendingBgLight;
      border = AppColors.pendingBorder;
      icon = Icons.schedule;
      text = 'Cheque Payment: ${entry.chequeDetails?.status.label ?? "Pending"}';
    }

    return AppAlertBanner(
      icon: icon,
      title: text,
      color: color,
      backgroundColor: bg,
      borderColor: border,
    );
  }

  Widget _buildFormalBillSheet({
    required BuildContext context,
    required ChallanProvider provider,
    required Party? party,
    required bool isCash,
    required bool isDark,
    required bool isMobile,
  }) {
    final companyName = provider.companyName.isNotEmpty
        ? provider.companyName
        : AppStrings.defaultCompanyNameUpper;

    final borderCol = AppColors.dividerLine(context, alpha: isDark ? 0.25 : 0.35);
    final softBorderCol =
        AppColors.dividerLine(context, alpha: isDark ? 0.14 : 0.2);
    final headerBg = AppColors.tableHeaderBg(isDark);
    final ink = isDark ? AppColors.white : const Color(0xFF0F172A);
    final mutedInk = AppColors.mutedBodyText(context) ?? AppColors.grey;

    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: borderCol, width: 1.4),
      ),
      clipBehavior: Clip.antiAlias,
      child: DefaultTextStyle(
        style: TextStyle(color: ink, fontSize: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 1. TOP TITLE BAR
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: isDark ? 0.22 : 0.12),
                border: Border(bottom: BorderSide(color: borderCol, width: 1.2)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    entry.gstBillNo.isNotEmpty
                        ? 'DELIVERY CHALLAN / TAX BILL'
                        : 'DELIVERY CHALLAN / COMMERCIAL BILL',
                    style: TextStyle(
                      color: AppColors.primary,
                      fontSize: 12.5,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.0,
                    ),
                  ),
                  Text(
                    'ORIGINAL FOR RECIPIENT',
                    style: TextStyle(
                      color: mutedInk,
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.7,
                    ),
                  ),
                ],
              ),
            ),

            // 2. FIRM LETTERHEAD + CHALLAN METADATA BOX
            _buildBillHeaderSection(
              provider: provider,
              companyName: companyName,
              isMobile: isMobile,
              borderCol: borderCol,
              softBorderCol: softBorderCol,
              headerBg: headerBg,
              ink: ink,
              mutedInk: mutedInk,
            ),

            // 3. BILLED TO (PARTY) + PAYMENT METADATA (2-COLUMN GRID)
            _buildPartyAndPaymentGrid(
              party: party,
              isCash: isCash,
              isMobile: isMobile,
              borderCol: borderCol,
              softBorderCol: softBorderCol,
              ink: ink,
              mutedInk: mutedInk,
            ),

            // 4. ITEMIZED PARTICULARS TABLE WITH GRID BORDERS
            _buildItemizedBillTable(
              borderCol: borderCol,
              softBorderCol: softBorderCol,
              headerBg: headerBg,
              ink: ink,
              mutedInk: mutedInk,
            ),

            // 5. AMOUNT IN WORDS + TOTALS BREAKDOWN
            _buildWordsAndTotalsSplit(
              isCash: isCash,
              isMobile: isMobile,
              borderCol: borderCol,
              softBorderCol: softBorderCol,
              headerBg: headerBg,
              ink: ink,
              mutedInk: mutedInk,
            ),

            // 6. SIGNATURE & DECLARATION FOOTER
            _buildSignatureFooter(
              companyName: companyName,
              isMobile: isMobile,
              borderCol: borderCol,
              mutedInk: mutedInk,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBillHeaderSection({
    required ChallanProvider provider,
    required String companyName,
    required bool isMobile,
    required Color borderCol,
    required Color softBorderCol,
    required Color headerBg,
    required Color ink,
    required Color mutedInk,
  }) {
    final firmBlock = Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        const AppLogoWidget(size: 50, borderRadius: 8, showEditBadge: false),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                companyName,
                style: TextStyle(
                  fontSize: 16.5,
                  fontWeight: FontWeight.w900,
                  color: AppColors.primary,
                  letterSpacing: 0.3,
                ),
              ),
              if (provider.companyTagline.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 1),
                  child: Text(
                    provider.companyTagline,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: mutedInk,
                    ),
                  ),
                ),
              if (provider.companyAddress.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(
                    provider.companyAddress,
                    style: TextStyle(fontSize: 11, color: ink),
                  ),
                ),
              if (provider.companyGstin.isNotEmpty ||
                  provider.companyPhone.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Wrap(
                    spacing: 14,
                    children: [
                      if (provider.companyGstin.isNotEmpty)
                        Text(
                          'GSTIN: ${provider.companyGstin}',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: ink,
                          ),
                        ),
                      if (provider.companyPhone.isNotEmpty)
                        Text(
                          'Ph: ${provider.companyPhone}',
                          style: TextStyle(fontSize: 11, color: ink),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ],
    );

    final metaBox = Container(
      width: isMobile ? double.infinity : 290,
      decoration: BoxDecoration(
        color: headerBg,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: softBorderCol),
      ),
      child: Column(
        children: [
          _metaGridRow(
            'Challan No.',
            '#${entry.challanNo}',
            boldValue: true,
            softBorderCol: softBorderCol,
            ink: ink,
            mutedInk: mutedInk,
          ),
          _metaGridRow(
            'Challan Date',
            Formatters.date(entry.date),
            softBorderCol: softBorderCol,
            ink: ink,
            mutedInk: mutedInk,
          ),
          if (entry.gstBillNo.isNotEmpty)
            _metaGridRow(
              'GST Bill No.',
              entry.gstBillNo,
              boldValue: true,
              softBorderCol: softBorderCol,
              ink: ink,
              mutedInk: mutedInk,
            ),
          _metaGridRow(
            'Payment Mode',
            entry.paymentOption.label,
            softBorderCol: softBorderCol,
            ink: ink,
            mutedInk: mutedInk,
          ),
          if (entry.paymentDueDate != null)
            _metaGridRow(
              'Due Date',
              Formatters.date(entry.paymentDueDate!),
              valueColor: entry.isPaymentOverdue
                  ? AppColors.warningText
                  : AppColors.primary,
              boldValue: true,
              isLast: true,
              softBorderCol: softBorderCol,
              ink: ink,
              mutedInk: mutedInk,
            )
          else
            _metaGridRow(
              'Created',
              Formatters.date(entry.createdAt),
              isLast: true,
              softBorderCol: softBorderCol,
              ink: ink,
              mutedInk: mutedInk,
            ),
        ],
      ),
    );

    return Container(
      padding: EdgeInsets.all(isMobile ? 10 : 14),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: borderCol, width: 1.2)),
      ),
      child: isMobile
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                firmBlock,
                const SizedBox(height: 10),
                metaBox,
              ],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: firmBlock),
                const SizedBox(width: 16),
                metaBox,
              ],
            ),
    );
  }

  Widget _metaGridRow(
    String label,
    String value, {
    required Color softBorderCol,
    required Color ink,
    required Color mutedInk,
    bool boldValue = false,
    Color? valueColor,
    bool isLast = false,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        border: isLast ? null : Border(bottom: BorderSide(color: softBorderCol)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: mutedInk,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: boldValue ? FontWeight.bold : FontWeight.w600,
                color: valueColor ?? ink,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPartyAndPaymentGrid({
    required Party? party,
    required bool isCash,
    required bool isMobile,
    required Color borderCol,
    required Color softBorderCol,
    required Color ink,
    required Color mutedInk,
  }) {
    final partyBox = Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'BILLED TO (PARTY DETAILS)',
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.7,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            'M/s ${entry.partyName}',
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.bold,
              color: ink,
            ),
          ),
          if (party != null && party.address.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              'Address: ${party.address}',
              style: TextStyle(fontSize: 11, color: ink),
            ),
          ],
          if (party != null && party.phone.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              'Phone: ${party.phone}',
              style: TextStyle(fontSize: 11, color: ink),
            ),
          ],
          const SizedBox(height: 2),
          Text(
            'GSTIN: ${party != null && party.gstNumber.isNotEmpty ? party.gstNumber : "Unregistered / N/A"}',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: mutedInk,
            ),
          ),
        ],
      ),
    );

    final statusLabel = entry.isPartiallyPaid
        ? 'PARTIALLY PAID'
        : (entry.isFullyPaid ? 'PAID' : 'UNPAID / DUE');
    final statusColor = entry.isFullyPaid
        ? AppColors.successText
        : (entry.isPartiallyPaid
            ? AppColors.pendingText
            : AppColors.warningText);

    final paymentBox = Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'DISPATCH & PAYMENT DETAILS',
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.7,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(height: 5),
          _billKvLine(
            'Payment Status',
            statusLabel,
            ink: ink,
            mutedInk: mutedInk,
            valueColor: statusColor,
          ),
          if (entry.paymentDueDate != null)
            _billKvLine(
              'Due Countdown',
              entry.paymentDueCountdownText,
              ink: ink,
              mutedInk: mutedInk,
              valueColor: entry.isPaymentOverdue
                  ? AppColors.warningText
                  : AppColors.primary,
            ),
          if (!isCash && entry.chequeDetails != null) ...[
            _billKvLine(
              'Cheque No.',
              entry.chequeDetails!.chequeNo,
              ink: ink,
              mutedInk: mutedInk,
            ),
            _billKvLine(
              'Bank Name',
              entry.chequeDetails!.bankName,
              ink: ink,
              mutedInk: mutedInk,
            ),
            _billKvLine(
              'Cheque Date',
              Formatters.date(entry.chequeDetails!.chequeDate),
              ink: ink,
              mutedInk: mutedInk,
            ),
            _billKvLine(
              'Cheque Status',
              entry.chequeDetails!.status.label,
              ink: ink,
              mutedInk: mutedInk,
            ),
          ],
          _billKvLine(
            'Prepared By',
            '@${entry.createdBy}',
            ink: ink,
            mutedInk: mutedInk,
          ),
          if (entry.notes.isNotEmpty)
            _billKvLine(
              'Remarks',
              entry.notes,
              ink: ink,
              mutedInk: mutedInk,
            ),
        ],
      ),
    );

    return Container(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: borderCol, width: 1.2)),
      ),
      child: isMobile
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                partyBox,
                Divider(height: 1, color: softBorderCol),
                paymentBox,
              ],
            )
          : IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: partyBox),
                  VerticalDivider(width: 1, color: borderCol),
                  Expanded(child: paymentBox),
                ],
              ),
            ),
    );
  }

  Widget _billKvLine(
    String label,
    String value, {
    required Color ink,
    required Color mutedInk,
    Color? valueColor,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 105,
            child: Text(
              '$label:',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: mutedInk,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: valueColor ?? ink,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildItemizedBillTable({
    required Color borderCol,
    required Color softBorderCol,
    required Color headerBg,
    required Color ink,
    required Color mutedInk,
  }) {
    final qtyDisplay = entry.qty > 0
        ? (entry.qty % 1 == 0
            ? entry.qty.toStringAsFixed(0)
            : entry.qty.toStringAsFixed(2))
        : '-';
    final rateDisplay =
        entry.rate > 0 ? Formatters.currency(entry.rate) : '-';
    final descDisplay = entry.description.isNotEmpty ? entry.description : '-';
    final designDisplay = entry.designNo.isNotEmpty ? entry.designNo : '-';
    final discDisplay = entry.discountAmount > 0
        ? '-${Formatters.currency(entry.discountAmount)}'
        : '-';
    final gstDisplay =
        entry.gstAmount > 0 ? Formatters.currency(entry.gstAmount) : '-';

    return Container(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: borderCol, width: 1.2)),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final tableWidth =
              constraints.maxWidth >= 900 ? constraints.maxWidth : 900.0;
          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SizedBox(
              width: tableWidth,
              child: Table(
                border: TableBorder(
                  horizontalInside: BorderSide(color: softBorderCol, width: 1),
                  verticalInside: BorderSide(color: softBorderCol, width: 1),
                ),
                columnWidths: const {
                  0: FixedColumnWidth(44), // Sr
                  1: FixedColumnWidth(100), // Design
                  2: FlexColumnWidth(3), // Description / Size
                  3: FixedColumnWidth(70), // Qty
                  4: FixedColumnWidth(100), // Rate
                  5: FixedColumnWidth(116), // Challan Amt
                  6: FixedColumnWidth(100), // Discount
                  7: FixedColumnWidth(100), // GST
                  8: FixedColumnWidth(120), // Final Amt
                },
                children: [
                  TableRow(
                    decoration: BoxDecoration(color: headerBg),
                    children: [
                      _BillTh('SR.', align: TextAlign.center, color: AppColors.primary),
                      _BillTh('DESIGN NO.', color: AppColors.primary),
                      _BillTh('DESCRIPTION / SIZE', color: AppColors.primary),
                      _BillTh('QTY', align: TextAlign.right, color: AppColors.primary),
                      _BillTh('RATE', align: TextAlign.right, color: AppColors.primary),
                      _BillTh('AMOUNT', align: TextAlign.right, color: AppColors.primary),
                      _BillTh('DISC.', align: TextAlign.right, color: AppColors.primary),
                      _BillTh('GST', align: TextAlign.right, color: AppColors.primary),
                      _BillTh('NET TOTAL', align: TextAlign.right, color: AppColors.primary),
                    ],
                  ),
                  TableRow(
                    children: [
                      _BillTd('1', align: TextAlign.center, color: ink),
                      _BillTd(designDisplay, bold: true, color: AppColors.infoBlue),
                      _BillTd(descDisplay, bold: true, color: ink),
                      _BillTd(qtyDisplay, align: TextAlign.right, color: ink),
                      _BillTd(
                        rateDisplay,
                        align: TextAlign.right,
                        color: ink,
                      ),
                      _BillTd(
                        Formatters.currency(entry.challanAmount),
                        align: TextAlign.right,
                        color: ink,
                      ),
                      _BillTd(
                        discDisplay,
                        align: TextAlign.right,
                        color: entry.discountAmount > 0
                            ? AppColors.amberAccent
                            : mutedInk,
                      ),
                      _BillTd(
                        gstDisplay,
                        align: TextAlign.right,
                        color: entry.gstAmount > 0 ? AppColors.primary : mutedInk,
                      ),
                      _BillTd(
                        Formatters.currency(entry.finalAmount),
                        align: TextAlign.right,
                        bold: true,
                        color: AppColors.primary,
                      ),
                    ],
                  ),
                  TableRow(
                    decoration: BoxDecoration(color: headerBg),
                    children: [
                      _BillTd('', align: TextAlign.center, color: ink),
                      _BillTd('', color: ink),
                      _BillTd('TOTAL', bold: true, align: TextAlign.right, color: ink),
                      _BillTd(qtyDisplay, align: TextAlign.right, bold: true, color: ink),
                      _BillTd('', color: ink),
                      _BillTd(
                        Formatters.currency(entry.challanAmount),
                        align: TextAlign.right,
                        bold: true,
                        color: ink,
                      ),
                      _BillTd(discDisplay, align: TextAlign.right, bold: true, color: ink),
                      _BillTd(gstDisplay, align: TextAlign.right, bold: true, color: ink),
                      _BillTd(
                        Formatters.currency(entry.finalAmount),
                        align: TextAlign.right,
                        bold: true,
                        color: AppColors.primary,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildWordsAndTotalsSplit({
    required bool isCash,
    required bool isMobile,
    required Color borderCol,
    required Color softBorderCol,
    required Color headerBg,
    required Color ink,
    required Color mutedInk,
  }) {
    final taxableValue =
        (entry.challanAmount - entry.discountAmount).clamp(0.0, double.infinity);

    final wordsBlock = Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'AMOUNT CHARGEABLE (IN WORDS)',
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.7,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            _amountInWords(entry.finalAmount),
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: ink,
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'TERMS & DECLARATION',
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.7,
              color: mutedInk,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            '1. Goods once sold will not be taken back or exchanged.\n'
            '2. Please verify quantity & description at delivery.\n'
            '3. Commercial Challan / Bill for business accounting only.',
            style: TextStyle(fontSize: 10.5, color: mutedInk, height: 1.35),
          ),
        ],
      ),
    );

    final totalsBlock = Column(
      children: [
        _totalGridRow(
          'Gross Challan Amount',
          Formatters.currency(entry.challanAmount),
          softBorderCol: softBorderCol,
          ink: ink,
          mutedInk: mutedInk,
        ),
        if (entry.discountAmount > 0)
          _totalGridRow(
            entry.discountPercent > 0
                ? 'Less: Discount (${entry.discountPercent.toStringAsFixed(entry.discountPercent % 1 == 0 ? 0 : 2)}%)'
                : 'Less: Discount',
            '-${Formatters.currency(entry.discountAmount)}',
            softBorderCol: softBorderCol,
            ink: ink,
            mutedInk: mutedInk,
            valueColor: AppColors.amberAccent,
          ),
        if (entry.discountAmount > 0 && entry.gstAmount > 0)
          _totalGridRow(
            'Taxable Value',
            Formatters.currency(taxableValue),
            softBorderCol: softBorderCol,
            ink: ink,
            mutedInk: mutedInk,
          ),
        if (entry.gstAmount > 0)
          _totalGridRow(
            entry.gstBillNo.isNotEmpty
                ? 'Add: GST (${entry.gstBillNo})'
                : 'Add: GST',
            '+${Formatters.currency(entry.gstAmount)}',
            softBorderCol: softBorderCol,
            ink: ink,
            mutedInk: mutedInk,
            valueColor: AppColors.primary,
          ),
        _totalGridRow(
          'GRAND TOTAL',
          Formatters.currency(entry.finalAmount),
          bold: true,
          highlightBg: headerBg,
          softBorderCol: softBorderCol,
          ink: ink,
          mutedInk: mutedInk,
          valueColor: AppColors.primary,
          fontSize: 13.5,
        ),
        if (isCash) ...[
          _totalGridRow(
            'Cash Received / Paid',
            Formatters.currency(entry.paidAmount),
            bold: true,
            softBorderCol: softBorderCol,
            ink: ink,
            mutedInk: mutedInk,
            valueColor: entry.isFullyPaid
                ? AppColors.successText
                : AppColors.pendingText,
          ),
          _totalGridRow(
            'Balance Due',
            Formatters.currency(entry.remainingAmount),
            bold: true,
            isLast: true,
            softBorderCol: softBorderCol,
            ink: ink,
            mutedInk: mutedInk,
            valueColor: entry.remainingAmount > 0
                ? AppColors.warningText
                : AppColors.successText,
          ),
        ] else if (entry.chequeDetails != null)
          _totalGridRow(
            'Cheque (${entry.chequeDetails!.status.label})',
            Formatters.currency(entry.chequeDetails!.chequeAmount),
            bold: true,
            isLast: true,
            softBorderCol: softBorderCol,
            ink: ink,
            mutedInk: mutedInk,
          ),
      ],
    );

    return Container(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: borderCol, width: 1.2)),
      ),
      child: isMobile
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                wordsBlock,
                Divider(height: 1, color: softBorderCol),
                totalsBlock,
              ],
            )
          : IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(flex: 6, child: wordsBlock),
                  VerticalDivider(width: 1, color: borderCol),
                  Expanded(flex: 5, child: totalsBlock),
                ],
              ),
            ),
    );
  }

  Widget _totalGridRow(
    String label,
    String value, {
    required Color softBorderCol,
    required Color ink,
    required Color mutedInk,
    bool bold = false,
    bool isLast = false,
    Color? highlightBg,
    Color? valueColor,
    double fontSize = 11.5,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: highlightBg,
        border: isLast ? null : Border(bottom: BorderSide(color: softBorderCol)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: fontSize - 0.5,
              fontWeight: bold ? FontWeight.bold : FontWeight.w500,
              color: bold ? ink : mutedInk,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: fontSize,
              fontWeight: bold ? FontWeight.bold : FontWeight.w600,
              color: valueColor ?? ink,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSignatureFooter({
    required String companyName,
    required bool isMobile,
    required Color borderCol,
    required Color mutedInk,
  }) {
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: isMobile ? 12 : 16,
        vertical: 12,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 20),
              SizedBox(
                width: 150,
                child: Divider(height: 1, color: borderCol),
              ),
              const SizedBox(height: 4),
              Text(
                "Receiver's Signature",
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  color: mutedInk,
                ),
              ),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                'For $companyName',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: 160,
                child: Divider(height: 1, color: borderCol),
              ),
              const SizedBox(height: 4),
              Text(
                'Authorised Signatory',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  color: mutedInk,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildModificationHistory(BuildContext context, List challanLogs) {
    return AppCard(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.history, size: 15, color: AppColors.primary),
              const SizedBox(width: 8),
              Text(
                'Modification History (${challanLogs.length})',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.bold,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ...challanLogs.take(5).map(
                (l) => Padding(
                  padding: const EdgeInsets.only(bottom: 3),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        Formatters.dateTime(l.timestamp),
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.grey,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          '${l.description} by @${l.performedBy} [${l.userRole}]',
                          style: const TextStyle(fontSize: 11.5),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
        ],
      ),
    );
  }

  Widget _buildBottomActionBar(
    BuildContext context,
    AuthProvider auth,
    bool isMobile,
  ) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: isMobile ? 12 : 20,
        vertical: 10,
      ),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        border: Border(
          top: BorderSide(color: AppColors.dividerLine(context, alpha: 0.18)),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 10,
          runSpacing: 8,
          children: [
            if (auth.canDelete)
              AppDangerButton(
                icon: Icons.delete_outline,
                label: AppStrings.delete,
                onPressed: () => _showDeleteConfirm(context),
              )
            else
              const SizedBox.shrink(),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (auth.canPrintInvoice)
                  AppSecondaryButton(
                    icon: Icons.receipt_long,
                    label: isMobile
                        ? 'Invoice'
                        : AppStrings.printInvoice,
                    foregroundColor: AppColors.primary,
                    borderColor: AppColors.primary,
                    onPressed: () => _openInvoiceDialog(context),
                  ),
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text(AppStrings.close),
                ),
                if (auth.canEditChallan)
                  AppPrimaryButton(
                    icon: Icons.edit,
                    label: AppStrings.editEntry,
                    onPressed: () => _openEdit(context),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  static String _amountInWords(double amount) {
    final rounded = amount.round();
    if (rounded <= 0) return 'Rupees Zero Only';
    return 'Rupees ${_numberToIndianWords(rounded)} Only';
  }

  static String _numberToIndianWords(int n) {
    if (n == 0) return 'Zero';
    const ones = [
      '',
      'One',
      'Two',
      'Three',
      'Four',
      'Five',
      'Six',
      'Seven',
      'Eight',
      'Nine',
      'Ten',
      'Eleven',
      'Twelve',
      'Thirteen',
      'Fourteen',
      'Fifteen',
      'Sixteen',
      'Seventeen',
      'Eighteen',
      'Nineteen',
    ];
    const tens = [
      '',
      '',
      'Twenty',
      'Thirty',
      'Forty',
      'Fifty',
      'Sixty',
      'Seventy',
      'Eighty',
      'Ninety',
    ];

    String twoDigits(int num) {
      if (num < 20) return ones[num];
      final t = tens[num ~/ 10];
      final o = ones[num % 10];
      return o.isEmpty ? t : '$t $o';
    }

    String threeDigits(int num) {
      final h = num ~/ 100;
      final rem = num % 100;
      if (h == 0) return twoDigits(rem);
      if (rem == 0) return '${ones[h]} Hundred';
      return '${ones[h]} Hundred ${twoDigits(rem)}';
    }

    final parts = <String>[];
    final crore = n ~/ 10000000;
    final lakh = (n ~/ 100000) % 100;
    final thousand = (n ~/ 1000) % 100;
    final rest = n % 1000;

    if (crore > 0) parts.add('${twoDigits(crore)} Crore');
    if (lakh > 0) parts.add('${twoDigits(lakh)} Lakh');
    if (thousand > 0) parts.add('${twoDigits(thousand)} Thousand');
    if (rest > 0) parts.add(threeDigits(rest));

    return parts.join(' ');
  }
}

class _BillTh extends StatelessWidget {
  final String text;
  final TextAlign align;
  final Color color;

  const _BillTh(this.text, {this.align = TextAlign.left, required this.color});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
      child: Text(
        text,
        textAlign: align,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.bold,
          letterSpacing: 0.4,
          color: color,
        ),
      ),
    );
  }
}

class _BillTd extends StatelessWidget {
  final String text;
  final TextAlign align;
  final bool bold;
  final Color color;

  const _BillTd(
    this.text, {
    this.align = TextAlign.left,
    this.bold = false,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      child: Text(
        text,
        textAlign: align,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: bold ? FontWeight.bold : FontWeight.w500,
          color: color,
        ),
      ),
    );
  }
}
