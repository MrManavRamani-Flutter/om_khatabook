import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../services/storage_service.dart';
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
/// Supports draggable column widths, fit-to-screen (no horizontal scroll),
/// column visibility filtering, and persistent layout in [StorageService].
class AppExcelDataGrid<T> extends StatefulWidget {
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
  final bool fitToWidth;
  final String? persistenceKey;
  final Set<String>? externalHiddenColumns;
  final List<String>? externalColumnOrder;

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
    this.fitToWidth = true,
    this.persistenceKey,
    this.externalHiddenColumns,
    this.externalColumnOrder,
  });

  @override
  State<AppExcelDataGrid<T>> createState() => _AppExcelDataGridState<T>();
}

class _AppExcelDataGridState<T> extends State<AppExcelDataGrid<T>> {
  Map<String, double> _customWidths = {};
  Set<String> _hiddenColumns = {};
  List<String> _columnOrder = [];
  bool _loadedPrefs = false;
  StorageService? _listeningStorage;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_loadedPrefs) {
      _loadedPrefs = true;
      _loadPrefs();
      final storage = _tryReadStorage();
      if (storage != null) {
        _listeningStorage = storage;
        storage.gridLayoutRevision.addListener(_onStorageLayoutChanged);
      }
    }
  }

  @override
  void dispose() {
    _listeningStorage?.gridLayoutRevision.removeListener(_onStorageLayoutChanged);
    super.dispose();
  }

  void _onStorageLayoutChanged() {
    if (!mounted) return;
    setState(_loadPrefs);
  }

  StorageService? _tryReadStorage() {
    try {
      return context.read<StorageService>();
    } catch (_) {
      return null;
    }
  }

  void _loadPrefs() {
    final key = widget.persistenceKey;
    if (key == null) return;
    final storage = _tryReadStorage();
    if (storage == null) return;
    final savedWidths = storage.loadGridColumnWidths(key);
    final savedHidden = storage.loadGridHiddenColumns(key);
    final savedOrder = storage.loadGridColumnOrder(key);
    _customWidths = Map<String, double>.from(savedWidths);
    _hiddenColumns = savedHidden != null ? savedHidden.toSet() : {};
    _columnOrder = savedOrder != null ? List<String>.from(savedOrder) : [];
  }

  void _saveWidths() {
    final key = widget.persistenceKey;
    if (key == null) return;
    _tryReadStorage()?.saveGridColumnWidths(key, _customWidths);
  }

  List<double> _computeColumnWidths(
    List<AppExcelColumn<T>> visibleCols,
    double availableContentWidth,
  ) {
    final raw = <double>[];
    for (final col in visibleCols) {
      final saved = _customWidths[col.label];
      if (saved != null && saved >= 36) {
        raw.add(saved);
      } else if (col.fixedWidth != null) {
        raw.add(col.fixedWidth!);
      } else {
        raw.add((col.flex * 56.0).clamp(90.0, 260.0));
      }
    }

    if (!widget.fitToWidth) return raw;

    final totalRaw = raw.fold(0.0, (a, b) => a + b);
    if (totalRaw <= 0) return raw;

    // Fit cleanly inside availableContentWidth so horizontal scroll is never needed.
    final scale = availableContentWidth / totalRaw;
    return raw.map((w) => (w * scale).clamp(36.0, availableContentWidth)).toList();
  }

  void _onDragColumn(
    int colIndex,
    double delta,
    List<AppExcelColumn<T>> visibleCols,
    List<double> currentWidths,
  ) {
    if (colIndex < 0 || colIndex >= visibleCols.length) return;
    setState(() {
      // Seed customWidths with current computed widths if not yet seeded
      for (int i = 0; i < visibleCols.length; i++) {
        _customWidths.putIfAbsent(visibleCols[i].label, () => currentWidths[i]);
      }
      final label = visibleCols[colIndex].label;
      final cur = _customWidths[label] ?? currentWidths[colIndex];
      final nextWidth = (cur + delta).clamp(40.0, 600.0);
      final actualDelta = nextWidth - cur;
      _customWidths[label] = nextWidth;

      // In fitToWidth mode, compensate on the neighboring column so total width stays fixed
      if (widget.fitToWidth && colIndex + 1 < visibleCols.length) {
        final nextLabel = visibleCols[colIndex + 1].label;
        final nextColCur =
            _customWidths[nextLabel] ?? currentWidths[colIndex + 1];
        _customWidths[nextLabel] =
            (nextColCur - actualDelta).clamp(40.0, 600.0);
      }
    });
    _saveWidths();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final hidden = widget.externalHiddenColumns ?? _hiddenColumns;
    final order = widget.externalColumnOrder ?? _columnOrder;
    List<AppExcelColumn<T>> orderedCols = widget.columns;
    if (order.isNotEmpty) {
      final byLabel = {for (final c in widget.columns) c.label: c};
      final rebuilt = <AppExcelColumn<T>>[];
      for (final lbl in order) {
        final col = byLabel[lbl];
        if (col != null && !rebuilt.contains(col)) rebuilt.add(col);
      }
      for (final col in widget.columns) {
        if (!rebuilt.contains(col)) rebuilt.add(col);
      }
      orderedCols = rebuilt;
    }
    final visibleCols = orderedCols
        .where((c) => !hidden.contains(c.label))
        .toList(growable: false);
    final activeCols = visibleCols.isEmpty ? orderedCols : visibleCols;

    if (widget.items.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            widget.emptyMessage,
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
        final maxW = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : widget.minWidth;
        final gridWidth = widget.fitToWidth
            ? maxW
            : (maxW >= widget.minWidth ? maxW : widget.minWidth);
        final contentWidth = (gridWidth - 22.0).clamp(200.0, gridWidth);
        final colWidths = _computeColumnWidths(activeCols, contentWidth);

        Widget buildRowContent(BuildContext ctx, T item, int index) {
          final isSelected = widget.selectedIndex == index;
          return InkWell(
            onTap: () => widget.onSelectIndex?.call(index),
            onDoubleTap:
                widget.onActivate != null ? () => widget.onActivate!(item) : null,
            child: Container(
              constraints: const BoxConstraints(
                minHeight: AppDesignTokens.excelRowHeight,
              ),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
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
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  for (int i = 0; i < activeCols.length; i++)
                    SizedBox(
                      width: colWidths[i],
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: activeCols[i].cellBuilder(ctx, item, index),
                      ),
                    ),
                ],
              ),
            ),
          );
        }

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
                // Draggable Header
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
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
                      for (int i = 0; i < activeCols.length; i++)
                        SizedBox(
                          width: colWidths[i],
                          child: Row(
                            children: [
                              Expanded(
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 4,
                                  ),
                                  child: FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment:
                                        activeCols[i].align == TextAlign.right
                                            ? Alignment.centerRight
                                            : (activeCols[i].align ==
                                                    TextAlign.center
                                                ? Alignment.center
                                                : Alignment.centerLeft),
                                    child: Text(
                                      activeCols[i].label.toUpperCase(),
                                      textAlign: activeCols[i].align,
                                      style: AppDesignTokens.tableHeaderStyle
                                          .copyWith(
                                        color: AppColors.mutedBodyText(context),
                                      ),
                                      maxLines: 1,
                                      softWrap: false,
                                    ),
                                  ),
                                ),
                              ),
                              if (i < activeCols.length - 1)
                                MouseRegion(
                                  cursor: SystemMouseCursors.resizeColumn,
                                  child: GestureDetector(
                                    behavior: HitTestBehavior.opaque,
                                    onHorizontalDragUpdate: (details) =>
                                        _onDragColumn(
                                      i,
                                      details.delta.dx,
                                      activeCols,
                                      colWidths,
                                    ),
                                    child: Container(
                                      width: 8,
                                      height: 20,
                                      alignment: Alignment.center,
                                      child: Container(
                                        width: 1.5,
                                        height: 14,
                                        color: AppColors.dividerLine(
                                          context,
                                          alpha: 0.35,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),

                // Rows
                if (widget.shrinkWrap)
                  ListView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: widget.items.length,
                    itemBuilder: (ctx, index) =>
                        buildRowContent(ctx, widget.items[index], index),
                  )
                else
                  Expanded(
                    child: KeyboardTableNavigator(
                      itemCount: widget.items.length,
                      selectedIndex: widget.selectedIndex,
                      onSelectIndex: (idx) => widget.onSelectIndex?.call(idx),
                      onActivateIndex: widget.onActivate != null
                          ? (idx) => widget.onActivate!(widget.items[idx])
                          : null,
                      onEditIndex: widget.onEdit != null
                          ? (idx) => widget.onEdit!(widget.items[idx])
                          : null,
                      onDeleteIndex: widget.onDelete != null
                          ? (idx) => widget.onDelete!(widget.items[idx])
                          : null,
                      child: ListView.builder(
                        itemCount: widget.items.length,
                        itemBuilder: (ctx, index) =>
                            buildRowContent(ctx, widget.items[index], index),
                      ),
                    ),
                  ),

                if (widget.footer != null)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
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
                    child: widget.footer,
                  ),
              ],
            ),
          ),
        );

        if (widget.fitToWidth || maxW >= widget.minWidth) return grid;
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: grid,
        );
      },
    );
  }
}
