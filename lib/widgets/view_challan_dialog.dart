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

/// Unified Structured Bill / Challan View modeled on a clean formal Tax Invoice
/// box-grid layout, styled to match the active Dark/Light app theme and showing
/// only columns with actual entered data.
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
            padding: EdgeInsets.all(isMobile ? 10 : 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildUnifiedBillDocument(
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

  Widget _buildUnifiedBillDocument({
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
    final borderCol =
        AppColors.dividerLine(context, alpha: isDark ? 0.28 : 0.35);
    final softBorder =
        AppColors.dividerLine(context, alpha: isDark ? 0.16 : 0.22);
    final headerBg = AppColors.tableHeaderBg(isDark);
    final ink = isDark ? AppColors.white : const Color(0xFF0F172A);
    final mutedInk = AppColors.mutedBodyText(context) ?? AppColors.grey;

    final statusColor = entry.isFullyPaid
        ? AppColors.successText
        : (entry.isPartiallyPaid
            ? AppColors.pendingText
            : AppColors.warningText);
    final statusLabel = entry.isPartiallyPaid
        ? 'PARTIALLY PAID'
        : (entry.isFullyPaid
            ? 'FULLY PAID'
            : (isCash
                ? 'UNPAID / DUE'
                : 'CHEQUE: ${entry.chequeDetails?.status.label.toUpperCase() ?? "PENDING"}'));

    final billTitle = entry.gstBillNo.trim().isNotEmpty
        ? 'TAX INVOICE / DELIVERY CHALLAN'
        : 'DELIVERY CHALLAN / BILL';

    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: borderCol, width: 1.4),
      ),
      clipBehavior: Clip.antiAlias,
      child: DefaultTextStyle(
        style: TextStyle(color: ink, fontSize: 12.5),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 1. CENTERED TITLE BANNER (LIKE SPECIMEN) + STATUS PILL
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: headerBg,
                border: Border(bottom: BorderSide(color: borderCol, width: 1.2)),
              ),
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Center(
                    child: Text(
                      billTitle,
                      style: TextStyle(
                        fontSize: isMobile ? 14 : 16,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 1.2,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                  if (!isMobile)
                    Align(
                      alignment: Alignment.centerRight,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: statusColor.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(5),
                          border: Border.all(
                            color: statusColor.withValues(alpha: 0.45),
                          ),
                        ),
                        child: Text(
                          statusLabel,
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.bold,
                            color: statusColor,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),

            // 2. DATE & CHALLAN / INVOICE NO. ROW
            _twoColBoxRow(
              isMobile: isMobile,
              borderCol: borderCol,
              left: _labelValueInline(
                'Date of Challan:',
                Formatters.date(entry.date),
                ink: ink,
                mutedInk: mutedInk,
              ),
              right: _labelValueInline(
                entry.gstBillNo.trim().isNotEmpty
                    ? 'Challan / GST Bill No.:'
                    : 'Challan No.:',
                entry.gstBillNo.trim().isNotEmpty
                    ? '#${entry.challanNo}  (${entry.gstBillNo})'
                    : '#${entry.challanNo}',
                ink: ink,
                mutedInk: mutedInk,
                valueColor: AppColors.primary,
              ),
            ),

            // 3. SUPPLIER (FIRM) | PURCHASER (PARTY) 2-COLUMN BOXES
            _twoColBoxRow(
              isMobile: isMobile,
              borderCol: borderCol,
              left: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const AppLogoWidget(
                    size: 40,
                    borderRadius: 6,
                    showEditBadge: false,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (provider.companyGstin.isNotEmpty)
                          _kvText(
                            "Supplier's GSTIN:",
                            provider.companyGstin,
                            ink: ink,
                            mutedInk: mutedInk,
                          ),
                        _kvText(
                          "Supplier's Name:",
                          companyName,
                          ink: ink,
                          mutedInk: mutedInk,
                          boldValue: true,
                        ),
                        if (provider.companyAddress.isNotEmpty)
                          _kvText(
                            'Address:',
                            provider.companyAddress,
                            ink: ink,
                            mutedInk: mutedInk,
                          ),
                        if (provider.companyPhone.isNotEmpty)
                          _kvText(
                            'Telephone No.:',
                            provider.companyPhone,
                            ink: ink,
                            mutedInk: mutedInk,
                          ),
                      ],
                    ),
                  ),
                ],
              ),
              right: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _kvText(
                    "Purchaser's GSTIN:",
                    party != null && party.gstNumber.isNotEmpty
                        ? party.gstNumber
                        : 'Unregistered / N/A',
                    ink: ink,
                    mutedInk: mutedInk,
                  ),
                  _kvText(
                    "Purchaser's Name:",
                    'M/s ${entry.partyName}',
                    ink: ink,
                    mutedInk: mutedInk,
                    boldValue: true,
                  ),
                  if (party != null && party.address.isNotEmpty)
                    _kvText(
                      'Address:',
                      party.address,
                      ink: ink,
                      mutedInk: mutedInk,
                    ),
                  if (party != null && party.phone.isNotEmpty)
                    _kvText(
                      'Telephone No.:',
                      party.phone,
                      ink: ink,
                      mutedInk: mutedInk,
                    ),
                ],
              ),
            ),

            // 4. PAYMENT DUE & MODE OF PAYMENT ROW
            _twoColBoxRow(
              isMobile: isMobile,
              borderCol: borderCol,
              left: _labelValueInline(
                'Due Date:',
                entry.paymentDueDate != null
                    ? '${Formatters.date(entry.paymentDueDate!)} (${entry.paymentDueCountdownText})'
                    : (entry.isFullyPaid ? 'Settled' : 'Not Set'),
                ink: ink,
                mutedInk: mutedInk,
                valueColor: entry.isPaymentOverdue
                    ? AppColors.warningText
                    : AppColors.primary,
              ),
              right: _labelValueInline(
                'Mode of Payment:',
                isCash
                    ? 'Cash ($statusLabel)'
                    : 'Cheque${entry.chequeDetails != null ? ' • ${entry.chequeDetails!.bankName} (#${entry.chequeDetails!.chequeNo})' : ''}',
                ink: ink,
                mutedInk: mutedInk,
              ),
            ),

            // 5. ADDITIONAL INFORMATION / NOTES (ONLY IF PRESENT)
            if (entry.notes.trim().isNotEmpty)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  border: Border(bottom: BorderSide(color: borderCol)),
                ),
                child: _labelValueInline(
                  'Additional Information / Notes:',
                  entry.notes,
                  ink: ink,
                  mutedInk: mutedInk,
                ),
              ),

            // 6. DATA-DRIVEN ITEMIZED TABLE + INTEGRATED TOTALS (SPECIMEN STYLE)
            _buildSpecimenTableAndTotals(
              isDark: isDark,
              isCash: isCash,
              borderCol: borderCol,
              softBorder: softBorder,
              headerBg: headerBg,
              ink: ink,
              mutedInk: mutedInk,
            ),

            // 7. TOTAL AMOUNT IN WORDS ROW
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: borderCol)),
              ),
              child: _labelValueInline(
                'Total Amount in Words:',
                _amountInWords(entry.finalAmount),
                ink: ink,
                mutedInk: mutedInk,
                valueColor: AppColors.primary,
              ),
            ),

            // 8. FOOTER: PREPARED BY & AUTHORISED SIGNATORY
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Prepared By: @${entry.createdBy} (${Formatters.dateTime(entry.createdAt)})',
                    style: TextStyle(fontSize: 11.5, color: mutedInk),
                  ),
                  Text(
                    'For $companyName',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: AppColors.primary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _twoColBoxRow({
    required bool isMobile,
    required Color borderCol,
    required Widget left,
    required Widget right,
  }) {
    return Container(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: borderCol)),
      ),
      child: isMobile
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 9,
                  ),
                  child: left,
                ),
                Divider(height: 1, color: borderCol),
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 9,
                  ),
                  child: right,
                ),
              ],
            )
          : IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 9,
                      ),
                      child: left,
                    ),
                  ),
                  VerticalDivider(width: 1, color: borderCol),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 9,
                      ),
                      child: right,
                    ),
                  ),
                ],
              ),
            ),
    );
  }

  Widget _labelValueInline(
    String label,
    String value, {
    required Color ink,
    required Color mutedInk,
    Color? valueColor,
  }) {
    return RichText(
      text: TextSpan(
        style: TextStyle(fontSize: 12.5, color: ink),
        children: [
          TextSpan(
            text: '$label ',
            style: TextStyle(fontWeight: FontWeight.bold, color: mutedInk),
          ),
          TextSpan(
            text: value,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: valueColor ?? ink,
            ),
          ),
        ],
      ),
    );
  }

  Widget _kvText(
    String label,
    String value, {
    required Color ink,
    required Color mutedInk,
    bool boldValue = false,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 3),
      child: RichText(
        text: TextSpan(
          style: TextStyle(fontSize: 12, color: ink),
          children: [
            TextSpan(
              text: '$label ',
              style: TextStyle(fontWeight: FontWeight.w600, color: mutedInk),
            ),
            TextSpan(
              text: value,
              style: TextStyle(
                fontWeight: boldValue ? FontWeight.bold : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSpecimenTableAndTotals({
    required bool isDark,
    required bool isCash,
    required Color borderCol,
    required Color softBorder,
    required Color headerBg,
    required Color ink,
    required Color mutedInk,
  }) {
    final items = entry.effectiveItems;
    final isMultiItem = items.length > 1;
    final totalQty = isMultiItem
        ? items.fold<double>(0.0, (s, it) => s + it.qty)
        : entry.qty;
    String fmtQty(double q) => q > 0
        ? (q % 1 == 0 ? q.toStringAsFixed(0) : q.toStringAsFixed(2))
        : '-';

    final discPct = entry.discountPercent > 0
        ? entry.discountPercent
        : (entry.discountAmount > 0 && entry.challanAmount > 0
            ? (entry.discountAmount / entry.challanAmount) * 100.0
            : 0.0);
    final discPctStr = discPct > 0
        ? '${discPct.toStringAsFixed(discPct % 1 == 0 ? 0 : 1)}%'
        : '0%';

    final afterDisc = (entry.challanAmount - entry.discountAmount)
        .clamp(0.0, double.infinity);
    final gstPct = (entry.gstAmount > 0 && afterDisc > 0)
        ? (entry.gstAmount / afterDisc) * 100.0
        : 0.0;
    final gstPctStr = gstPct > 0
        ? '${gstPct.toStringAsFixed(gstPct % 1 == 0 ? 0 : 1)}%'
        : '0%';

    return Container(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: borderCol)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          LayoutBuilder(
            builder: (context, constraints) {
              final tableW =
                  constraints.maxWidth >= 920 ? constraints.maxWidth : 920.0;
              return SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: SizedBox(
                  width: tableW,
                  child: Table(
                    border: TableBorder(
                      horizontalInside: BorderSide(color: softBorder),
                      verticalInside: BorderSide(color: softBorder),
                    ),
                    columnWidths: const {
                      0: FixedColumnWidth(88), // Ch. #
                      1: FixedColumnWidth(96), // Design No.
                      2: FlexColumnWidth(3), // Description / Size
                      3: FixedColumnWidth(68), // Qty
                      4: FixedColumnWidth(96), // Rate
                      5: FixedColumnWidth(112), // Challan Amt
                      6: FixedColumnWidth(104), // Discount
                      7: FixedColumnWidth(104), // GST
                      8: FixedColumnWidth(135), // Final Amt
                    },
                    children: [
                      TableRow(
                        decoration: BoxDecoration(color: headerBg),
                        children: [
                          _cellHeader('Ch. #', color: AppColors.primary),
                          _cellHeader('Design No.', color: AppColors.primary),
                          _cellHeader('Description / Size', color: AppColors.primary),
                          _cellHeader('Qty', align: TextAlign.right, color: AppColors.primary),
                          _cellHeader('Rate (₹)', align: TextAlign.right, color: AppColors.primary),
                          _cellHeader('Challan Amt', align: TextAlign.right, color: AppColors.primary),
                          _cellHeader('Discount', align: TextAlign.right, color: AppColors.primary),
                          _cellHeader('GST', align: TextAlign.right, color: AppColors.primary),
                          _cellHeader('Final Amt (₹)', align: TextAlign.right, color: AppColors.primary),
                        ],
                      ),
                      if (!isMultiItem)
                        TableRow(
                          children: [
                            _cellBody('#${entry.challanNo}', bold: true, color: ink),
                            _cellBody(
                              entry.designNo.trim().isNotEmpty ? entry.designNo : '-',
                              bold: entry.designNo.trim().isNotEmpty,
                              color: entry.designNo.trim().isNotEmpty
                                  ? AppColors.infoBlue
                                  : mutedInk,
                            ),
                            _cellBody(
                              entry.description.trim().isNotEmpty ? entry.description : '-',
                              bold: entry.description.trim().isNotEmpty,
                              color: entry.description.trim().isNotEmpty
                                  ? ink
                                  : mutedInk,
                            ),
                            _cellBody(fmtQty(entry.qty), align: TextAlign.right, bold: entry.qty > 0, color: entry.qty > 0 ? ink : mutedInk),
                            _cellBody(entry.rate > 0 ? Formatters.currency(entry.rate) : '-', align: TextAlign.right, color: entry.rate > 0 ? ink : mutedInk),
                            _cellBody(
                              Formatters.currency(entry.challanAmount),
                              align: TextAlign.right,
                              bold: true,
                              color: ink,
                            ),
                            _cellBody(
                              entry.discountAmount > 0
                                  ? '-${Formatters.currency(entry.discountAmount)}'
                                  : '₹ 0',
                              align: TextAlign.right,
                              color: entry.discountAmount > 0
                                  ? AppColors.amberAccent
                                  : mutedInk,
                            ),
                            _cellBody(
                              entry.gstAmount > 0
                                  ? '+${Formatters.currency(entry.gstAmount)}'
                                  : '₹ 0',
                              align: TextAlign.right,
                              color: entry.gstAmount > 0
                                  ? AppColors.primary
                                  : mutedInk,
                            ),
                            _cellBody(
                              Formatters.currency(entry.finalAmount),
                              align: TextAlign.right,
                              bold: true,
                              color: AppColors.primary,
                            ),
                          ],
                        )
                      else ...[
                        for (int i = 0; i < items.length; i++)
                          TableRow(
                            children: [
                              _cellBody(
                                i == 0 ? '#${entry.challanNo}' : 'Item ${i + 1}',
                                bold: i == 0,
                                color: i == 0 ? ink : mutedInk,
                              ),
                              _cellBody(
                                items[i].designNo.trim().isNotEmpty ? items[i].designNo : '-',
                                bold: items[i].designNo.trim().isNotEmpty,
                                color: items[i].designNo.trim().isNotEmpty
                                    ? AppColors.infoBlue
                                    : mutedInk,
                              ),
                              _cellBody(
                                items[i].description.trim().isNotEmpty ? items[i].description : '-',
                                bold: items[i].description.trim().isNotEmpty,
                                color: items[i].description.trim().isNotEmpty
                                    ? ink
                                    : mutedInk,
                              ),
                              _cellBody(
                                fmtQty(items[i].qty),
                                align: TextAlign.right,
                                bold: items[i].qty > 0,
                                color: items[i].qty > 0 ? ink : mutedInk,
                              ),
                              _cellBody(
                                items[i].rate > 0 ? Formatters.currency(items[i].rate) : '-',
                                align: TextAlign.right,
                                color: items[i].rate > 0 ? ink : mutedInk,
                              ),
                              _cellBody(
                                Formatters.currency(items[i].amount),
                                align: TextAlign.right,
                                bold: true,
                                color: ink,
                              ),
                              _cellBody('-', align: TextAlign.right, color: mutedInk),
                              _cellBody('-', align: TextAlign.right, color: mutedInk),
                              _cellBody('-', align: TextAlign.right, color: mutedInk),
                            ],
                          ),
                        TableRow(
                          decoration: BoxDecoration(color: headerBg),
                          children: [
                            _cellBody('TOTAL', bold: true, color: ink),
                            _cellBody('${items.length} Items', bold: true, color: AppColors.primary),
                            _cellBody('-', color: mutedInk),
                            _cellBody(fmtQty(totalQty), align: TextAlign.right, bold: true, color: ink),
                            _cellBody('-', align: TextAlign.right, color: mutedInk),
                            _cellBody(
                              Formatters.currency(entry.challanAmount),
                              align: TextAlign.right,
                              bold: true,
                              color: ink,
                            ),
                            _cellBody(
                              entry.discountAmount > 0
                                  ? '-${Formatters.currency(entry.discountAmount)}'
                                  : '₹ 0',
                              align: TextAlign.right,
                              bold: true,
                              color: entry.discountAmount > 0
                                  ? AppColors.amberAccent
                                  : mutedInk,
                            ),
                            _cellBody(
                              entry.gstAmount > 0
                                  ? '+${Formatters.currency(entry.gstAmount)}'
                                  : '₹ 0',
                              align: TextAlign.right,
                              bold: true,
                              color: entry.gstAmount > 0
                                  ? AppColors.primary
                                  : mutedInk,
                            ),
                            _cellBody(
                              Formatters.currency(entry.finalAmount),
                              align: TextAlign.right,
                              bold: true,
                              color: AppColors.primary,
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
              );
            },
          ),

          // COMPLETE CALCULATION BREAKDOWN ROWS (ALL FIELDS ALWAYS SHOWN)
          _summaryRow(
            'Challan Amount (Gross):',
            Formatters.currency(entry.challanAmount),
            borderCol: softBorder,
            ink: ink,
            mutedInk: mutedInk,
          ),
          _summaryRow(
            'Less: Discount ($discPctStr):',
            entry.discountAmount > 0
                ? '-${Formatters.currency(entry.discountAmount)}'
                : '₹ 0',
            borderCol: softBorder,
            ink: ink,
            mutedInk: mutedInk,
            valueColor: entry.discountAmount > 0
                ? AppColors.amberAccent
                : mutedInk,
          ),
          _summaryRow(
            'After Discount (Taxable Value):',
            Formatters.currency(afterDisc),
            borderCol: softBorder,
            ink: ink,
            mutedInk: mutedInk,
          ),
          _summaryRow(
            entry.gstBillNo.trim().isNotEmpty
                ? 'Add: GST ($gstPctStr • ${entry.gstBillNo}):'
                : 'Add: GST ($gstPctStr):',
            entry.gstAmount > 0
                ? '+${Formatters.currency(entry.gstAmount)}'
                : '₹ 0',
            borderCol: softBorder,
            ink: ink,
            mutedInk: mutedInk,
            valueColor: entry.gstAmount > 0 ? AppColors.primary : mutedInk,
          ),
          _summaryRow(
            'Final Bill Amount:',
            Formatters.currency(entry.finalAmount),
            borderCol: softBorder,
            ink: ink,
            mutedInk: mutedInk,
            bold: true,
            bg: headerBg,
            valueColor: AppColors.primary,
            fontSize: 14,
          ),
          if (isCash) ...[
            _summaryRow(
              'Cash Received / Paid:',
              Formatters.currency(entry.paidAmount),
              borderCol: softBorder,
              ink: ink,
              mutedInk: mutedInk,
              valueColor: entry.isFullyPaid
                  ? AppColors.successText
                  : AppColors.pendingText,
            ),
            _summaryRow(
              'Remaining Balance Due:',
              Formatters.currency(entry.remainingAmount),
              borderCol: softBorder,
              ink: ink,
              mutedInk: mutedInk,
              bold: true,
              isLast: true,
              valueColor: entry.remainingAmount > 0
                  ? AppColors.warningText
                  : AppColors.successText,
            ),
          ] else if (entry.chequeDetails != null)
            _summaryRow(
              'Cheque Amount (${entry.chequeDetails!.status.label}):',
              Formatters.currency(entry.chequeDetails!.chequeAmount),
              borderCol: softBorder,
              ink: ink,
              mutedInk: mutedInk,
              bold: true,
              isLast: true,
            ),
        ],
      ),
    );
  }

  Widget _summaryRow(
    String label,
    String value, {
    required Color borderCol,
    required Color ink,
    required Color mutedInk,
    bool bold = false,
    bool isLast = false,
    Color? bg,
    Color? valueColor,
    double fontSize = 12.5,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: bg,
        border: Border(
          top: BorderSide(color: borderCol),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              child: Text(
                label,
                textAlign: TextAlign.right,
                style: TextStyle(
                  fontSize: fontSize - 0.5,
                  fontWeight: bold ? FontWeight.bold : FontWeight.w600,
                  color: bold ? ink : mutedInk,
                ),
              ),
            ),
          ),
          Container(
            width: 145,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              border: Border(left: BorderSide(color: borderCol)),
            ),
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: fontSize,
                fontWeight: bold ? FontWeight.bold : FontWeight.w600,
                color: valueColor ?? ink,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _cellHeader(
    String text, {
    TextAlign align = TextAlign.left,
    required Color color,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      child: Text(
        text,
        textAlign: align,
        style: TextStyle(
          fontSize: 11.5,
          fontWeight: FontWeight.bold,
          color: color,
        ),
      ),
    );
  }

  Widget _cellBody(
    String text, {
    TextAlign align = TextAlign.left,
    bool bold = false,
    required Color color,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      child: Text(
        text,
        textAlign: align,
        style: TextStyle(
          fontSize: 12.5,
          fontWeight: bold ? FontWeight.bold : FontWeight.w500,
          color: color,
        ),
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
