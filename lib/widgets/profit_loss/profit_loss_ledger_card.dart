import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../models/income_expense_entry.dart';
import '../../theme/app_colors.dart';
import '../../utils/formatters.dart';
import '../common/app_ui.dart';
import '../selectable_table_row.dart';
import '../table_pagination_footer.dart';

/// Shared Expenses / Income Ledger Column Card used side-by-side in NetProfitLossView.
class ProfitLossLedgerCard extends StatelessWidget {
  final EntryType type;
  final List<IncomeExpenseEntry> entries;
  final double totalAmount;
  final int currentPage;
  final int pageSize;
  final int? selectedIndex;
  final ValueChanged<int> onPageChanged;
  final ValueChanged<int> onPageSizeChanged;
  final ValueChanged<int> onSelectIndex;
  final VoidCallback onAdd;
  final ValueChanged<IncomeExpenseEntry> onEdit;
  final ValueChanged<IncomeExpenseEntry> onDelete;
  final ValueChanged<IncomeExpenseEntry> onOpenNote;

  const ProfitLossLedgerCard({
    super.key,
    required this.type,
    required this.entries,
    required this.totalAmount,
    required this.currentPage,
    required this.pageSize,
    required this.selectedIndex,
    required this.onPageChanged,
    required this.onPageSizeChanged,
    required this.onSelectIndex,
    required this.onAdd,
    required this.onEdit,
    required this.onDelete,
    required this.onOpenNote,
  });

  @override
  Widget build(BuildContext context) {
    final isExpense = type == EntryType.expense;
    final accentColor = isExpense ? AppColors.warningAccent : AppColors.cashInGreen;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isMobile = MediaQuery.of(context).size.width < 850;
    final dateFormat = DateFormat('dd MMM yyyy');

    final totalCount = entries.length;
    final effSize = pageSize <= 0 ? totalCount : pageSize;
    final totalPages = totalCount == 0 ? 1 : (totalCount / effSize).ceil();
    final safePage = currentPage.clamp(0, totalPages - 1);
    final startIdx = safePage * effSize;
    final endIdx = (startIdx + effSize).clamp(0, totalCount);
    final pageItems = (pageSize <= 0 || totalCount <= pageSize)
        ? entries
        : entries.sublist(startIdx, endIdx);

    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: accentColor.withValues(alpha: 0.3), width: 1.5),
      ),
      elevation: isDark ? 0 : 1,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: accentColor.withValues(alpha: 0.08),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(14)),
              border: Border(bottom: BorderSide(color: accentColor.withValues(alpha: 0.2))),
            ),
            child: Row(
              children: [
                Icon(
                  isExpense ? Icons.arrow_upward : Icons.arrow_downward,
                  color: accentColor,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isExpense ? 'Expenses' : 'Income',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: accentColor),
                      ),
                      Text(
                        isExpense ? 'Operating Costs' : 'Collections & Other Income',
                        style: const TextStyle(fontSize: 11, color: AppColors.grey),
                      ),
                    ],
                  ),
                ),
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: accentColor,
                    foregroundColor: AppColors.white,
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  ),
                  icon: const Icon(Icons.add, size: 14),
                  label: const Text('Add', style: TextStyle(fontSize: 12)),
                  onPressed: onAdd,
                ),
              ],
            ),
          ),
          if (!isMobile) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              color: AppColors.tableHeaderBg(isDark),
              child: const Row(
                children: [
                  SizedBox(width: 32, child: Text('#', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                  Expanded(
                    flex: 3,
                    child: Text('Particulars / Details', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                  ),
                  Expanded(flex: 2, child: Text('Date', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                  Expanded(
                    flex: 2,
                    child: Padding(
                      padding: EdgeInsets.only(right: 8),
                      child: Text('Amount (₹)', textAlign: TextAlign.right, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                    ),
                  ),
                  SizedBox(
                    width: 54,
                    child: Center(child: Text('More', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12))),
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
          ],
          if (entries.isEmpty)
            Padding(
              padding: const EdgeInsets.all(32),
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      isExpense ? Icons.receipt_outlined : Icons.account_balance_wallet_outlined,
                      size: 36,
                      color: AppColors.grey.withValues(alpha: 0.6),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      isExpense
                          ? 'No expenses recorded for this period.'
                          : 'No income recorded for this period.',
                      style: const TextStyle(color: AppColors.grey, fontSize: 12.5),
                    ),
                  ],
                ),
              ),
            )
          else ...[
            KeyboardTableNavigator(
              itemCount: pageItems.length,
              selectedIndex: selectedIndex,
              onSelectIndex: onSelectIndex,
              onActivateIndex: (idx) {
                final item = pageItems[idx];
                if (!item.id.startsWith('challan_') && !item.id.startsWith('party_inc_')) {
                  onEdit(item);
                }
              },
              child: Column(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(pageItems.length, (index) {
            final itemWidget = Builder(
              builder: (context) {
                  final e = pageItems[index];
                  final isPartyCollection = e.id.startsWith('party_inc_') || e.id.startsWith('challan_');

                  if (isMobile) {
                    return _buildMobileRow(
                      context,
                      index: startIdx + index,
                      entry: e,
                      isPartyCollection: isPartyCollection,
                      accentColor: accentColor,
                      isDark: isDark,
                      isExpense: isExpense,
                      dateFormat: dateFormat,
                    );
                  }

                  return SelectableTableRowBox(
                    isSelected: selectedIndex == index,
                    baseColor: AppColors.transparent,
                    onTap: () => onSelectIndex(index),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                      child: Row(
                        children: [
                          SizedBox(
                            width: 32,
                            child: Text(
                              '${startIdx + index + 1}',
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                            ),
                          ),
                          Expanded(
                            flex: 3,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  e.particular,
                                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                                  overflow: TextOverflow.ellipsis,
                                ),
                                Text(
                                  isPartyCollection ? 'Party Payment' : e.category,
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    color: isPartyCollection ? accentColor.withValues(alpha: 0.85) : AppColors.grey,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                                if (!isPartyCollection && e.notes.trim().isNotEmpty)
                                  _NotePreviewLink(
                                    note: e.notes.trim(),
                                    isDark: isDark,
                                    onTap: () => onOpenNote(e),
                                  ),
                              ],
                            ),
                          ),
                          Expanded(
                            flex: 2,
                            child: Text(
                              isPartyCollection ? 'Ledger Total' : dateFormat.format(e.date),
                              style: const TextStyle(fontSize: 11.5, color: AppColors.grey),
                            ),
                          ),
                          Expanded(
                            flex: 2,
                            child: AppTableAmountCell(
                              padding: const EdgeInsets.only(right: 8),
                              text: Formatters.currency(e.amount),
                              fontSize: 13.5,
                              fontWeight: FontWeight.bold,
                              color: accentColor,
                            ),
                          ),
                          SizedBox(
                            width: 54,
                            child: Center(
                              child: isPartyCollection
                                  ? const Tooltip(
                                      message: 'Auto-synced from Party Challans',
                                      child: Icon(Icons.link, size: 16, color: AppColors.grey),
                                    )
                                  : _buildRowMenu(e, isExpense),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
            );
            if (index == 0) return itemWidget;
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [const Divider(height: 1), itemWidget],
            );
          }),
        ),
            ),
            TablePaginationFooter(
              totalCount: totalCount,
              currentPage: safePage,
              pageSize: pageSize,
              onPageChanged: onPageChanged,
              onPageSizeChanged: onPageSizeChanged,
            ),
          ],
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: accentColor.withValues(alpha: isDark ? 0.12 : 0.08),
              borderRadius: const BorderRadius.vertical(bottom: Radius.circular(14)),
              border: Border(top: BorderSide(color: accentColor.withValues(alpha: 0.35), width: 1.5)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Icon(
                        isExpense ? Icons.receipt_long_outlined : Icons.account_balance_wallet_outlined,
                        size: 18,
                        color: accentColor,
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          isExpense ? 'Total Expenses' : 'Total Income',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.5, color: accentColor),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                    decoration: BoxDecoration(
                      color: accentColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: accentColor.withValues(alpha: 0.3)),
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        Formatters.currency(totalAmount),
                        maxLines: 1,
                        softWrap: false,
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: accentColor),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMobileRow(
    BuildContext context, {
    required int index,
    required IncomeExpenseEntry entry,
    required bool isPartyCollection,
    required Color accentColor,
    required bool isDark,
    required bool isExpense,
    required DateFormat dateFormat,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          Container(
            width: 26,
            height: 26,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: accentColor.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              '${index + 1}',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 11, color: accentColor),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.particular,
                  style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  isPartyCollection
                      ? 'Party Payment'
                      : '${entry.category} • ${dateFormat.format(entry.date)}',
                  style: TextStyle(
                    fontSize: 11,
                    color: isPartyCollection ? accentColor.withValues(alpha: 0.85) : AppColors.grey,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (!isPartyCollection && entry.notes.trim().isNotEmpty)
                  _NotePreviewLink(
                    note: entry.notes.trim(),
                    isDark: isDark,
                    onTap: () => onOpenNote(entry),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            Formatters.currency(entry.amount),
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: accentColor),
          ),
          if (!isPartyCollection) _buildRowMenu(entry, isExpense),
        ],
      ),
    );
  }

  Widget _buildRowMenu(IncomeExpenseEntry entry, bool isExpense) {
    return PopupMenuButton<String>(
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
      icon: const Icon(Icons.more_vert, size: 18),
      tooltip: 'More Actions',
      onSelected: (val) {
        if (val == 'note') onOpenNote(entry);
        if (val == 'edit') onEdit(entry);
        if (val == 'delete') onDelete(entry);
      },
      itemBuilder: (_) => [
        PopupMenuItem(
          value: 'note',
          child: Row(
            children: [
              Icon(
                entry.notes.trim().isNotEmpty ? Icons.note_alt : Icons.note_alt_outlined,
                size: 18,
                color: AppColors.amberAccent,
              ),
              const SizedBox(width: 10),
              Text(entry.notes.trim().isNotEmpty ? 'View / Edit Note' : 'Add Note'),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'edit',
          child: Row(
            children: [
              const Icon(Icons.edit_outlined, size: 18),
              const SizedBox(width: 10),
              Text(isExpense ? 'Edit Expense' : 'Edit Income'),
            ],
          ),
        ),
        const PopupMenuItem(
          value: 'delete',
          child: Row(
            children: [
              Icon(Icons.delete_outline, size: 18, color: AppColors.warningAccent),
              SizedBox(width: 10),
              Text('Delete', style: TextStyle(color: AppColors.warningAccent)),
            ],
          ),
        ),
      ],
    );
  }
}

class _NotePreviewLink extends StatelessWidget {
  final String note;
  final bool isDark;
  final VoidCallback onTap;

  const _NotePreviewLink({
    required this.note,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 2),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.sticky_note_2_outlined, size: 11, color: AppColors.amberHighlight),
            const SizedBox(width: 3),
            Flexible(
              child: Text(
                note,
                style: TextStyle(
                  fontSize: 10.5,
                  color: isDark ? AppColors.pendingTextDark : AppColors.pendingText,
                  fontStyle: FontStyle.italic,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

