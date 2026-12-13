import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import '../theme/app_theme.dart';

/// Wraps a table list with Up/Down arrow + Enter keyboard navigation.
class KeyboardTableNavigator extends StatelessWidget {
  final int itemCount;
  final int? selectedIndex;
  final ValueChanged<int> onSelectIndex;
  final ValueChanged<int>? onActivateIndex;
  final Widget child;

  const KeyboardTableNavigator({
    super.key,
    required this.itemCount,
    required this.selectedIndex,
    required this.onSelectIndex,
    this.onActivateIndex,
    required this.child,
  });

  void _move(int delta) {
    if (itemCount <= 0) return;
    final current = selectedIndex;
    final next = current == null
        ? (delta > 0 ? 0 : itemCount - 1)
        : (current + delta).clamp(0, itemCount - 1);
    onSelectIndex(next);
  }

  void _activate() {
    if (itemCount <= 0 || selectedIndex == null || onActivateIndex == null) return;
    final idx = selectedIndex!.clamp(0, itemCount - 1);
    onActivateIndex!(idx);
  }

  @override
  Widget build(BuildContext context) {
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.arrowDown): () => _move(1),
        const SingleActivator(LogicalKeyboardKey.arrowUp): () => _move(-1),
        const SingleActivator(LogicalKeyboardKey.enter): _activate,
        const SingleActivator(LogicalKeyboardKey.numpadEnter): _activate,
      },
      child: Focus(
        canRequestFocus: true,
        child: child,
      ),
    );
  }
}

/// Wraps a search field so Up/Down arrow keys navigate table rows even while
/// the search TextField has focus.
class SearchTableArrowWrapper extends StatelessWidget {
  final int itemCount;
  final int? selectedIndex;
  final ValueChanged<int> onSelectIndex;
  final Widget child;

  const SearchTableArrowWrapper({
    super.key,
    required this.itemCount,
    required this.selectedIndex,
    required this.onSelectIndex,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return Focus(
      skipTraversal: true,
      onKeyEvent: (node, event) {
        if (itemCount <= 0) return KeyEventResult.ignored;
        if (event is KeyDownEvent || event is KeyRepeatEvent) {
          if (event.logicalKey == LogicalKeyboardKey.arrowDown) {
            final next = selectedIndex == null
                ? 0
                : (selectedIndex! + 1).clamp(0, itemCount - 1);
            onSelectIndex(next);
            return KeyEventResult.handled;
          }
          if (event.logicalKey == LogicalKeyboardKey.arrowUp) {
            final next = selectedIndex == null
                ? itemCount - 1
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

        final viewport = RenderAbstractViewport.maybeOf(renderObject);
        if (viewport == null) {
          Scrollable.ensureVisible(
            context,
            duration: const Duration(milliseconds: 90),
          );
          return;
        }

        final topOffset = viewport.getOffsetToReveal(renderObject, 0.0).offset;
        final bottomOffset = viewport.getOffsetToReveal(renderObject, 1.0).offset;
        final current = pos.pixels;

        if (current > topOffset) {
          pos.animateTo(
            (topOffset - 64).clamp(pos.minScrollExtent, pos.maxScrollExtent),
            duration: const Duration(milliseconds: 90),
            curve: Curves.easeOut,
          );
        } else if (current < bottomOffset) {
          pos.animateTo(
            (bottomOffset + 64).clamp(pos.minScrollExtent, pos.maxScrollExtent),
            duration: const Duration(milliseconds: 90),
            curve: Curves.easeOut,
          );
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
          width: widget.isSelected ? 1.8 : 0,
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
