import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_design_tokens.dart';
import '../selectable_table_row.dart';

/// Column definition for [AppExcelDataGrid].
class AppExcelColumn<T> {
  final String label;
  final int flex;
  final double? fixedWidth;
  final TextAlign align;
  final Widget Function(BuildContext context, T item, int index) cellBuilder;

  const AppExcelColumn({
    required this.label,
    this.flex = 2,
    this.fixedWidth,
    this.align = TextAlign.left,
    required this.cellBuilder,
  });
}

/// Standardized, keyboard-navigable Excel-style data grid for all modules.
class AppExcelDataGrid<T> extends StatelessWidget {
  final List<T> items;
  final List<AppExcelColumn<T>> columns;
  final int? selectedIndex;
  final ValueChanged<int>? onSelectIndex;
  final void Function(T item)? onActivate;
  final void Function(T item)? onEdit;
  final void Function(T item)? onDelete;
  final Widget? footer;
  final String emptyMessage;
  final double minWidth;
  final bool shrinkWrap;

  const AppExcelDataGrid({
    super.key,
    required this.items,
    required this.columns,
    this.selectedIndex,
    this.onSelectIndex,
    this.onActivate,
    this.onEdit,
    this.onDelete,
    this.footer,
    this.emptyMessage = 'No records found.',
    this.minWidth = 860,
    this.shrinkWrap = false,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    if (items.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            emptyMessage,
            style: TextStyle(
              fontSize: AppDesignTokens.fontBase,
              color: AppColors.mutedBodyText(context),
            ),
          ),
        ),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final gridWidth =
            constraints.maxWidth >= minWidth ? constraints.maxWidth : minWidth;

        final grid = SizedBox(
          width: gridWidth,
          child: Container(
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(AppDesignTokens.radiusLg),
              border: Border.all(
                color: AppColors.dividerLine(context, alpha: 0.2),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Header
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
                  decoration: BoxDecoration(
                    color: AppColors.tableHeaderBg(isDark),
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(AppDesignTokens.radiusLg),
                    ),
                    border: Border(
                      bottom: BorderSide(
                        color: AppColors.dividerLine(context, alpha: 0.25),
                      ),
                    ),
                  ),
                  child: Row(
                    children: [
                      for (final col in columns)
                        if (col.fixedWidth != null)
                          SizedBox(
                            width: col.fixedWidth,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 4),
                              child: Text(
                                col.label.toUpperCase(),
                                textAlign: col.align,
                                style: AppDesignTokens.tableHeaderStyle.copyWith(
                                  color: AppColors.mutedBodyText(context),
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          )
                        else
                          Expanded(
                            flex: col.flex,
                            child: Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 4),
                              child: Text(
                                col.label.toUpperCase(),
                                textAlign: col.align,
                                style: AppDesignTokens.tableHeaderStyle.copyWith(
                                  color: AppColors.mutedBodyText(context),
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                    ],
                  ),
                ),

                // Rows
                if (shrinkWrap)
                  ListView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: items.length,
                    itemExtent: AppDesignTokens.excelRowHeight,
                    itemBuilder: (ctx, index) {
                      final item = items[index];
                      final isSelected = selectedIndex == index;
                      return InkWell(
                        onTap: () => onSelectIndex?.call(index),
                        onDoubleTap: onActivate != null ? () => onActivate!(item) : null,
                        child: Container(
                          height: AppDesignTokens.excelRowHeight,
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? AppColors.primary.withValues(alpha: 0.12)
                                : (index.isEven
                                    ? Colors.transparent
                                    : (isDark
                                        ? AppColors.white.withValues(alpha: 0.02)
                                        : AppColors.tableRowOddLight)),
                            border: Border(
                              bottom: BorderSide(
                                color: AppColors.dividerLine(context, alpha: 0.12),
                              ),
                            ),
                          ),
                          child: Row(
                            children: [
                              for (final col in columns)
                                if (col.fixedWidth != null)
                                  SizedBox(
                                    width: col.fixedWidth,
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(horizontal: 4),
                                      child: col.cellBuilder(ctx, item, index),
                                    ),
                                  )
                                else
                                  Expanded(
                                    flex: col.flex,
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(horizontal: 4),
                                      child: col.cellBuilder(ctx, item, index),
                                    ),
                                  ),
                            ],
                          ),
                        ),
                      );
                    },
                  )
                else
                  Expanded(
                    child: KeyboardTableNavigator(
                      itemCount: items.length,
                      selectedIndex: selectedIndex,
                      onSelectIndex: (idx) => onSelectIndex?.call(idx),
                      onActivateIndex: onActivate != null ? (idx) => onActivate!(items[idx]) : null,
                      onEditIndex: onEdit != null ? (idx) => onEdit!(items[idx]) : null,
                      onDeleteIndex: onDelete != null ? (idx) => onDelete!(items[idx]) : null,
                      child: ListView.builder(
                        itemCount: items.length,
                        itemExtent: AppDesignTokens.excelRowHeight,
                        itemBuilder: (ctx, index) {
                          final item = items[index];
                          final isSelected = selectedIndex == index;
                          return InkWell(
                            onTap: () => onSelectIndex?.call(index),
                            onDoubleTap: onActivate != null ? () => onActivate!(item) : null,
                            child: Container(
                              height: AppDesignTokens.excelRowHeight,
                              padding: const EdgeInsets.symmetric(horizontal: 10),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? AppColors.primary.withValues(alpha: 0.12)
                                    : (index.isEven
                                        ? Colors.transparent
                                        : (isDark
                                            ? AppColors.white.withValues(alpha: 0.02)
                                            : AppColors.tableRowOddLight)),
                                border: Border(
                                  bottom: BorderSide(
                                    color: AppColors.dividerLine(context, alpha: 0.12),
                                  ),
                                ),
                              ),
                              child: Row(
                                children: [
                                  for (final col in columns)
                                    if (col.fixedWidth != null)
                                      SizedBox(
                                        width: col.fixedWidth,
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(horizontal: 4),
                                          child: col.cellBuilder(ctx, item, index),
                                        ),
                                      )
                                    else
                                      Expanded(
                                        flex: col.flex,
                                        child: Padding(
                                          padding: const EdgeInsets.symmetric(horizontal: 4),
                                          child: col.cellBuilder(ctx, item, index),
                                        ),
                                      ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),

                if (footer != null)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.06),
                      borderRadius: const BorderRadius.vertical(
                        bottom: Radius.circular(AppDesignTokens.radiusLg),
                      ),
                      border: Border(
                        top: BorderSide(
                          color: AppColors.dividerLine(context, alpha: 0.2),
                        ),
                      ),
                    ),
                    child: footer,
                  ),
              ],
            ),
          ),
        );

        if (constraints.maxWidth < minWidth) {
          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: grid,
          );
        }
        return grid;
      },
    );
  }
}
