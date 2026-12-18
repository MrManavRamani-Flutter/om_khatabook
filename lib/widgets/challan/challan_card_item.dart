import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../constants/app_strings.dart';
import '../../models/challan_entry.dart';
import '../../providers/auth_provider.dart';
import '../../providers/challan_provider.dart';
import '../../theme/app_colors.dart';
import '../../utils/formatters.dart';
import 'challan_status_badge.dart';

/// Shared responsive Card item for Challan Ledger and Party Ledger Detail.
class ChallanCardItem extends StatelessWidget {
  final ChallanEntry item;
  final bool showPartyName;
  final VoidCallback onView;
  final VoidCallback onEdit;
  final VoidCallback onPrint;
  final VoidCallback onDelete;

  const ChallanCardItem({
    super.key,
    required this.item,
    this.showPartyName = true,
    required this.onView,
    required this.onEdit,
    required this.onPrint,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ChallanProvider>();
    final auth = context.watch<AuthProvider>();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isCash = item.paymentOption == PaymentOption.cash;
    final isUnpaidCash = isCash && !item.isCashPaid && !item.isPartiallyPaid;
    final isPartialCash = isCash && item.isPartiallyPaid;
    final isBouncedCheque = !isCash && item.chequeDetails?.status == ChequeStatus.bounced;
    final hasWarning = isUnpaidCash || isBouncedCheque;
    final isMobileCard = MediaQuery.of(context).size.width < 700;

    final cardBgColor = hasWarning
        ? provider.getEffectiveWarningBgColor(isDark)
        : (isPartialCash
            ? provider.getEffectivePartialBgColor(isDark)
            : Theme.of(context).cardColor);

    final borderColor = hasWarning
        ? (isDark ? AppColors.warningAccent : provider.warningColor.withValues(alpha: 0.5))
        : (isPartialCash
            ? AppColors.pendingBorderSoft
            : AppColors.dividerLine(context, alpha: 0.2));

    final amountColor = hasWarning
        ? provider.getEffectiveWarningTextColor(isDark)
        : (item.isPartiallyPaid
            ? provider.getEffectivePartialTextColor(isDark)
            : provider.primaryColor);

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(
        color: cardBgColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: borderColor,
          width: hasWarning || isPartialCash ? 1.8 : 1.0,
        ),
        boxShadow: hasWarning
            ? [
                BoxShadow(
                  color: AppColors.warningBorder.withValues(alpha: 0.2),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ]
            : (isPartialCash
                ? [
                    BoxShadow(
                      color: AppColors.pendingBorderSoft.withValues(alpha: 0.25),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null),
      ),
      child: InkWell(
        onTap: onView,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: EdgeInsets.all(isMobileCard ? 12 : 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildTopRow(context, provider, auth, hasWarning, isDark, isMobileCard),
              const SizedBox(height: 12),
              _buildBodyAmounts(context, provider, amountColor, isMobileCard),
              if (!isCash && item.chequeDetails != null) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: AppColors.dividerLine(context, alpha: 0.08),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.account_balance, size: 14, color: AppColors.grey),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Cheque No: ${item.chequeDetails!.chequeNo} • Bank: ${item.chequeDetails!.bankName} • Date: ${Formatters.date(item.chequeDetails!.chequeDate)}',
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTopRow(
    BuildContext context,
    ChallanProvider provider,
    AuthProvider auth,
    bool hasWarning,
    bool isDark,
    bool isMobileCard,
  ) {
    final badgePill = Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: hasWarning
            ? provider.getEffectiveWarningTextColor(isDark).withValues(alpha: 0.15)
            : provider.primaryColor.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        '# ${item.challanNo}',
        style: TextStyle(
          fontWeight: FontWeight.bold,
          fontSize: isMobileCard ? 13.5 : 14,
          color: hasWarning ? provider.getEffectiveWarningTextColor(isDark) : provider.primaryColor,
        ),
      ),
    );

    final designText = item.items.length > 1
        ? (item.designNo.isNotEmpty
            ? '🎨 ${item.designNo} (+${item.items.length - 1})'
            : '📦 ${item.items.length} Items')
        : (item.designNo.isNotEmpty ? '🎨 ${item.designNo}' : '');

    final designBadge = designText.isNotEmpty
        ? Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: AppColors.designBlue.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(6),
              border: Border.all(color: AppColors.designBlue.withValues(alpha: 0.3)),
            ),
            child: Text(
              designText,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: AppColors.designBlue,
              ),
            ),
          )
        : null;

    if (isMobileCard) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [badgePill, ?designBadge],
                ),
              ),
              PopupMenuButton<String>(
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
                icon: const Icon(Icons.more_vert, size: 20),
                tooltip: 'Challan Actions',
                onSelected: (val) {
                  if (val == 'print') onPrint();
                  if (val == 'view') onView();
                  if (val == 'edit') onEdit();
                  if (val == 'delete') onDelete();
                },
                itemBuilder: (ctx) => [
                  if (auth.canPrintInvoice)
                    PopupMenuItem(
                      value: 'print',
                      child: Row(
                        children: [
                          Icon(Icons.receipt_long_outlined, size: 18, color: AppColors.primary),
                          const SizedBox(width: 10),
                          const Text(AppStrings.printInvoice),
                        ],
                      ),
                    ),
                  const PopupMenuItem(
                    value: 'view',
                    child: Row(
                      children: [
                        Icon(Icons.visibility_outlined, size: 18),
                        SizedBox(width: 10),
                        Text(AppStrings.viewFullDetails),
                      ],
                    ),
                  ),
                  if (auth.canEditChallan)
                    const PopupMenuItem(
                      value: 'edit',
                      child: Row(
                        children: [
                          Icon(Icons.edit_outlined, size: 18),
                          SizedBox(width: 10),
                          Text(AppStrings.editEntry),
                        ],
                      ),
                    ),
                  if (auth.canDelete)
                    const PopupMenuItem(
                      value: 'delete',
                      child: Row(
                        children: [
                          Icon(Icons.delete_outline, size: 18, color: AppColors.warningText),
                          SizedBox(width: 10),
                          Text(AppStrings.moveToRecycleBin, style: TextStyle(color: AppColors.warningText)),
                        ],
                      ),
                    ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 10,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.calendar_today, size: 13, color: AppColors.grey),
                  const SizedBox(width: 5),
                  Text(Formatters.date(item.date), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5)),
                ],
              ),
              ChallanStatusBadge(item: item),
            ],
          ),
        ],
      );
    }

    return Row(
      children: [
        Expanded(
          child: Wrap(
            spacing: 12,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              badgePill,
              ?designBadge,
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.calendar_today, size: 14, color: AppColors.grey),
                  const SizedBox(width: 6),
                  Text(Formatters.date(item.date), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                ],
              ),
              ChallanStatusBadge(item: item),
            ],
          ),
        ),
        const SizedBox(width: 8),
        if (auth.canPrintInvoice)
          IconButton(
            icon: Icon(Icons.receipt_long_outlined, size: 18, color: AppColors.primary),
            tooltip: AppStrings.printInvoice,
            onPressed: onPrint,
          ),
        IconButton(
          icon: const Icon(Icons.visibility_outlined, size: 18),
          tooltip: AppStrings.viewFullDetails,
          onPressed: onView,
        ),
        if (auth.canEditChallan)
          IconButton(
            icon: const Icon(Icons.edit_outlined, size: 18),
            tooltip: AppStrings.editEntry,
            onPressed: onEdit,
          ),
        if (auth.canDelete)
          IconButton(
            icon: const Icon(Icons.delete_outline, size: 18, color: AppColors.warningText),
            tooltip: AppStrings.delete,
            onPressed: onDelete,
          ),
      ],
    );
  }

  Widget _buildBodyAmounts(
    BuildContext context,
    ChallanProvider provider,
    Color amountColor,
    bool isMobileCard,
  ) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final labelStyle = const TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: AppColors.grey);

    if (isMobileCard) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (showPartyName) ...[
            Text('PARTY', style: labelStyle),
            const SizedBox(height: 2),
            Text(
              provider.formatCasedText(item.partyName),
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
              overflow: TextOverflow.ellipsis,
            ),
          ],
          if (item.notes.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              item.notes,
              style: TextStyle(fontSize: 11.5, color: AppColors.mutedBodyText(context, alpha: 0.8)),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(AppStrings.colChallanAmt, style: labelStyle),
                    const SizedBox(height: 2),
                    Text(
                      Formatters.currency(item.challanAmount),
                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              if (item.gstBillNo.isNotEmpty)
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Text('GST BILL', style: labelStyle),
                      const SizedBox(height: 2),
                      Text(
                        '${item.gstBillNo} (${Formatters.currency(item.gstAmount)})',
                        style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w500),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text('FINAL AMOUNT', style: labelStyle),
                    const SizedBox(height: 2),
                    Text(
                      Formatters.currency(item.finalAmount),
                      style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: amountColor),
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (item.isPartiallyPaid)
                      Text(
                        'Paid: ${Formatters.currency(item.paidAmount)} • Due: ${Formatters.currency(item.remainingAmount)}',
                        textAlign: TextAlign.right,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.bold,
                          color: provider.getEffectivePartialTextColor(isDark),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ],
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (showPartyName)
          Expanded(
            flex: 4,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('PARTY', style: labelStyle),
                const SizedBox(height: 2),
                Text(
                  provider.formatCasedText(item.partyName),
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  overflow: TextOverflow.ellipsis,
                ),
                if (item.notes.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    item.notes,
                    style: TextStyle(fontSize: 12, color: AppColors.mutedBodyText(context, alpha: 0.8)),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ],
            ),
          )
        else
          Expanded(
            flex: 3,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(AppStrings.colNotesRemarks, style: labelStyle),
                const SizedBox(height: 2),
                Text(
                  item.notes.isNotEmpty ? item.notes : '-',
                  style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        Expanded(
          flex: 2,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(AppStrings.colChallanAmt, style: labelStyle),
              const SizedBox(height: 2),
              Text(
                Formatters.currency(item.challanAmount),
                style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
              ),
            ],
          ),
        ),
        Expanded(
          flex: 3,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(AppStrings.colGstBillAmt, style: labelStyle),
              const SizedBox(height: 2),
              Text(
                item.gstBillNo.isNotEmpty
                    ? '${item.gstBillNo} (${Formatters.currency(item.gstAmount)})'
                    : 'No GST Bill',
                style: TextStyle(
                  fontSize: 13,
                  color: item.gstBillNo.isNotEmpty ? null : AppColors.grey,
                  fontWeight: FontWeight.w500,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
        Expanded(
          flex: 3,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text('FINAL AMOUNT', style: labelStyle),
              const SizedBox(height: 2),
              Text(
                Formatters.currency(item.finalAmount),
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: amountColor),
              ),
              if (item.isPartiallyPaid) ...[
                const SizedBox(height: 2),
                Text(
                  'Paid: ${Formatters.currency(item.paidAmount)} • Due: ${Formatters.currency(item.remainingAmount)}',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: provider.getEffectivePartialTextColor(isDark),
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

