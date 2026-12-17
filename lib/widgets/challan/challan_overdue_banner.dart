import 'package:flutter/material.dart';
import '../../models/challan_entry.dart';
import '../../theme/app_colors.dart';
import '../../utils/formatters.dart';

/// Shared collapsible overdue payment alert banner with direct 1-click edit chips.
class ChallanOverdueBanner extends StatelessWidget {
  final List<ChallanEntry> overdueList;
  final double overdueTotal;
  final bool isExpanded;
  final bool isOverdueFilterActive;
  final VoidCallback onToggleExpanded;
  final VoidCallback onToggleOverdueFilter;
  final ValueChanged<ChallanEntry> onEditChallan;

  const ChallanOverdueBanner({
    super.key,
    required this.overdueList,
    required this.overdueTotal,
    required this.isExpanded,
    required this.isOverdueFilterActive,
    required this.onToggleExpanded,
    required this.onToggleOverdueFilter,
    required this.onEditChallan,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isMobile = MediaQuery.of(context).size.width < 768;
    final overdueCount = overdueList.length;
    final subColor =
        isDark ? AppColors.overdueBorderSoft : AppColors.overdueDarkBannerText;

    return Container(
      padding: EdgeInsets.all(isMobile ? 12 : 16),
      decoration: BoxDecoration(
        color: isDark ? AppColors.warningSoftBgDark : AppColors.warningSoftBgLight,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.overdueBorder, width: 1.5),
        boxShadow: [
          BoxShadow(
            color: AppColors.overdueBorder.withValues(alpha: isDark ? 0.3 : 0.08),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.overdueBorder.withValues(alpha: 0.15),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.warning_amber_rounded,
                  color: AppColors.overdueRed,
                  size: 22,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            'PAYMENT OVERDUE ALERT 🚨',
                            style: TextStyle(
                              fontSize: isMobile ? 13 : 15,
                              fontWeight: FontWeight.bold,
                              color: AppColors.overdueRed,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: AppColors.overdueRed,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            '$overdueCount Overdue',
                            style: const TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.bold,
                              color: AppColors.white,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Total Overdue: ${Formatters.currency(overdueTotal)} • Payment promise date exceeded. Click entry to enter cash or cheque clearance details.',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: subColor,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              if (!isMobile) ...[
                TextButton.icon(
                  onPressed: onToggleExpanded,
                  icon: Icon(
                    isExpanded ? Icons.expand_less : Icons.expand_more,
                    size: 16,
                    color: subColor,
                  ),
                  label: Text(
                    isExpanded ? 'Hide' : 'Show Details',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: subColor,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.overdueRed,
                    foregroundColor: AppColors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  ),
                  icon: Icon(
                    isOverdueFilterActive ? Icons.filter_list_off : Icons.filter_list,
                    size: 16,
                  ),
                  label: Text(isOverdueFilterActive ? 'Show All' : 'Filter Overdue'),
                  onPressed: onToggleOverdueFilter,
                ),
              ],
            ],
          ),
          if (isMobile) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.overdueRed,
                      foregroundColor: AppColors.white,
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                    icon: Icon(
                      isOverdueFilterActive ? Icons.filter_list_off : Icons.filter_list,
                      size: 16,
                    ),
                    label: Text(
                      isOverdueFilterActive ? 'Show All' : 'Filter Overdue ($overdueCount)',
                    ),
                    onPressed: onToggleOverdueFilter,
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: onToggleExpanded,
                  child: Text(isExpanded ? 'Hide' : 'Details'),
                ),
              ],
            ),
          ],
          if (isExpanded) ...[
            const SizedBox(height: 10),
            const Divider(height: 1, color: AppColors.overdueBorderSoft),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: overdueList.take(6).map((item) {
                return ActionChip(
                  visualDensity: VisualDensity.compact,
                  backgroundColor: isDark ? AppColors.darkCard : AppColors.white,
                  side: BorderSide(color: AppColors.overdueRed.withValues(alpha: 0.5)),
                  avatar: const Icon(Icons.edit_note, size: 14, color: AppColors.overdueRed),
                  label: Text(
                    '#${item.challanNo} ${item.partyName} (${Formatters.currency(item.remainingAmount)}) • ${item.daysUntilPaymentDue!.abs()}d overdue',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: AppColors.overdueRed,
                    ),
                  ),
                  tooltip: 'Click to record Cash or Cheque payment for #${item.challanNo}',
                  onPressed: () => onEditChallan(item),
                );
              }).toList(),
            ),
          ],
        ],
      ),
    );
  }
}

