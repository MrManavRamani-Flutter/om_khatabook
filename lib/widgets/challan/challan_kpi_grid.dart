import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import '../../utils/formatters.dart';

/// Shared 4-card financial KPI grid used by both Challan Ledger and Party Ledger Detail.
class ChallanKpiGrid extends StatelessWidget {
  final double totalChallanAmount;
  final double totalPaidOrReceivedAmount;
  final String secondCardTitle;
  final double totalGstAmount;
  final double totalUnpaidAmount;
  final int unpaidCount;
  final String? firstCardSubtitle;

  const ChallanKpiGrid({
    super.key,
    required this.totalChallanAmount,
    required this.totalPaidOrReceivedAmount,
    this.secondCardTitle = 'TOTAL PAID AMOUNT',
    required this.totalGstAmount,
    required this.totalUnpaidAmount,
    required this.unpaidCount,
    this.firstCardSubtitle,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth > 900;
        final isNarrow = constraints.maxWidth < 600;
        final crossCount = isWide ? 4 : 2;

        return GridView.count(
          crossAxisCount: crossCount,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisSpacing: isNarrow ? 10 : 12,
          mainAxisSpacing: isNarrow ? 10 : 12,
          childAspectRatio: isWide ? 1.7 : (constraints.maxWidth < 450 ? 1.55 : 2.0),
          children: [
            _ChallanKpiTile(
              title: 'TOTAL CHALLAN AMOUNT',
              amount: Formatters.currency(totalChallanAmount),
              subtitle: firstCardSubtitle,
              icon: Icons.receipt_long,
              color: AppColors.primary,
              bgColor: AppColors.primary.withValues(alpha: 0.12),
            ),
            _ChallanKpiTile(
              title: secondCardTitle,
              amount: Formatters.currency(totalPaidOrReceivedAmount),
              icon: Icons.payments_outlined,
              color: AppColors.infoBlue,
              bgColor: AppColors.infoBlueBg,
            ),
            _ChallanKpiTile(
              title: 'TOTAL GST AMOUNT',
              amount: Formatters.currency(totalGstAmount),
              icon: Icons.calculate,
              color: AppColors.purpleAccent,
              bgColor: AppColors.purpleAccentBg,
            ),
            _ChallanKpiTile(
              title: 'UNPAID / WARNING',
              amount: Formatters.currency(totalUnpaidAmount),
              subtitle: '$unpaidCount Pending Action',
              icon: Icons.warning_rounded,
              color: AppColors.warningText,
              bgColor: AppColors.warningBgLight,
              isWarning: unpaidCount > 0,
            ),
          ],
        );
      },
    );
  }
}

class _ChallanKpiTile extends StatelessWidget {
  final String title;
  final String amount;
  final String? subtitle;
  final IconData icon;
  final Color color;
  final Color bgColor;
  final bool isWarning;

  const _ChallanKpiTile({
    required this.title,
    required this.amount,
    this.subtitle,
    required this.icon,
    required this.color,
    required this.bgColor,
    this.isWarning = false,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: isWarning ? AppColors.warningBorder : color.withValues(alpha: 0.25),
          width: isWarning ? 1.8 : 1.2,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: isWarning ? AppColors.warningText : AppColors.grey,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: bgColor,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(icon, size: 18, color: color),
                ),
              ],
            ),
            const SizedBox(height: 8),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                amount,
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
              ),
            ),
            if (subtitle != null) ...[
              const SizedBox(height: 2),
              Text(
                subtitle!,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: isWarning ? AppColors.warningText : AppColors.grey,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

