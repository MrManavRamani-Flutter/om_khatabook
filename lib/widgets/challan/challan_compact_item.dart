import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../constants/app_strings.dart';
import '../../models/challan_entry.dart';
import '../../providers/auth_provider.dart';
import '../../providers/challan_provider.dart';
import '../../theme/app_colors.dart';
import '../../utils/formatters.dart';
import 'challan_status_badge.dart';

/// Shared Compact List item for Challan Ledger and Party Ledger Detail.
class ChallanCompactItem extends StatelessWidget {
  final ChallanEntry item;
  final bool showPartyName;
  final VoidCallback onView;
  final VoidCallback onEdit;
  final VoidCallback onPrint;
  final VoidCallback onDelete;

  const ChallanCompactItem({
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
    final isCash = item.paymentOption == PaymentOption.cash;
    final isUnpaidCash = isCash && !item.isCashPaid && !item.isPartiallyPaid;
    final isPartialCash = isCash && item.isPartiallyPaid;
    final isBounced = !isCash && item.chequeDetails?.status == ChequeStatus.bounced;
    final hasWarning = isUnpaidCash || isBounced;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final dueAmt = isCash
        ? item.remainingAmount
        : (item.chequeDetails?.status != ChequeStatus.cleared ? item.finalAmount : 0.0);

    final rowBg = hasWarning
        ? (isDark ? AppColors.warningSoftBgDark : AppColors.warningSoftBgLight)
        : (isPartialCash
            ? (isDark ? AppColors.pendingSoftBgDark : AppColors.pendingSoftBgLight)
            : Theme.of(context).cardColor);

    final isMobileCompact = MediaQuery.of(context).size.width < 700;

    return Container(
      margin: const EdgeInsets.symmetric(vertical: 3),
      decoration: BoxDecoration(
        color: rowBg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: hasWarning
              ? AppColors.warningBorder
              : (isPartialCash ? AppColors.pendingBorderSoft : AppColors.dividerLine(context, alpha: 0.2)),
          width: hasWarning || isPartialCash ? 1.5 : 1.0,
        ),
      ),
      child: Material(
        color: AppColors.transparent,
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: onView,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: isMobileCompact
                ? Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                _ChallanNoPill(challanNo: item.challanNo, hasWarning: hasWarning, compact: true),
                                const SizedBox(width: 6),
                                Text(
                                  Formatters.shortDate(item.date),
                                  style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: AppColors.grey),
                                ),
                                if (item.items.length > 1) ...[
                                  const SizedBox(width: 6),
                                  Text(
                                    '• ${item.items.length} Items',
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.designBlue,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 3),
                            Text(
                              showPartyName
                                  ? provider.formatCasedText(item.partyName)
                                  : (item.notes.isNotEmpty ? item.notes : AppStrings.colChallanNo),
                              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            Formatters.currency(item.finalAmount),
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.bold,
                              color: hasWarning ? AppColors.warningText : AppColors.primary,
                            ),
                          ),
                          ChallanStatusBadge(item: item, compact: true),
                        ],
                      ),
                      const SizedBox(width: 6),
                      Icon(
                        Icons.chevron_right,
                        size: 18,
                        color: AppColors.mutedBodyText(context, alpha: 0.5),
                      ),
                    ],
                  )
                : Row(
                    children: [
                      _ChallanNoPill(challanNo: item.challanNo, hasWarning: hasWarning),
                      const SizedBox(width: 10),
                      Text(
                        Formatters.shortDate(item.date),
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w500),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          showPartyName
                              ? provider.formatCasedText(item.partyName)
                              : (item.notes.isNotEmpty ? item.notes : '-'),
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: showPartyName ? FontWeight.bold : FontWeight.w500,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 8),
                      ChallanStatusBadge(item: item, compact: true),
                      const SizedBox(width: 14),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            Formatters.currency(item.finalAmount),
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: hasWarning ? AppColors.warningText : AppColors.primary,
                            ),
                          ),
                          if (dueAmt > 0)
                            Text(
                              'Due: ${Formatters.currency(dueAmt)}',
                              style: const TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: AppColors.pendingText,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(width: 10),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (auth.canPrintInvoice)
                            _ActionIcon(
                              icon: Icons.receipt_long_outlined,
                              tooltip: AppStrings.printInvoice,
                              color: AppColors.primary,
                              onTap: onPrint,
                            ),
                          const SizedBox(width: 2),
                          _ActionIcon(
                            icon: Icons.visibility_outlined,
                            tooltip: AppStrings.viewFullDetails,
                            color: AppColors.mutedBodyText(context, alpha: 1.0),
                            onTap: onView,
                          ),
                          if (auth.canEditChallan) ...[
                            const SizedBox(width: 2),
                            _ActionIcon(
                              icon: Icons.edit_outlined,
                              tooltip: AppStrings.editEntry,
                              color: AppColors.primary,
                              onTap: onEdit,
                            ),
                          ],
                          if (auth.canDelete) ...[
                            const SizedBox(width: 2),
                            _ActionIcon(
                              icon: Icons.delete_outline,
                              tooltip: AppStrings.moveToBin,
                              color: AppColors.warningText,
                              onTap: onDelete,
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

class _ChallanNoPill extends StatelessWidget {
  final String challanNo;
  final bool hasWarning;
  final bool compact;

  const _ChallanNoPill({
    required this.challanNo,
    required this.hasWarning,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 6 : 8,
        vertical: compact ? 2 : 3,
      ),
      decoration: BoxDecoration(
        color: (hasWarning ? AppColors.warningText : AppColors.primary).withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        '#$challanNo',
        style: TextStyle(
          fontSize: compact ? 11 : 12,
          fontWeight: FontWeight.bold,
          color: hasWarning ? AppColors.warningText : AppColors.primary,
        ),
      ),
    );
  }
}

class _ActionIcon extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final Color? color;
  final VoidCallback onTap;

  const _ActionIcon({
    required this.icon,
    required this.tooltip,
    this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        borderRadius: BorderRadius.circular(4),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(5),
          child: Icon(icon, size: 15, color: color),
        ),
      ),
    );
  }
}

