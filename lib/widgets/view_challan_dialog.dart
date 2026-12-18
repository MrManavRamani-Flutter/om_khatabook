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

/// Full-screen Bill / Challan Detail View structured like an authentic business bill.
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
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  'Dated: ${Formatters.date(entry.date)}',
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
            padding: EdgeInsets.all(isMobile ? 12 : 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // 1. STATUS ALERT BANNER
                _buildStatusBanner(context, isCash, hasWarning),
                const SizedBox(height: 16),

                // 2. BILL LETTERHEAD HEADER CARD
                _buildLetterheadCard(context, provider, isMobile),
                const SizedBox(height: 16),

                // 3. BILLED TO (PARTY) + PAYMENT & TRACKING METADATA
                if (isMobile) ...[
                  _buildPartyCard(context, party),
                  const SizedBox(height: 14),
                  _buildMetadataCard(context, isCash),
                ] else
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(flex: 5, child: _buildPartyCard(context, party)),
                        const SizedBox(width: 16),
                        Expanded(flex: 5, child: _buildMetadataCard(context, isCash)),
                      ],
                    ),
                  ),
                const SizedBox(height: 16),

                // 4. FULL-WIDTH BILL LINE ITEM & TOTALS CARD
                _buildBillTableAndTotalsCard(context, isDark, isCash),

                // 5. MODIFICATION HISTORY (IF AUTHORIZED)
                if (auth.canViewAuditLogs && challanLogs.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  AppCard(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.history, size: 16, color: AppColors.primary),
                            const SizedBox(width: 8),
                            Text(
                              'Modification History (${challanLogs.length})',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: AppColors.primary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        ...challanLogs.take(5).map(
                              (l) => Padding(
                                padding: const EdgeInsets.only(bottom: 4),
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
                                        style: const TextStyle(fontSize: 12),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                      ],
                    ),
                  ),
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

  Widget _buildLetterheadCard(
    BuildContext context,
    ChallanProvider provider,
    bool isMobile,
  ) {
    final companySection = Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        const AppLogoWidget(size: 56, borderRadius: 12, showEditBadge: false),
        const SizedBox(width: 14),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                provider.companyName.isNotEmpty
                    ? provider.companyName
                    : AppStrings.defaultCompanyNameUpper,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  letterSpacing: -0.2,
                ),
              ),
              if (provider.companyTagline.isNotEmpty)
                Text(
                  provider.companyTagline,
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.mutedBodyText(context),
                  ),
                ),
              if (provider.companyAddress.isNotEmpty ||
                  provider.companyGstin.isNotEmpty ||
                  provider.companyPhone.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 3),
                  child: Text(
                    [
                      if (provider.companyAddress.isNotEmpty)
                        provider.companyAddress,
                      if (provider.companyGstin.isNotEmpty)
                        'GSTIN: ${provider.companyGstin}',
                      if (provider.companyPhone.isNotEmpty)
                        'Ph: ${provider.companyPhone}',
                    ].join('  •  '),
                    style: TextStyle(
                      fontSize: 11.5,
                      color: AppColors.mutedBodyText(context),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );

    final billBadge = Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment:
            isMobile ? CrossAxisAlignment.start : CrossAxisAlignment.end,
        children: [
          Text(
            'DELIVERY CHALLAN / BILL',
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.8,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            'Challan #${entry.challanNo}',
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
          ),
          Text(
            'Date: ${Formatters.date(entry.date)}',
            style: TextStyle(
              fontSize: 12,
              color: AppColors.mutedBodyText(context),
            ),
          ),
          if (entry.gstBillNo.isNotEmpty)
            Text(
              'GST Bill: ${entry.gstBillNo}',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: AppColors.primary,
              ),
            ),
        ],
      ),
    );

    return AppCard(
      padding: EdgeInsets.all(isMobile ? 14 : 20),
      child: isMobile
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                companySection,
                const SizedBox(height: 12),
                billBadge,
              ],
            )
          : Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(child: companySection),
                const SizedBox(width: 20),
                billBadge,
              ],
            ),
    );
  }

  Widget _buildPartyCard(BuildContext context, Party? party) {
    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'BILLED TO / PARTY DETAILS',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.6,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(height: 10),
          AppInfoRow(label: 'Party Name', value: entry.partyName),
          if (party != null && party.phone.isNotEmpty)
            AppInfoRow(label: 'Phone', value: party.phone),
          if (party != null && party.gstNumber.isNotEmpty)
            AppInfoRow(label: 'Party GSTIN', value: party.gstNumber),
          if (party != null && party.address.isNotEmpty)
            AppInfoRow(label: 'Address', value: party.address),
          if (entry.notes.isNotEmpty)
            AppInfoRow(label: 'Notes / Remarks', value: entry.notes),
        ],
      ),
    );
  }

  Widget _buildMetadataCard(BuildContext context, bool isCash) {
    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'PAYMENT & BILLING METADATA',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.6,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(height: 10),
          AppInfoRow(label: 'Payment Option', value: entry.paymentOption.label),
          if (entry.paymentDueDate != null)
            AppInfoRow(
              label: 'Payment Due Date',
              value:
                  '${Formatters.date(entry.paymentDueDate!)} • ${entry.paymentDueCountdownText}',
              valueColor: entry.isPaymentOverdue
                  ? AppColors.warningText
                  : AppColors.primary,
            ),
          if (!isCash && entry.chequeDetails != null) ...[
            AppInfoRow(
              label: 'Cheque No.',
              value: entry.chequeDetails!.chequeNo,
            ),
            AppInfoRow(
              label: 'Bank Name',
              value: entry.chequeDetails!.bankName,
            ),
            AppInfoRow(
              label: 'Cheque Date',
              value: Formatters.date(entry.chequeDetails!.chequeDate),
            ),
            AppInfoRow(
              label: 'Cheque Status',
              value: entry.chequeDetails!.status.label,
            ),
          ],
          AppInfoRow(
            label: 'Created By',
            value: '@${entry.createdBy} (${Formatters.dateTime(entry.createdAt)})',
          ),
          if (entry.lastModifiedBy != null)
            AppInfoRow(
              label: 'Last Modified',
              value:
                  '@${entry.lastModifiedBy} (${entry.lastModifiedAt != null ? Formatters.dateTime(entry.lastModifiedAt!) : 'Updated'})',
            ),
        ],
      ),
    );
  }

  Widget _buildBillTableAndTotalsCard(
    BuildContext context,
    bool isDark,
    bool isCash,
  ) {
    final qtyDisplay = entry.qty > 0
        ? (entry.qty % 1 == 0
            ? entry.qty.toStringAsFixed(0)
            : entry.qty.toStringAsFixed(2))
        : '-';
    final rateDisplay =
        entry.rate > 0 ? Formatters.currency(entry.rate) : '-';
    final descDisplay = entry.description.isNotEmpty ? entry.description : '-';
    final designDisplay = entry.designNo.isNotEmpty ? entry.designNo : '-';

    return AppCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'CHALLAN PARTICULARS & BILL BREAKDOWN',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.6,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(height: 12),
          AppDataTableShell(
            minWidth: 920,
            header: const Row(
              children: [
                SizedBox(width: 90, child: AppTableHeaderCell('CHALLAN #')),
                Expanded(flex: 2, child: AppTableHeaderCell('DESIGN NO.')),
                Expanded(
                  flex: 3,
                  child: AppTableHeaderCell('DESCRIPTION / SIZE'),
                ),
                SizedBox(
                  width: 72,
                  child: AppTableHeaderCell(
                    'QTY',
                    alignment: Alignment.centerRight,
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: AppTableHeaderCell(
                    'RATE',
                    alignment: Alignment.centerRight,
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: AppTableHeaderCell(
                    'CHALLAN AMT',
                    alignment: Alignment.centerRight,
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: AppTableHeaderCell(
                    'DISCOUNT',
                    alignment: Alignment.centerRight,
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: AppTableHeaderCell(
                    'GST',
                    alignment: Alignment.centerRight,
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: AppTableHeaderCell(
                    'FINAL AMT',
                    alignment: Alignment.centerRight,
                  ),
                ),
              ],
            ),
            body: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
              color: AppColors.tableRowBg(isDark, true),
              child: Row(
                children: [
                  SizedBox(
                    width: 90,
                    child: Text(
                      '#${entry.challanNo}',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13.5,
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 2,
                    child: Text(
                      designDisplay,
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: entry.designNo.isNotEmpty
                            ? AppColors.infoBlue
                            : AppColors.grey,
                      ),
                    ),
                  ),
                  Expanded(
                    flex: 3,
                    child: Text(
                      descDisplay,
                      style: const TextStyle(fontWeight: FontWeight.w500),
                    ),
                  ),
                  SizedBox(
                    width: 72,
                    child: Text(
                      qtyDisplay,
                      textAlign: TextAlign.right,
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                  Expanded(
                    flex: 2,
                    child: AppTableAmountCell(text: rateDisplay),
                  ),
                  Expanded(
                    flex: 2,
                    child: AppTableAmountCell(
                      text: Formatters.currency(entry.challanAmount),
                    ),
                  ),
                  Expanded(
                    flex: 2,
                    child: AppTableAmountCell(
                      text: entry.discountAmount > 0
                          ? '-${Formatters.currency(entry.discountAmount)}'
                          : '-',
                      color: entry.discountAmount > 0
                          ? AppColors.amberAccent
                          : AppColors.grey,
                    ),
                  ),
                  Expanded(
                    flex: 2,
                    child: AppTableAmountCell(
                      text: entry.gstAmount > 0
                          ? Formatters.currency(entry.gstAmount)
                          : '-',
                      color: entry.gstAmount > 0
                          ? AppColors.primary
                          : AppColors.grey,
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
          const SizedBox(height: 16),
          Align(
            alignment: Alignment.centerRight,
            child: Container(
              constraints: const BoxConstraints(maxWidth: 420),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: isDark
                    ? AppColors.white.withValues(alpha: 0.03)
                    : AppColors.lightScaffold,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: AppColors.dividerLine(context, alpha: 0.2),
                ),
              ),
              child: Column(
                children: [
                  _buildSummaryLine(
                    'Challan Amount',
                    Formatters.currency(entry.challanAmount),
                  ),
                  if (entry.discountAmount > 0) ...[
                    const SizedBox(height: 6),
                    _buildSummaryLine(
                      entry.discountPercent > 0
                          ? 'Discount (${entry.discountPercent.toStringAsFixed(entry.discountPercent % 1 == 0 ? 0 : 2)}%)'
                          : 'Discount',
                      '-${Formatters.currency(entry.discountAmount)}',
                      valueColor: AppColors.amberAccent,
                    ),
                  ],
                  if (entry.gstAmount > 0) ...[
                    const SizedBox(height: 6),
                    _buildSummaryLine(
                      entry.gstBillNo.isNotEmpty
                          ? 'GST (${entry.gstBillNo})'
                          : 'GST Amount',
                      '+${Formatters.currency(entry.gstAmount)}',
                      valueColor: AppColors.primary,
                    ),
                  ],
                  const Divider(height: 16),
                  _buildSummaryLine(
                    'Final Bill Amount',
                    Formatters.currency(entry.finalAmount),
                    isBold: true,
                    fontSize: 15,
                    valueColor: AppColors.primary,
                  ),
                  if (isCash) ...[
                    const SizedBox(height: 6),
                    _buildSummaryLine(
                      'Cash Received / Paid',
                      Formatters.currency(entry.paidAmount),
                      isBold: true,
                      valueColor: entry.isFullyPaid
                          ? AppColors.successText
                          : AppColors.pendingText,
                    ),
                    const SizedBox(height: 6),
                    _buildSummaryLine(
                      'Remaining Balance Due',
                      Formatters.currency(entry.remainingAmount),
                      isBold: true,
                      valueColor: entry.remainingAmount > 0
                          ? AppColors.warningText
                          : AppColors.successText,
                    ),
                  ] else if (entry.chequeDetails != null) ...[
                    const SizedBox(height: 6),
                    _buildSummaryLine(
                      'Cheque Amount (${entry.chequeDetails!.status.label})',
                      Formatters.currency(entry.chequeDetails!.chequeAmount),
                      isBold: true,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryLine(
    String label,
    String value, {
    bool isBold = false,
    double fontSize = 13,
    Color? valueColor,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: fontSize - 0.5,
            fontWeight: isBold ? FontWeight.bold : FontWeight.w500,
            color: isBold ? null : AppColors.grey,
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: fontSize,
            fontWeight: isBold ? FontWeight.bold : FontWeight.w600,
            color: valueColor,
          ),
        ),
      ],
    );
  }

  Widget _buildBottomActionBar(
    BuildContext context,
    AuthProvider auth,
    bool isMobile,
  ) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: isMobile ? 12 : 24,
        vertical: 12,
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
}
