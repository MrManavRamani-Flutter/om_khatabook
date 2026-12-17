import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';

/// Centralized clickable ListTile inside a subtle bordered container.
/// Ensures uniform click events, hover feedback, badges, and leading icon styling.
class AppListTile extends StatelessWidget {
  final IconData? leadingIcon;
  final Widget? leading;
  final Color? leadingColor;
  final String title;
  final String? subtitle;
  final Widget? titleTrailingBadge;
  final Widget? trailing;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final bool selected;
  final bool dense;
  final EdgeInsetsGeometry? padding;
  final Color? backgroundColor;
  final Color? borderColor;

  const AppListTile({
    super.key,
    this.leadingIcon,
    this.leading,
    this.leadingColor,
    required this.title,
    this.subtitle,
    this.titleTrailingBadge,
    this.trailing,
    this.onTap,
    this.onLongPress,
    this.selected = false,
    this.dense = false,
    this.padding,
    this.backgroundColor,
    this.borderColor,
  });

  @override
  Widget build(BuildContext context) {
    final accent = leadingColor ?? AppColors.primary;
    final radius = BorderRadius.circular(10);
    final effectiveBg = backgroundColor ??
        (selected
            ? AppColors.primary.withValues(alpha: 0.1)
            : Theme.of(context).cardColor);
    final effectiveBorder = borderColor ??
        (selected
            ? AppColors.primary
            : AppColors.cardOutline(context));

    return Material(
      color: effectiveBg,
      borderRadius: radius,
      child: InkWell(
        borderRadius: radius,
        hoverColor: AppColors.primary.withValues(alpha: 0.05),
        onTap: onTap,
        onLongPress: onLongPress,
        child: Container(
          padding: padding ??
              EdgeInsets.symmetric(
                horizontal: 14,
                vertical: dense ? 8 : 11,
              ),
          decoration: BoxDecoration(
            borderRadius: radius,
            border: Border.all(
              color: effectiveBorder,
              width: selected ? 1.5 : 1.0,
            ),
          ),
          child: Row(
            children: [
              if (leading != null) ...[
                leading!,
                const SizedBox(width: 12),
              ] else if (leadingIcon != null) ...[
                Container(
                  padding: EdgeInsets.all(dense ? 6 : 8),
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(leadingIcon, size: dense ? 16 : 18, color: accent),
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            title,
                            style: TextStyle(
                              fontSize: dense ? 12.5 : 13.5,
                              fontWeight: FontWeight.bold,
                              color: selected ? AppColors.primary : null,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (titleTrailingBadge != null) ...[
                          const SizedBox(width: 8),
                          titleTrailingBadge!,
                        ],
                      ],
                    ),
                    if (subtitle != null && subtitle!.isNotEmpty) ...[
                      const SizedBox(height: 3),
                      Text(
                        subtitle!,
                        style: TextStyle(
                          fontSize: dense ? 11.5 : 12,
                          color: AppColors.mutedBodyText(context, alpha: 0.85),
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ],
                ),
              ),
              if (trailing != null) ...[
                const SizedBox(width: 12),
                trailing!,
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Reusable key-value info row for detail modals and summary panels.
class AppInfoRow extends StatelessWidget {
  final String label;
  final String value;
  final Color? valueColor;
  final double labelWidth;

  const AppInfoRow({
    super.key,
    required this.label,
    required this.value,
    this.valueColor,
    this.labelWidth = 120,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: labelWidth,
            child: Text(
              '$label:',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.bold,
                color: AppColors.grey,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: valueColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

