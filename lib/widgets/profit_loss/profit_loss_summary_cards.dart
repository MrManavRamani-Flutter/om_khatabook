import 'package:flutter/material.dart';
import '../../providers/challan_provider.dart';
import '../../theme/app_colors.dart';
import '../../utils/formatters.dart';

/// Top 3 KPI Summary Cards for Net Profit & Loss (Total Income, Total Expenses, Net Result).
class ProfitLossSummaryCards extends StatelessWidget {
  final ProfitLossCalculation calc;

  const ProfitLossSummaryCards({super.key, required this.calc});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isMobile = MediaQuery.of(context).size.width < 850;
    final netColor = calc.isProfit ? AppColors.cashInGreen : AppColors.warningAccent;

    return LayoutBuilder(
      builder: (context, constraints) {
        final cardWidth = isMobile ? constraints.maxWidth : (constraints.maxWidth - 24) / 3;
        return Wrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            _buildStatCard(
              width: cardWidth,
              isDark: isDark,
              title: 'TOTAL INCOME',
              amount: Formatters.currency(calc.totalIncome),
              subtitle:
                  '${calc.incomes.length} Incomes • Pending: ${Formatters.currency(calc.totalChallanPending)}',
              color: AppColors.cashInGreen,
              icon: Icons.arrow_downward,
            ),
            _buildStatCard(
              width: cardWidth,
              isDark: isDark,
              title: 'TOTAL EXPENSES',
              amount: Formatters.currency(calc.totalExpenses),
              subtitle: '${calc.expenses.length} Expenses',
              color: AppColors.warningAccent,
              icon: Icons.arrow_upward,
            ),
            SizedBox(
              width: cardWidth,
              child: Card(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(color: netColor, width: 2),
                ),
                elevation: isDark ? 0 : 2,
                color: calc.isProfit
                    ? (isDark ? AppColors.cashInGreen.withValues(alpha: 0.1) : AppColors.cashInBgLight)
                    : (isDark ? AppColors.warningAccent.withValues(alpha: 0.1) : AppColors.warningBgLight),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: netColor.withValues(alpha: 0.2),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          calc.isProfit ? Icons.trending_up : Icons.trending_down,
                          color: netColor,
                          size: 24,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              calc.isProfit ? 'NET PROFIT' : 'NET LOSS',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.bold,
                                color: netColor,
                                letterSpacing: 0.3,
                              ),
                            ),
                            const SizedBox(height: 4),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                (calc.isProfit ? '+ ' : '- ') + Formatters.currency(calc.netAmount),
                                style: TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.bold,
                                  color: netColor,
                                ),
                              ),
                            ),
                            Text(
                              calc.isProfit ? 'Surplus (Profit)' : 'Deficit (Loss)',
                              style: TextStyle(
                                fontSize: 11,
                                color: calc.isProfit ? AppColors.cashInGreen : AppColors.warningText,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildStatCard({
    required double width,
    required bool isDark,
    required String title,
    required String amount,
    required String subtitle,
    required Color color,
    required IconData icon,
  }) {
    return SizedBox(
      width: width,
      child: Card(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: color.withValues(alpha: 0.2), width: 1.5),
        ),
        elevation: isDark ? 0 : 1,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: color, size: 24),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.bold,
                        color: color,
                        letterSpacing: 0.3,
                      ),
                    ),
                    const SizedBox(height: 4),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        amount,
                        style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: color),
                      ),
                    ),
                    Text(subtitle, style: const TextStyle(fontSize: 11, color: AppColors.grey)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

