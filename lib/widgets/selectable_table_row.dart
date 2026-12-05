import 'package:flutter/material.dart';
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

/// Renders a table row with a crisp theme-colored outline border when selected
/// (matching the Settings active card highlight).
class SelectableTableRowBox extends StatelessWidget {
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
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final borderColor = isDark ? AppColors.primaryLight : AppColors.primary;

    return AnimatedContainer(
      duration: const Duration(milliseconds: 120),
      decoration: BoxDecoration(
        color: isSelected
            ? AppColors.primary.withValues(alpha: isDark ? 0.14 : 0.08)
            : baseColor,
        border: Border.all(
          color: isSelected ? borderColor : Colors.transparent,
          width: isSelected ? 1.8 : 0,
        ),
        borderRadius: isSelected ? BorderRadius.circular(6) : BorderRadius.zero,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          hoverColor: AppColors.primary.withValues(alpha: 0.06),
          borderRadius: isSelected ? BorderRadius.circular(6) : BorderRadius.zero,
          child: child,
        ),
      ),
    );
  }
}
