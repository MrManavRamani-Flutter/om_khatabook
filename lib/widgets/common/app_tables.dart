import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';

/// Centralized Excel-style table container with automatic horizontal scroll below [minWidth],
/// themed header bar, body widget, and optional TOTAL footer bar.
class AppDataTableShell extends StatelessWidget {
  final Widget header;
  final Widget body;
  final Widget? footer;
  final double minWidth;

  const AppDataTableShell({
    super.key,
    required this.header,
    required this.body,
    this.footer,
    this.minWidth = 1050,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return LayoutBuilder(
      builder: (context, constraints) {
        final tableCard = Card(
          elevation: 0,
          margin: EdgeInsets.zero,
          clipBehavior: Clip.antiAlias,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
            side: BorderSide(color: AppColors.dividerLine(context, alpha: 0.2)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                decoration: BoxDecoration(
                  color: AppColors.tableHeaderBg(isDark),
                  border: Border(
                    bottom: BorderSide(
                      color: AppColors.dividerLine(context, alpha: 0.3),
                      width: 1.5,
                    ),
                  ),
                ),
                child: header,
              ),
              body,
              if (footer != null)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: AppColors.tableFooterBg(isDark),
                    border: Border(
                      top: BorderSide(
                        color: AppColors.dividerLine(context, alpha: 0.35),
                        width: 2.0,
                      ),
                    ),
                  ),
                  child: footer!,
                ),
            ],
          ),
        );

        if (constraints.maxWidth < minWidth) {
          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SizedBox(width: minWidth, child: tableCard),
          );
        }
        return SizedBox(width: constraints.maxWidth, child: tableCard);
      },
    );
  }
}

/// Standardized Excel table header text cell.
class AppTableHeaderCell extends StatelessWidget {
  final String label;
  final Alignment alignment;
  final EdgeInsetsGeometry padding;

  const AppTableHeaderCell(
    this.label, {
    super.key,
    this.alignment = Alignment.centerLeft,
    this.padding = EdgeInsets.zero,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: Align(
        alignment: alignment,
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.bold,
            color: AppColors.tableHeaderText,
          ),
        ),
      ),
    );
  }
}

/// Standardized clickable sortable column header cell.
class AppSortableHeaderCell extends StatelessWidget {
  final String label;
  final bool isActive;
  final bool isAscending;
  final VoidCallback onTap;

  const AppSortableHeaderCell({
    super.key,
    required this.label,
    required this.isActive,
    required this.isAscending,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = isActive ? AppColors.primary : AppColors.tableHeaderText;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(4),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
          ),
          const SizedBox(width: 2),
          Icon(
            isActive
                ? (isAscending ? Icons.arrow_upward : Icons.arrow_downward)
                : Icons.unfold_more,
            size: 13,
            color: isActive ? AppColors.primary : color.withValues(alpha: 0.5),
          ),
        ],
      ),
    );
  }
}

/// Standardized single-line amount cell that scales down instead of wrapping.
class AppTableAmountCell extends StatelessWidget {
  final String text;
  final Color? color;
  final FontWeight fontWeight;
  final double fontSize;
  final Alignment alignment;
  final EdgeInsetsGeometry padding;

  const AppTableAmountCell({
    super.key,
    required this.text,
    this.color,
    this.fontWeight = FontWeight.w500,
    this.fontSize = 12,
    this.alignment = Alignment.centerRight,
    this.padding = const EdgeInsets.symmetric(horizontal: 4),
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding,
      child: Align(
        alignment: alignment,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: alignment,
          child: Text(
            text,
            maxLines: 1,
            softWrap: false,
            style: TextStyle(
              fontSize: fontSize,
              fontWeight: fontWeight,
              color: color,
            ),
          ),
        ),
      ),
    );
  }
}

/// Standardized status pill badge used across tables, cards, and modals.
class AppStatusBadge extends StatelessWidget {
  final String label;
  final Color color;
  final Color? backgroundColor;
  final Color? borderColor;
  final IconData? icon;
  final bool compact;

  const AppStatusBadge({
    super.key,
    required this.label,
    required this.color,
    this.backgroundColor,
    this.borderColor,
    this.icon,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 6 : 9,
        vertical: compact ? 3 : 4,
      ),
      decoration: BoxDecoration(
        color: backgroundColor ?? color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(6),
        border: borderColor != null ? Border.all(color: borderColor!, width: 1) : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: compact ? 11 : 13, color: color),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: compact ? 9.5 : 11,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

