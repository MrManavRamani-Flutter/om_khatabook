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

/// Instant-Scan, Data-Driven Bill / Challan View.
/// Shows a 3-card hero summary (Party, Amount, Payment/Due) and a dynamic
/// particulars table that only renders columns with actual entered data.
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
    final isCash = entry.paymentOption == PaymentOption.cash;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final screenWidth = MediaQuery.of(context).size.width;
    final isMobile = screenWidth < 820;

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
                  '•  ${Formatters.date(entry.date)}',
                  style: TextStyle(
                    fontSize: 12.5,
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
                // 1. INSTANT-SCAN 3-CARD HERO SUMMARY
                _buildHeroSummaryStrip(
                  context: context,
                  party: party,
                  isCash: isCash,
                  isDark: isDark,
                  isMobile: isMobile,
                ),
                const SizedBox(height: 12),

                // 2. DATA-DRIVEN PARTICULARS TABLE (ONLY ENTERED COLUMNS)
                _buildDynamicParticularsCard(
                  context: context,
                  isDark: isDark,
                  isCash: isCash,
                ),
                const SizedBox(height: 12),

                // 3. COMPACT FIRM, CHEQUE & AUDIT STRIP
                _buildMetadataStrip(
                  context: context,
                  provider: provider,
                  isCash: isCash,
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

  Widget _buildHeroSummaryStrip({
    required BuildContext context,
    required Party? party,
    required bool isCash,
    required bool isDark,
    required bool isMobile,
  }) {
    final partyCard = AppCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.business_rounded, size: 15, color: AppColors.primary),
              const SizedBox(width: 6),
              Text(
                'PARTY / BILLED TO',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.6,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'M/s ${entry.partyName}',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 12,
            runSpacing: 2,
            children: [
              Text(
                'Challan #${entry.challanNo}',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.mutedBodyText(context),
                ),
              ),
              if (entry.designNo.trim().isNotEmpty)
                Text(
                  'Design: ${entry.designNo}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.infoBlue,
                  ),
                ),
              if (entry.gstBillNo.trim().isNotEmpty)
                Text(
                  'GST Bill: ${entry.gstBillNo}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.primary,
                  ),
                ),
            ],
          ),
          if (party != null &&
              (party.phone.isNotEmpty || party.gstNumber.isNotEmpty)) ...[
            const SizedBox(height: 4),
            Text(
              [
                if (party.phone.isNotEmpty) 'Ph: ${party.phone}',
                if (party.gstNumber.isNotEmpty) 'GSTIN: ${party.gstNumber}',
              ].join('  •  '),
              style: TextStyle(
                fontSize: 11.5,
                color: AppColors.mutedBodyText(context),
              ),
            ),
          ],
        ],
      ),
    );

    final amountCard = AppCard(
      padding: const EdgeInsets.all(14),
      borderColor: AppColors.primary.withValues(alpha: 0.35),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.receipt_long_rounded, size: 15, color: AppColors.primary),
              const SizedBox(width: 6),
              Text(
                'FINAL BILL AMOUNT',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.6,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            Formatters.currency(entry.finalAmount),
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w900,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            _amountInWords(entry.finalAmount),
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: AppColors.mutedBodyText(context),
            ),
          ),
        ],
      ),
    );

    final statusColor = entry.isFullyPaid
        ? AppColors.successText
        : (entry.isPartiallyPaid
            ? AppColors.pendingText
            : AppColors.warningText);
    final statusTitle = entry.isPartiallyPaid
        ? 'PARTIALLY PAID'
        : (entry.isFullyPaid
            ? 'FULLY PAID'
            : (isCash
                ? 'UNPAID / DUE'
                : 'CHEQUE: ${entry.chequeDetails?.status.label.toUpperCase() ?? "PENDING"}'));

    final paymentCard = AppCard(
      padding: const EdgeInsets.all(14),
      borderColor: statusColor.withValues(alpha: 0.45),
      color: statusColor.withValues(alpha: isDark ? 0.08 : 0.04),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'PAYMENT & DUE',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.6,
                  color: statusColor,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(5),
                ),
                child: Text(
                  statusTitle,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.bold,
                    color: statusColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          if (isCash) ...[
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Paid: ${Formatters.currency(entry.paidAmount)}',
                  style: const TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  'Due: ${Formatters.currency(entry.remainingAmount)}',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: entry.remainingAmount > 0
                        ? AppColors.warningText
                        : AppColors.successText,
                  ),
                ),
              ],
            ),
          ] else if (entry.chequeDetails != null) ...[
            Text(
              'Cheque #${entry.chequeDetails!.chequeNo} • ${Formatters.currency(entry.chequeDetails!.chequeAmount)}',
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
          if (entry.paymentDueDate != null) ...[
            const SizedBox(height: 5),
            Text(
              'Due Date: ${Formatters.date(entry.paymentDueDate!)} (${entry.paymentDueCountdownText})',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: entry.isPaymentOverdue
                    ? AppColors.warningText
                    : AppColors.primary,
              ),
            ),
          ],
        ],
      ),
    );

    if (isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          partyCard,
          const SizedBox(height: 10),
          amountCard,
          const SizedBox(height: 10),
          paymentCard,
        ],
      );
    }

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(flex: 4, child: partyCard),
          const SizedBox(width: 12),
          Expanded(flex: 3, child: amountCard),
          const SizedBox(width: 12),
          Expanded(flex: 4, child: paymentCard),
        ],
      ),
    );
  }

  Widget _buildDynamicParticularsCard({
    required BuildContext context,
    required bool isDark,
    required bool isCash,
  }) {
    final hasDesign = entry.designNo.trim().isNotEmpty;
    final hasDesc = entry.description.trim().isNotEmpty;
    final hasQtyRate = entry.qty > 0 || entry.rate > 0;
    final hasDisc = entry.discountAmount > 0;
    final hasGst = entry.gstAmount > 0 || entry.gstBillNo.trim().isNotEmpty;

    final qtyDisplay = entry.qty > 0
        ? (entry.qty % 1 == 0
            ? entry.qty.toStringAsFixed(0)
            : entry.qty.toStringAsFixed(2))
        : '-';
    final rateDisplay =
        entry.rate > 0 ? Formatters.currency(entry.rate) : '-';

    return AppCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'BILL PARTICULARS',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.6,
                  color: AppColors.primary,
                ),
              ),
              Text(
                'DELIVERY CHALLAN / BILL',
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.mutedBodyText(context),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          AppDataTableShell(
            minWidth: 680,
            header: Row(
              children: [
                const SizedBox(width: 90, child: AppTableHeaderCell('CHALLAN #')),
                if (hasDesign)
                  const Expanded(flex: 2, child: AppTableHeaderCell('DESIGN NO.')),
                if (hasDesc)
                  const Expanded(
                    flex: 4,
                    child: AppTableHeaderCell('DESCRIPTION / SIZE'),
                  ),
                if (hasQtyRate) ...[
                  const SizedBox(
                    width: 72,
                    child: AppTableHeaderCell('QTY', alignment: Alignment.centerRight),
                  ),
                  const Expanded(
                    flex: 2,
                    child: AppTableHeaderCell('RATE', alignment: Alignment.centerRight),
                  ),
                ],
                const Expanded(
                  flex: 2,
                  child: AppTableHeaderCell(
                    'CHALLAN AMT',
                    alignment: Alignment.centerRight,
                  ),
                ),
                if (hasDisc)
                  Expanded(
                    flex: 2,
                    child: AppTableHeaderCell(
                      entry.discountPercent > 0
                          ? 'DISC (${entry.discountPercent.toStringAsFixed(entry.discountPercent % 1 == 0 ? 0 : 1)}%)'
                          : 'DISCOUNT',
                      alignment: Alignment.centerRight,
                    ),
                  ),
                if (hasGst)
                  Expanded(
                    flex: 2,
                    child: AppTableHeaderCell(
                      entry.gstBillNo.isNotEmpty
                          ? 'GST (${entry.gstBillNo})'
                          : 'GST',
                      alignment: Alignment.centerRight,
                    ),
                  ),
                const Expanded(
                  flex: 2,
                  child: AppTableHeaderCell(
                    'FINAL AMT',
                    alignment: Alignment.centerRight,
                  ),
                ),
              ],
            ),
            body: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
              color: AppColors.tableRowBg(isDark, true),
              child: Row(
                children: [
                  SizedBox(
                    width: 90,
                    child: Text(
                      '#${entry.challanNo}',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  if (hasDesign)
                    Expanded(
                      flex: 2,
                      child: Text(
                        entry.designNo,
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                          color: AppColors.infoBlue,
                        ),
                      ),
                    ),
                  if (hasDesc)
                    Expanded(
                      flex: 4,
                      child: Text(
                        entry.description,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  if (hasQtyRate) ...[
                    SizedBox(
                      width: 72,
                      child: Text(
                        qtyDisplay,
                        textAlign: TextAlign.right,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 2,
                      child: AppTableAmountCell(text: rateDisplay),
                    ),
                  ],
                  Expanded(
                    flex: 2,
                    child: AppTableAmountCell(
                      text: Formatters.currency(entry.challanAmount),
                    ),
                  ),
                  if (hasDisc)
                    Expanded(
                      flex: 2,
                      child: AppTableAmountCell(
                        text: '-${Formatters.currency(entry.discountAmount)}',
                        color: AppColors.amberAccent,
                      ),
                    ),
                  if (hasGst)
                    Expanded(
                      flex: 2,
                      child: AppTableAmountCell(
                        text: '+${Formatters.currency(entry.gstAmount)}',
                        color: AppColors.primary,
                      ),
                    ),
                  Expanded(
                    flex: 2,
                    child: AppTableAmountCell(
                      text: Formatters.currency(entry.finalAmount),
                      color: AppColors.primary,
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (entry.notes.trim().isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.06),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: AppColors.primary.withValues(alpha: 0.2),
                ),
              ),
              child: Row(
                children: [
                  Icon(Icons.notes, size: 15, color: AppColors.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Notes: ${entry.notes}',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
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

  Widget _buildMetadataStrip({
    required BuildContext context,
    required ChallanProvider provider,
    required bool isCash,
  }) {
    final companyName = provider.companyName.isNotEmpty
        ? provider.companyName
        : AppStrings.defaultCompanyNameUpper;

    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Wrap(
        spacing: 18,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const AppLogoWidget(size: 26, borderRadius: 5, showEditBadge: false),
              const SizedBox(width: 8),
              Text(
                companyName,
                style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          if (provider.companyGstin.isNotEmpty)
            Text(
              'GSTIN: ${provider.companyGstin}',
              style: TextStyle(
                fontSize: 11.5,
                color: AppColors.mutedBodyText(context),
              ),
            ),
          Text(
            'Payment Mode: ${entry.paymentOption.label}',
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          ),
          if (!isCash && entry.chequeDetails != null)
            Text(
              'Bank: ${entry.chequeDetails!.bankName} • Chq Date: ${Formatters.date(entry.chequeDetails!.chequeDate)}',
              style: TextStyle(
                fontSize: 12,
                color: AppColors.mutedBodyText(context),
              ),
            ),
          Text(
            'Created By: @${entry.createdBy} (${Formatters.dateTime(entry.createdAt)})',
            style: TextStyle(
              fontSize: 11.5,
              color: AppColors.mutedBodyText(context),
            ),
          ),
          if (entry.lastModifiedBy != null)
            Text(
              'Modified: @${entry.lastModifiedBy}',
              style: TextStyle(
                fontSize: 11.5,
                color: AppColors.mutedBodyText(context),
              ),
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
    if (amount <= 0) return 'Rupees Zero Only';
    final rupees = amount.floor();
    final paise = ((amount - rupees) * 100).round();
    final rupeeWords = 'Rupees ${_numberToIndianWords(rupees)}';
    if (paise > 0) {
      return '$rupeeWords and ${_numberToIndianWords(paise)} Paise Only';
    }
    return '$rupeeWords Only';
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
