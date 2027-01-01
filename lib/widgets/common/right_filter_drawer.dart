import 'package:flutter/material.dart';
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

/// Reusable column visibility + reset width section for the Right Filter Drawer.
class AppGridColumnsSection extends StatelessWidget {
  final List<String> allColumns;
  final Set<String> hiddenColumns;
  final ValueChanged<String> onToggleColumn;
  final VoidCallback onResetColumns;

  const AppGridColumnsSection({
    super.key,
    required this.allColumns,
    required this.hiddenColumns,
    required this.onToggleColumn,
    required this.onResetColumns,
  });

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
                'Visible Columns ($visibleCount/${allColumns.length})',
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
                'Show All & Reset Widths',
                style: TextStyle(fontSize: 11),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: allColumns.map((label) {
            final isVisible = !hiddenColumns.contains(label);
            return FilterChip(
              label: Text(label, style: const TextStyle(fontSize: 11.5)),
              selected: isVisible,
              visualDensity: VisualDensity.compact,
              onSelected: (_) {
                if (isVisible && visibleCount <= 1) return;
                onToggleColumn(label);
              },
            );
          }).toList(),
        ),
      ],
    );
  }
}

