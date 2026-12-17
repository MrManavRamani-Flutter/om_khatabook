import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../constants/app_strings.dart';
import '../../models/challan_entry.dart';
import '../../providers/challan_provider.dart';
import '../../theme/app_colors.dart';
import '../../utils/formatters.dart';

/// Standardized Challan payment status pill badge (Cash Paid / Partial / Unpaid / Overdue / Cheque).
class ChallanStatusBadge extends StatelessWidget {
  final ChallanEntry item;
  final bool compact;

  const ChallanStatusBadge({
    super.key,
    required this.item,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ChallanProvider>();
    if (item.paymentOption == PaymentOption.cash) {
      if (item.isPartiallyPaid) {
        return Container(
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 6 : 8,
            vertical: compact ? 2 : 3,
          ),
          decoration: BoxDecoration(
            color: AppColors.pendingBgLight,
            borderRadius: BorderRadius.circular(5),
            border: Border.all(color: provider.partialColor.withValues(alpha: 0.4)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.pie_chart, size: 11, color: provider.partialColor),
              const SizedBox(width: 4),
              Text(
                compact
                    ? AppStrings.statusPartial
                    : 'PARTIAL: PAID ${Formatters.currency(item.paidAmount)} • DUE ${Formatters.currency(item.remainingAmount)}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.bold,
                  color: provider.partialColor,
                ),
              ),
            ],
          ),
        );
      } else if (item.isCashPaid) {
        return Container(
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 6 : 8,
            vertical: compact ? 2 : 3,
          ),
          decoration: BoxDecoration(
            color: provider.successColor.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(5),
            border: Border.all(color: provider.successColor.withValues(alpha: 0.4)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.check, size: 11, color: provider.successColor),
              const SizedBox(width: 3),
              Text(
                compact ? AppStrings.statusPaid : 'CASH PAID',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.bold,
                  color: provider.successColor,
                ),
              ),
            ],
          ),
        );
      } else {
        final isOverdue = item.isPaymentOverdue;
        return Container(
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 6 : 8,
            vertical: compact ? 2 : 3,
          ),
          decoration: BoxDecoration(
            color: isOverdue ? AppColors.overdueRed : provider.warningColor,
            borderRadius: BorderRadius.circular(5),
            border: isOverdue ? Border.all(color: AppColors.overdueBorderSoft, width: 1) : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                isOverdue ? Icons.error_outline : Icons.warning_amber_rounded,
                size: 11,
                color: AppColors.white,
              ),
              const SizedBox(width: 3),
              Text(
                isOverdue
                    ? (compact ? 'OVERDUE' : 'OVERDUE (${item.daysUntilPaymentDue!.abs()}d)')
                    : (compact ? 'UNPAID' : AppStrings.unpaidCashAlert),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.bold,
                  color: AppColors.white,
                ),
              ),
            ],
          ),
        );
      }
    }

    final status = item.chequeDetails?.status ?? ChequeStatus.pending;
    final (Color bg, Color text, Color border, IconData icon, String label) = switch (status) {
      ChequeStatus.cleared => (
          AppColors.successBgLight,
          AppColors.successText,
          AppColors.successBorder,
          Icons.check_circle,
          compact ? AppStrings.statusCleared : 'CHEQUE: CLEARED',
        ),
      ChequeStatus.bounced => (
          AppColors.warningText,
          AppColors.white,
          AppColors.warningBorder,
          Icons.cancel,
          compact ? AppStrings.statusBounced : 'CHEQUE: BOUNCED',
        ),
      ChequeStatus.pending => (
          AppColors.pendingBgLight,
          AppColors.pendingText,
          AppColors.pendingBorder,
          Icons.hourglass_top,
          compact ? AppStrings.statusPending : 'CHEQUE: PENDING CLEARANCE',
        ),
    };

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 6 : 8,
        vertical: compact ? 2 : 3,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11, color: text),
          const SizedBox(width: 3),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.bold,
              color: text,
            ),
          ),
        ],
      ),
    );
  }
}

