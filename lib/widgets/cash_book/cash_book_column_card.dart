import 'package:flutter/material.dart';
import '../../models/cash_book_entry.dart';
import '../../theme/app_colors.dart';
import '../../utils/formatters.dart';
import '../common/app_ui.dart';
import '../google_drive/cloud_sync_record_icon.dart';

/// Side-by-side Cash Book Ledger Column (Green Cash In / Red Cash Out)
/// powered by [AppExcelDataGrid].
class CashBookColumnCard extends StatefulWidget {
  final String title;
  final Color color;
  final List<CashBookEntry> entries;
  final double total;
  final ValueChanged<CashBookEntry> onView;
  final ValueChanged<CashBookEntry> onEdit;
  final ValueChanged<CashBookEntry> onDelete;
  final ValueChanged<CashBookEntry>? onShare;

  const CashBookColumnCard({
    super.key,
    required this.title,
    required this.color,
    required this.entries,
    required this.total,
    required this.onView,
    required this.onEdit,
    required this.onDelete,
    this.onShare,
  });

  @override
  State<CashBookColumnCard> createState() => _CashBookColumnCardState();
}

class _CashBookColumnCardState extends State<CashBookColumnCard> {
  int _selectedIndex = -1;

  @override
  Widget build(BuildContext context) {
    final gridHeight = widget.entries.isEmpty
        ? 140.0
        : (widget.entries.length * 42.0 + 48.0).clamp(160.0, 480.0);

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            color: widget.color.withValues(alpha: 0.12),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  widget.title,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 12.5,
                    color: widget.color,
                  ),
                ),
                Text(
                  Formatters.currency(widget.total),
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13.5,
                    color: widget.color,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(
            height: gridHeight,
            child: AppExcelDataGrid<CashBookEntry>(
              persistenceKey: 'cashbook_entries_v1',
              fitToWidth: true,
              items: widget.entries,
              minWidth: 460,
              selectedIndex: _selectedIndex,
              onSelectIndex: (idx) => setState(() => _selectedIndex = idx),
              onActivate: widget.onView,
              onEdit: widget.onEdit,
              onDelete: widget.onDelete,
              emptyMessage: 'No entries yet. Click + to add.',
              columns: [
                AppExcelColumn<CashBookEntry>(
                  label: 'Date',
                  flex: 2,
                  cellBuilder: (_, item, _) => Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          Formatters.shortDate(item.date),
                          style: const TextStyle(fontSize: 12),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      CloudSyncRecordIcon(
                        recordId: item.id,
                        timestamp: item.createdAt,
                        size: 12,
                      ),
                    ],
                  ),
                ),
                AppExcelColumn<CashBookEntry>(
                  label: 'Description',
                  flex: 4,
                  cellBuilder: (_, item, _) => Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        item.description,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (item.notes.isNotEmpty)
                        Text(
                          item.notes,
                          style: const TextStyle(
                            fontSize: 10.5,
                            color: AppColors.grey,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                    ],
                  ),
                ),
                AppExcelColumn<CashBookEntry>(
                  label: 'Amount',
                  flex: 2,
                  align: TextAlign.right,
                  cellBuilder: (_, item, _) => AppTableAmountCell(
                    padding: EdgeInsets.zero,
                    text: Formatters.currency(item.amount),
                    fontSize: 12.5,
                    fontWeight: FontWeight.bold,
                    color: widget.color,
                  ),
                ),
                AppExcelColumn<CashBookEntry>(
                  label: 'Actions',
                  fixedWidth: 136,
                  align: TextAlign.right,
                  cellBuilder: (_, item, _) => Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (widget.onShare != null)
                        IconButton(
                          tooltip: 'Share (WhatsApp / Telegram / SMS)',
                          icon: const Icon(
                            Icons.share_outlined,
                            size: 16,
                            color: AppColors.cashInGreen,
                          ),
                          style: IconButton.styleFrom(
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            minimumSize: const Size(28, 28),
                            padding: const EdgeInsets.all(4),
                          ),
                          onPressed: () => widget.onShare!(item),
                        ),
                      IconButton(
                        tooltip: 'View',
                        icon: const Icon(Icons.visibility_outlined, size: 16),
                        style: IconButton.styleFrom(
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          minimumSize: const Size(28, 28),
                          padding: const EdgeInsets.all(4),
                        ),
                        onPressed: () => widget.onView(item),
                      ),
                      IconButton(
                        tooltip: 'Edit',
                        icon: const Icon(Icons.edit_outlined, size: 16),
                        style: IconButton.styleFrom(
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          minimumSize: const Size(28, 28),
                          padding: const EdgeInsets.all(4),
                        ),
                        onPressed: () => widget.onEdit(item),
                      ),
                      IconButton(
                        tooltip: 'Delete',
                        icon: const Icon(
                          Icons.delete_outline,
                          size: 16,
                          color: AppColors.warningText,
                        ),
                        style: IconButton.styleFrom(
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          minimumSize: const Size(28, 28),
                          padding: const EdgeInsets.all(4),
                        ),
                        onPressed: () => widget.onDelete(item),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

