import 'package:flutter/material.dart';
import '../../models/cash_book_entry.dart';
import '../../theme/app_colors.dart';
import '../../utils/formatters.dart';
import '../common/app_ui.dart';

/// Side-by-side Cash Book Ledger Column (Green Cash In / Red Cash Out).
class CashBookColumnCard extends StatelessWidget {
  final String title;
  final Color color;
  final List<CashBookEntry> entries;
  final double total;
  final ValueChanged<CashBookEntry> onView;
  final ValueChanged<CashBookEntry> onEdit;
  final ValueChanged<CashBookEntry> onDelete;

  const CashBookColumnCard({
    super.key,
    required this.title,
    required this.color,
    required this.entries,
    required this.total,
    required this.onView,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            color: color.withValues(alpha: 0.12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  title,
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12.5, color: color),
                ),
                Text(
                  Formatters.currency(total),
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5, color: color),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: AppColors.dividerLine(context, alpha: 0.2))),
            ),
            child: const Row(
              children: [
                Expanded(flex: 2, child: AppTableHeaderCell('DATE')),
                Expanded(flex: 4, child: AppTableHeaderCell('DESCRIPTION')),
                Expanded(
                  flex: 2,
                  child: AppTableHeaderCell('AMOUNT', alignment: Alignment.centerRight),
                ),
                SizedBox(
                  width: 84,
                  child: AppTableHeaderCell('ACTIONS', alignment: Alignment.centerRight),
                ),
              ],
            ),
          ),
          if (entries.isEmpty)
            Padding(
              padding: const EdgeInsets.all(24),
              child: Center(
                child: Text(
                  'No entries yet. Click + to add.',
                  style: TextStyle(color: AppColors.mutedBodyText(context, alpha: 0.6)),
                ),
              ),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: entries.length,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (context, index) {
                final item = entries[index];
                return InkWell(
                  onTap: () => onView(item),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    child: Row(
                      children: [
                        Expanded(
                          flex: 2,
                          child: Text(Formatters.shortDate(item.date), style: const TextStyle(fontSize: 12)),
                        ),
                        Expanded(
                          flex: 4,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.description,
                                style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                                overflow: TextOverflow.ellipsis,
                              ),
                              if (item.notes.isNotEmpty)
                                Text(
                                  item.notes,
                                  style: const TextStyle(fontSize: 10.5, color: AppColors.grey),
                                  overflow: TextOverflow.ellipsis,
                                ),
                            ],
                          ),
                        ),
                        Expanded(
                          flex: 2,
                          child: AppTableAmountCell(
                            padding: EdgeInsets.zero,
                            text: Formatters.currency(item.amount),
                            fontSize: 12.5,
                            fontWeight: FontWeight.bold,
                            color: color,
                          ),
                        ),
                        SizedBox(
                          width: 84,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              IconButton(
                                tooltip: 'View',
                                icon: const Icon(Icons.visibility_outlined, size: 16),
                                constraints: const BoxConstraints(),
                                padding: const EdgeInsets.all(4),
                                onPressed: () => onView(item),
                              ),
                              IconButton(
                                tooltip: 'Edit',
                                icon: const Icon(Icons.edit_outlined, size: 16),
                                constraints: const BoxConstraints(),
                                padding: const EdgeInsets.all(4),
                                onPressed: () => onEdit(item),
                              ),
                              IconButton(
                                tooltip: 'Delete',
                                icon: const Icon(Icons.delete_outline, size: 16, color: AppColors.warningText),
                                constraints: const BoxConstraints(),
                                padding: const EdgeInsets.all(4),
                                onPressed: () => onDelete(item),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}

