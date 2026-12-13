import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/app_theme.dart';

/// Wraps a table list with Up/Down arrow, PageUp/PageDown, Home/End, Enter,
/// and quick-action (F2/E Edit, P Print, Delete) keyboard navigation.
class KeyboardTableNavigator extends StatelessWidget {
  final int itemCount;
  final int? selectedIndex;
  final ValueChanged<int> onSelectIndex;
  final ValueChanged<int>? onActivateIndex;
  final ValueChanged<int>? onEditIndex;
  final ValueChanged<int>? onDeleteIndex;
  final ValueChanged<int>? onPrintIndex;
  final bool autofocus;
  final Widget child;

  const KeyboardTableNavigator({
    super.key,
    required this.itemCount,
    required this.selectedIndex,
    required this.onSelectIndex,
    this.onActivateIndex,
    this.onEditIndex,
    this.onDeleteIndex,
    this.onPrintIndex,
    this.autofocus = true,
    required this.child,
  });

  void _move(int delta) {
    if (itemCount <= 0) return;
    final current = selectedIndex;
    final next = current == null
        ? 0
        : (current + delta).clamp(0, itemCount - 1);
    onSelectIndex(next);
  }

  void _jumpTo(int index) {
    if (itemCount <= 0) return;
    onSelectIndex(index.clamp(0, itemCount - 1));
  }

  void _runAction(ValueChanged<int>? action) {
    if (itemCount <= 0 || selectedIndex == null || action == null) return;
    action(selectedIndex!.clamp(0, itemCount - 1));
  }

  @override
  Widget build(BuildContext context) {
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.arrowDown): () => _move(1),
        const SingleActivator(LogicalKeyboardKey.arrowUp): () => _move(-1),
        const SingleActivator(LogicalKeyboardKey.pageDown): () => _move(10),
        const SingleActivator(LogicalKeyboardKey.pageUp): () => _move(-10),
        const SingleActivator(LogicalKeyboardKey.home): () => _jumpTo(0),
        const SingleActivator(LogicalKeyboardKey.end): () => _jumpTo(itemCount - 1),
        const SingleActivator(LogicalKeyboardKey.enter): () => _runAction(onActivateIndex),
        const SingleActivator(LogicalKeyboardKey.numpadEnter): () => _runAction(onActivateIndex),
        if (onEditIndex != null) ...{
          const SingleActivator(LogicalKeyboardKey.f2): () => _runAction(onEditIndex),
          const SingleActivator(LogicalKeyboardKey.keyE): () => _runAction(onEditIndex),
        },
        if (onPrintIndex != null)
          const SingleActivator(LogicalKeyboardKey.keyP): () => _runAction(onPrintIndex),
        if (onDeleteIndex != null) ...{
          const SingleActivator(LogicalKeyboardKey.delete): () => _runAction(onDeleteIndex),
          const SingleActivator(LogicalKeyboardKey.backspace, meta: true): () => _runAction(onDeleteIndex),
          const SingleActivator(LogicalKeyboardKey.backspace, control: true): () => _runAction(onDeleteIndex),
        },
      },
      child: Focus(
        autofocus: autofocus,
        canRequestFocus: true,
        child: child,
      ),
    );
  }
}

/// Wraps a search field so Up/Down arrow keys navigate table rows even while
/// the search TextField has focus, and Escape clears the search.
class SearchTableArrowWrapper extends StatelessWidget {
  final int itemCount;
  final int? selectedIndex;
  final ValueChanged<int> onSelectIndex;
  final VoidCallback? onClear;
  final Widget child;

  const SearchTableArrowWrapper({
    super.key,
    required this.itemCount,
    required this.selectedIndex,
    required this.onSelectIndex,
    this.onClear,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Focus(
      skipTraversal: true,
      onKeyEvent: (node, event) {
        if (event is KeyDownEvent || event is KeyRepeatEvent) {
          if (event.logicalKey == LogicalKeyboardKey.escape && onClear != null) {
            onClear!();
            return KeyEventResult.handled;
          }
          if (itemCount <= 0) return KeyEventResult.ignored;
          if (event.logicalKey == LogicalKeyboardKey.arrowDown) {
            final next = selectedIndex == null
                ? 0
                : (selectedIndex! + 1).clamp(0, itemCount - 1);
            onSelectIndex(next);
            return KeyEventResult.handled;
          }
          if (event.logicalKey == LogicalKeyboardKey.arrowUp) {
            final next = selectedIndex == null
                ? 0
                : (selectedIndex! - 1).clamp(0, itemCount - 1);
            onSelectIndex(next);
            return KeyEventResult.handled;
          }
        }
        return KeyEventResult.ignored;
      },
      child: child,
    );
  }
}

/// Renders a table row with a crisp theme-colored outline border when selected
/// and auto-scrolls the row into view on Up/Down arrow navigation.
class SelectableTableRowBox extends StatefulWidget {
  final bool isSelected;
  final Color baseColor;
  final VoidCallback? onTap;
  final Widget child;

  const SelectableTableRowBox({
    super.key,
    required this.isSelected,
    required this.baseColor,
    this.onTap,
    required this.child,
  });

  @override
  State<SelectableTableRowBox> createState() => _SelectableTableRowBoxState();
}

class _SelectableTableRowBoxState extends State<SelectableTableRowBox> {
  @override
  void didUpdateWidget(covariant SelectableTableRowBox oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.isSelected && widget.isSelected) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final renderObject = context.findRenderObject();
        if (renderObject == null || !renderObject.attached) return;

        ScrollableState? verticalScrollable;
        context.visitAncestorElements((element) {
          if (element is StatefulElement && element.state is ScrollableState) {
            final s = element.state as ScrollableState;
            if (s.widget.axis == Axis.vertical) {
              verticalScrollable = s;
              return false;
            }
          }
          return true;
        });

        if (verticalScrollable == null) return;
        final pos = verticalScrollable!.position;
        if (!pos.hasPixels) return;

        final rowBox = renderObject is RenderBox ? renderObject : null;
        final scrollRender = verticalScrollable!.context.findRenderObject();
        final scrollBox = scrollRender is RenderBox ? scrollRender : null;
        if (rowBox == null || scrollBox == null || !scrollBox.attached) {
          Scrollable.ensureVisible(
            context,
            duration: const Duration(milliseconds: 90),
          );
          return;
        }

        const edgePadding = 64.0;
        final rowTop = rowBox.localToGlobal(Offset.zero, ancestor: scrollBox).dy;
        final rowBottom = rowTop + rowBox.size.height;
        final viewportHeight = scrollBox.size.height;

        double? targetOffset;
        if (rowTop < edgePadding) {
          targetOffset = pos.pixels + (rowTop - edgePadding);
        } else if (rowBottom > viewportHeight - edgePadding) {
          targetOffset = pos.pixels + (rowBottom - (viewportHeight - edgePadding));
        }

        if (targetOffset != null) {
          final clamped = targetOffset.clamp(pos.minScrollExtent, pos.maxScrollExtent);
          if ((clamped - pos.pixels).abs() > 0.5) {
            pos.animateTo(
              clamped,
              duration: const Duration(milliseconds: 90),
              curve: Curves.easeOut,
            );
          }
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final borderColor = isDark ? AppColors.primaryLight : AppColors.primary;

    return Container(
      decoration: BoxDecoration(
        color: widget.isSelected
            ? AppColors.primary.withValues(alpha: isDark ? 0.14 : 0.08)
            : widget.baseColor,
        border: Border.all(
          color: widget.isSelected ? borderColor : Colors.transparent,
          width: 1.8,
        ),
        borderRadius:
            widget.isSelected ? BorderRadius.circular(6) : BorderRadius.zero,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: widget.onTap,
          hoverColor: AppColors.primary.withValues(alpha: 0.06),
          borderRadius:
              widget.isSelected ? BorderRadius.circular(6) : BorderRadius.zero,
          child: widget.child,
        ),
      ),
    );
  }
}
