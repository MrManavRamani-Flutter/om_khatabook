import 'package:flutter/material.dart';
import '../../models/challan_entry.dart';
import '../../theme/app_colors.dart';
import '../../utils/formatters.dart';

/// Compact expandable alert banner for Pending Cheques (due today/tomorrow/overdue)
/// and Bounced Cheques, with 1-click Cleared / Bounced actions.
class ChallanChequeAlertBanner extends StatelessWidget {
  final List<ChallanEntry> allChallans;
  final bool isExpanded;
  final VoidCallback onToggleExpand;
  final VoidCallback onFilterBounced;
  final ValueChanged<ChallanEntry> onMarkCleared;
  final ValueChanged<ChallanEntry> onMarkBounced;

  const ChallanChequeAlertBanner({
    super.key,
    required this.allChallans,
    required this.isExpanded,
    required this.onToggleExpand,
    required this.onFilterBounced,
    required this.onMarkCleared,
    required this.onMarkBounced,
  });

  static List<ChallanEntry> findAlertCheques(List<ChallanEntry> challans) {
    final now = DateTime.now();
    final tomorrowEnd = DateTime(now.year, now.month, now.day + 1, 23, 59, 59);
    return challans.where((c) {
      if (c.paymentOption != PaymentOption.cheque || c.chequeDetails == null) {
        return false;
      }
      final chq = c.chequeDetails!;
      if (chq.status == ChequeStatus.bounced) return true;
      if (chq.status == ChequeStatus.pending &&
          !chq.chequeDate.isAfter(tomorrowEnd)) {
        return true;
      }
      return false;
    }).toList()
      ..sort((a, b) => a.chequeDetails!.chequeDate.compareTo(b.chequeDetails!.chequeDate));
  }

  @override
  Widget build(BuildContext context) {
    final alerts = findAlertCheques(allChallans);
    if (alerts.isEmpty) return const SizedBox.shrink();

    final bouncedCount =
        alerts.where((c) => c.chequeDetails?.status == ChequeStatus.bounced).length;
    final dueCount = alerts.length - bouncedCount;
    final totalAmt = alerts.fold<double>(
      0.0,
      (sum, c) => sum + (c.chequeDetails?.chequeAmount ?? c.finalAmount),
    );
    final accent = bouncedCount > 0 ? AppColors.warningText : AppColors.amberAccent;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: accent.withValues(alpha: 0.4)),
      ),
      child: Column(
        children: [
          InkWell(
            onTap: onToggleExpand,
            borderRadius: BorderRadius.circular(10),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              child: Row(
                children: [
                  Icon(Icons.account_balance_wallet_outlined, size: 18, color: accent),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Cheque Alert: '
                      '${dueCount > 0 ? "$dueCount Due/Today/Tomorrow" : ""}'
                      '${dueCount > 0 && bouncedCount > 0 ? " • " : ""}'
                      '${bouncedCount > 0 ? "$bouncedCount Bounced" : ""} '
                      '(${Formatters.currency(totalAmt)})',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.bold,
                        color: accent,
                      ),
                    ),
                  ),
                  if (bouncedCount > 0) ...[
                    TextButton(
                      onPressed: onFilterBounced,
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        minimumSize: Size.zero,
                      ),
                      child: Text(
                        'Filter Bounced',
                        style: TextStyle(fontSize: 11.5, color: accent, fontWeight: FontWeight.bold),
                      ),
                    ),
                    const SizedBox(width: 6),
                  ],
                  Icon(
                    isExpanded ? Icons.expand_less : Icons.expand_more,
                    size: 18,
                    color: accent,
                  ),
                ],
              ),
            ),
          ),
          if (isExpanded)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
              child: Column(
                children: alerts.take(8).map((c) {
                  final chq = c.chequeDetails!;
                  final isBounced = chq.status == ChequeStatus.bounced;
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            '#${c.challanNo} • ${c.partyName} • Chq ${chq.chequeNo} (${Formatters.shortDate(chq.chequeDate)}) — ${Formatters.currency(chq.chequeAmount)}',
                            style: TextStyle(
                              fontSize: 12,
                              color: isBounced ? AppColors.warningText : null,
                              fontWeight: FontWeight.w500,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        TextButton.icon(
                          onPressed: () => onMarkCleared(c),
                          icon: const Icon(Icons.check_circle_outline, size: 14, color: AppColors.cashInGreen),
                          label: const Text('Cleared', style: TextStyle(fontSize: 11.5, color: AppColors.cashInGreen)),
                          style: TextButton.styleFrom(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            minimumSize: Size.zero,
                          ),
                        ),
                        if (!isBounced)
                          TextButton.icon(
                            onPressed: () => onMarkBounced(c),
                            icon: const Icon(Icons.cancel_outlined, size: 14, color: AppColors.warningText),
                            label: const Text('Bounced', style: TextStyle(fontSize: 11.5, color: AppColors.warningText)),
                            style: TextButton.styleFrom(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                              minimumSize: Size.zero,
                            ),
                          ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),
        ],
      ),
    );
  }
}

