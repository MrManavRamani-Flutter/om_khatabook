import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';

/// Centralized Primary Elevated Button using [AppColors.primary].
class AppPrimaryButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final Color? backgroundColor;
  final Color? foregroundColor;
  final EdgeInsetsGeometry? padding;
  final double? fontSize;
  final bool isLoading;
  final FocusNode? focusNode;

  const AppPrimaryButton({
    super.key,
    required this.label,
    this.icon,
    this.onPressed,
    this.backgroundColor,
    this.foregroundColor,
    this.padding,
    this.fontSize,
    this.isLoading = false,
    this.focusNode,
  });

  @override
  Widget build(BuildContext context) {
    final bg = backgroundColor ?? AppColors.primary;
    final fg = foregroundColor ?? AppColors.white;
    final style = ElevatedButton.styleFrom(
      backgroundColor: bg,
      foregroundColor: fg,
      padding: padding ?? const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
      minimumSize: const Size(0, 34),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
    );
    final textWidget = Text(
      label,
      style: TextStyle(
        fontSize: fontSize,
        fontWeight: FontWeight.bold,
      ),
    );

    if (icon != null || isLoading) {
      return ElevatedButton.icon(
        focusNode: focusNode,
        style: style,
        onPressed: isLoading ? null : onPressed,
        icon: isLoading
            ? SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2, color: fg),
              )
            : Icon(icon, size: 18),
        label: textWidget,
      );
    }

    return ElevatedButton(
      focusNode: focusNode,
      style: style,
      onPressed: onPressed,
      child: textWidget,
    );
  }
}

/// Centralized Outlined Secondary Button.
class AppSecondaryButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final Color? iconColor;
  final Color? foregroundColor;
  final Color? borderColor;
  final VoidCallback? onPressed;
  final EdgeInsetsGeometry? padding;
  final double? fontSize;
  final bool isLoading;

  const AppSecondaryButton({
    super.key,
    required this.label,
    this.icon,
    this.iconColor,
    this.foregroundColor,
    this.borderColor,
    this.onPressed,
    this.padding,
    this.fontSize,
    this.isLoading = false,
  });

  @override
  Widget build(BuildContext context) {
    final style = OutlinedButton.styleFrom(
      foregroundColor: foregroundColor,
      padding: padding ?? const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      minimumSize: const Size(0, 34),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      side: borderColor != null
          ? BorderSide(color: borderColor!)
          : BorderSide(color: AppColors.dividerLine(context, alpha: 0.28)),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
    );
    final labelWidget = Text(
      label,
      style: TextStyle(fontSize: fontSize, fontWeight: FontWeight.w600),
    );

    if (icon != null || isLoading) {
      return OutlinedButton.icon(
        style: style,
        onPressed: isLoading ? null : onPressed,
        icon: isLoading
            ? const SizedBox(
                width: 15,
                height: 15,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : Icon(icon, size: 18, color: iconColor ?? AppColors.primary),
        label: labelWidget,
      );
    }

    return OutlinedButton(
      style: style,
      onPressed: onPressed,
      child: labelWidget,
    );
  }
}

/// Centralized Warning / Danger Button for Delete / Purge / Clear actions.
class AppDangerButton extends StatelessWidget {
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final bool filled;
  final EdgeInsetsGeometry? padding;

  const AppDangerButton({
    super.key,
    required this.label,
    this.icon,
    this.onPressed,
    this.filled = false,
    this.padding,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = filled
        ? AppColors.warningText
        : (isDark ? AppColors.warningBgDark : AppColors.warningBgLight);
    final fg = filled
        ? AppColors.white
        : (isDark ? AppColors.warningTextDark : AppColors.warningText);
    final style = ElevatedButton.styleFrom(
      backgroundColor: bg,
      foregroundColor: fg,
      elevation: 0,
      side: filled ? null : const BorderSide(color: AppColors.warningBorder),
      padding: padding ?? const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      minimumSize: const Size(0, 34),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
    );
    final labelWidget = Text(label, style: const TextStyle(fontWeight: FontWeight.bold));

    if (icon != null) {
      return ElevatedButton.icon(
        style: style,
        onPressed: onPressed,
        icon: Icon(icon, size: 18),
        label: labelWidget,
      );
    }
    return ElevatedButton(
      style: style,
      onPressed: onPressed,
      child: labelWidget,
    );
  }
}

/// Centralized Filter / Selection Chip with consistent active state styling.
class AppFilterChip extends StatelessWidget {
  final String label;
  final bool selected;
  final ValueChanged<bool> onSelected;
  final Color? accentColor;
  final IconData? icon;

  const AppFilterChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onSelected,
    this.accentColor,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final color = accentColor ?? AppColors.primary;
    return ChoiceChip(
      avatar: icon != null
          ? Icon(icon, size: 15, color: selected ? color : AppColors.grey)
          : null,
      label: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: selected ? FontWeight.bold : FontWeight.normal,
          color: selected ? color : null,
        ),
      ),
      selected: selected,
      onSelected: onSelected,
      selectedColor: color.withValues(alpha: 0.15),
      visualDensity: VisualDensity.compact,
    );
  }
}

