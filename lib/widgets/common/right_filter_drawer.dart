import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../services/storage_service.dart';
import '../../theme/app_colors.dart';

/// Top-right button that opens a screen's right-side Filter & Column Drawer.
class AppRightFilterButton extends StatelessWidget {
  final int activeCount;
  final VoidCallback onPressed;
  final String label;

  const AppRightFilterButton({
    super.key,
    required this.activeCount,
    required this.onPressed,
    this.label = 'Filters & Columns',
  });

  @override
  Widget build(BuildContext context) {
    final hasActive = activeCount > 0;
    return OutlinedButton.icon(
      onPressed: onPressed,
      icon: Icon(
        Icons.tune_rounded,
        size: 16,
        color: hasActive ? AppColors.primary : null,
      ),
      label: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: hasActive ? FontWeight.bold : FontWeight.w600,
              color: hasActive ? AppColors.primary : null,
            ),
          ),
          if (hasActive) ...[
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
              decoration: BoxDecoration(
                color: AppColors.primary,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                '$activeCount',
                style: const TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ],
      ),
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        side: BorderSide(
          color: hasActive
              ? AppColors.primary.withValues(alpha: 0.7)
              : AppColors.dividerLine(context, alpha: 0.35),
        ),
        backgroundColor: hasActive
            ? AppColors.primary.withValues(alpha: 0.08)
            : null,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
    );
  }
}

/// Opens a sleek right-side sliding panel for Filters & Visible Columns.
Future<void> showAppRightFilterDrawer(
  BuildContext context, {
  required String title,
  required Widget Function(BuildContext dialogContext, StateSetter setDrawerState)
      builder,
  VoidCallback? onReset,
  double width = 360,
}) {
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Close Filters',
    barrierColor: Colors.black.withValues(alpha: 0.45),
    transitionDuration: const Duration(milliseconds: 200),
    pageBuilder: (dialogContext, _, _) {
      return Align(
        alignment: Alignment.centerRight,
        child: Material(
          color: Theme.of(dialogContext).scaffoldBackgroundColor,
          elevation: 16,
          child: SizedBox(
            width: width,
            height: double.infinity,
            child: SafeArea(
              child: StatefulBuilder(
                builder: (ctx, setDrawerState) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: Theme.of(ctx).cardColor,
                          border: Border(
                            bottom: BorderSide(
                              color: AppColors.dividerLine(ctx, alpha: 0.2),
                            ),
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.tune_rounded,
                              size: 18,
                              color: AppColors.primary,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                title,
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            if (onReset != null)
                              TextButton(
                                onPressed: () {
                                  onReset();
                                  setDrawerState(() {});
                                },
                                child: const Text(
                                  'Reset',
                                  style: TextStyle(fontSize: 12),
                                ),
                              ),
                            IconButton(
                              tooltip: 'Close',
                              icon: const Icon(Icons.close_rounded, size: 20),
                              onPressed: () => Navigator.of(ctx).pop(),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.all(16),
                          child: builder(ctx, setDrawerState),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      );
    },
    transitionBuilder: (_, animation, _, child) {
      return SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(1, 0),
          end: Offset.zero,
        ).animate(
          CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
        ),
        child: child,
      );
    },
  );
}

/// Reusable column visibility + drag-reorder + reset width section for the Right Filter Drawer.
class AppGridColumnsSection extends StatelessWidget {
  final List<String> allColumns;
  final Set<String> hiddenColumns;
  final ValueChanged<String> onToggleColumn;
  final void Function(int oldIndex, int newIndex)? onReorderColumn;
  final VoidCallback onResetColumns;
  final String? persistenceKey;

  const AppGridColumnsSection({
    super.key,
    required this.allColumns,
    required this.hiddenColumns,
    required this.onToggleColumn,
    this.onReorderColumn,
    required this.onResetColumns,
    this.persistenceKey,
  });

  StorageService? _tryReadStorage(BuildContext context) {
    try {
      return context.read<StorageService>();
    } catch (_) {
      return null;
    }
  }

  Future<void> _adjustWidth(
    BuildContext context,
    String label,
    double delta,
  ) async {
    final key = persistenceKey;
    final storage = _tryReadStorage(context);
    if (key == null || storage == null) return;
    final widths = storage.loadGridColumnWidths(key);
    final current = widths[label] ?? 120.0;
    widths[label] = (current + delta).clamp(40.0, 600.0);
    await storage.saveGridColumnWidths(key, widths);
  }

  @override
  Widget build(BuildContext context) {
    final visibleCount =
        allColumns.where((c) => !hiddenColumns.contains(c)).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.view_column_outlined, size: 16, color: AppColors.primary),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                'Columns & Order ($visibleCount/${allColumns.length})',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.bold,
                  color: AppColors.primary,
                ),
              ),
            ),
            TextButton(
              onPressed: onResetColumns,
              child: const Text(
                'Reset All',
                style: TextStyle(fontSize: 11),
              ),
            ),
          ],
        ),
        Text(
          'Drag handle to reorder • Tick to show/hide',
          style: TextStyle(
            fontSize: 10.5,
            color: AppColors.mutedBodyText(context),
          ),
        ),
        const SizedBox(height: 8),
        Container(
          height: 300,
          decoration: BoxDecoration(
            border: Border.all(
              color: AppColors.dividerLine(context, alpha: 0.25),
            ),
            borderRadius: BorderRadius.circular(8),
          ),
          child: ReorderableListView.builder(
            buildDefaultDragHandles: false,
            itemCount: allColumns.length,
            onReorder: (oldIndex, newIndex) {
              onReorderColumn?.call(oldIndex, newIndex);
            },
            itemBuilder: (context, index) {
              final label = allColumns[index];
              final isVisible = !hiddenColumns.contains(label);
              return Container(
                key: ValueKey('grid_col_$label'),
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(
                      color: AppColors.dividerLine(context, alpha: 0.1),
                    ),
                  ),
                ),
                child: Row(
                  children: [
                    if (onReorderColumn != null)
                      ReorderableDragStartListener(
                        index: index,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 8,
                          ),
                          child: Icon(
                            Icons.drag_indicator_rounded,
                            size: 16,
                            color: AppColors.mutedBodyText(context),
                          ),
                        ),
                      )
                    else
                      const SizedBox(width: 8),
                    Checkbox(
                      value: isVisible,
                      visualDensity: VisualDensity.compact,
                      onChanged: (_) {
                        if (isVisible && visibleCount <= 1) return;
                        onToggleColumn(label);
                      },
                    ),
                    Expanded(
                      child: Text(
                        label,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight:
                              isVisible ? FontWeight.w600 : FontWeight.normal,
                          color: isVisible
                              ? null
                              : AppColors.mutedBodyText(context),
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (persistenceKey != null && isVisible) ...[
                      Builder(
                        builder: (ctx) {
                          final storage = _tryReadStorage(ctx);
                          if (storage == null) return const SizedBox.shrink();
                          return ValueListenableBuilder<int>(
                            valueListenable: storage.gridLayoutRevision,
                            builder: (ctx2, _, _) {
                              final w = storage
                                  .loadGridColumnWidths(persistenceKey!)[label];
                              return Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    icon: const Icon(
                                      Icons.remove_circle_outline,
                                      size: 14,
                                    ),
                                    visualDensity: VisualDensity.compact,
                                    padding: EdgeInsets.zero,
                                    constraints: const BoxConstraints(
                                      minWidth: 22,
                                      minHeight: 24,
                                    ),
                                    tooltip: 'Decrease width',
                                    onPressed: () =>
                                        _adjustWidth(ctx2, label, -15),
                                  ),
                                  Text(
                                    w != null ? '${w.round()}' : 'Auto',
                                    style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.mutedBodyText(ctx2),
                                    ),
                                  ),
                                  IconButton(
                                    icon: const Icon(
                                      Icons.add_circle_outline,
                                      size: 14,
                                    ),
                                    visualDensity: VisualDensity.compact,
                                    padding: EdgeInsets.zero,
                                    constraints: const BoxConstraints(
                                      minWidth: 22,
                                      minHeight: 24,
                                    ),
                                    tooltip: 'Increase width',
                                    onPressed: () =>
                                        _adjustWidth(ctx2, label, 15),
                                  ),
                                ],
                              );
                            },
                          );
                        },
                      ),
                    ],
                    if (onReorderColumn != null) ...[
                      IconButton(
                        icon: const Icon(Icons.arrow_upward_rounded, size: 14),
                        visualDensity: VisualDensity.compact,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(
                          minWidth: 26,
                          minHeight: 26,
                        ),
                        tooltip: 'Move up',
                        onPressed: index > 0
                            ? () => onReorderColumn!(index, index - 1)
                            : null,
                      ),
                      IconButton(
                        icon:
                            const Icon(Icons.arrow_downward_rounded, size: 14),
                        visualDensity: VisualDensity.compact,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(
                          minWidth: 26,
                          minHeight: 26,
                        ),
                        tooltip: 'Move down',
                        onPressed: index < allColumns.length - 1
                            ? () => onReorderColumn!(index, index + 2)
                            : null,
                      ),
                    ],
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

