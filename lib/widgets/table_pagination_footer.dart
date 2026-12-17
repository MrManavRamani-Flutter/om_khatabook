import 'package:flutter/material.dart';
import '../constants/app_strings.dart';

class TablePaginationFooter extends StatelessWidget {
  final int totalCount;
  final int currentPage;
  final int pageSize; // 50, 100, or -1 for All
  final ValueChanged<int> onPageChanged;
  final ValueChanged<int> onPageSizeChanged;

  const TablePaginationFooter({
    super.key,
    required this.totalCount,
    required this.currentPage,
    required this.pageSize,
    required this.onPageChanged,
    required this.onPageSizeChanged,
  });

  @override
  Widget build(BuildContext context) {
    if (totalCount <= 50) return const SizedBox.shrink();

    final effectiveSize = pageSize <= 0 ? totalCount : pageSize;
    final totalPages = totalCount == 0 ? 1 : (totalCount / effectiveSize).ceil();
    final safePage = currentPage.clamp(0, totalPages - 1);
    final startIdx = safePage * effectiveSize;
    final endIdx = (startIdx + effectiveSize).clamp(0, totalCount);

    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 8,
          children: [
            Text(
              AppStrings.showingPagination(startIdx + 1, endIdx, totalCount),
              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(AppStrings.rowsLabel, style: TextStyle(fontSize: 12)),
                for (final size in [50, 100, -1])
                  Padding(
                    padding: const EdgeInsets.only(right: 4),
                    child: ChoiceChip(
                      visualDensity: VisualDensity.compact,
                      label: Text(
                        size == -1 ? AppStrings.allLabel : '$size',
                        style: const TextStyle(fontSize: 11.5),
                      ),
                      selected: pageSize == size,
                      onSelected: (_) => onPageSizeChanged(size),
                    ),
                  ),
                if (pageSize > 0 && totalPages > 1) ...[
                  const SizedBox(width: 8),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.chevron_left),
                    onPressed: safePage > 0 ? () => onPageChanged(safePage - 1) : null,
                  ),
                  Text(
                    AppStrings.pageIndicator(safePage + 1, totalPages),
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.chevron_right),
                    onPressed: safePage < totalPages - 1
                        ? () => onPageChanged(safePage + 1)
                        : null,
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }
}
