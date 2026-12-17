import 'package:flutter/material.dart';
import '../../constants/app_strings.dart';
import '../../models/challan_entry.dart';
import '../../theme/app_colors.dart';

/// Shared view mode switcher pill (Excel Table / Compact / Cards).
class ChallanViewModeSwitcher extends StatelessWidget {
  final LedgerViewMode currentMode;
  final ValueChanged<LedgerViewMode> onModeChanged;

  const ChallanViewModeSwitcher({
    super.key,
    required this.currentMode,
    required this.onModeChanged,
  });

  @override
  Widget build(BuildContext context) {
    final isCompact = MediaQuery.of(context).size.width < 500;
    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: AppColors.dividerLine(context, alpha: 0.08),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.dividerLine(context)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildButton(
            context,
            mode: LedgerViewMode.table,
            icon: Icons.table_chart_outlined,
            label: isCompact ? 'Table' : AppStrings.viewModeTable,
            tooltip: 'Excel Grid View (Dense rows, view many records at once)',
          ),
          _buildButton(
            context,
            mode: LedgerViewMode.compact,
            icon: Icons.view_list_rounded,
            label: AppStrings.viewModeCompact,
            tooltip: 'Compact List View',
          ),
          _buildButton(
            context,
            mode: LedgerViewMode.cards,
            icon: Icons.view_agenda_outlined,
            label: AppStrings.viewModeCards,
            tooltip: 'Large Cards View',
          ),
        ],
      ),
    );
  }

  Widget _buildButton(
    BuildContext context, {
    required LedgerViewMode mode,
    required IconData icon,
    required String label,
    required String tooltip,
  }) {
    final isSelected = mode == currentMode;
    return Tooltip(
      message: tooltip,
      child: InkWell(
        borderRadius: BorderRadius.circular(6),
        onTap: () => onModeChanged(mode),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: isSelected ? Theme.of(context).cardColor : AppColors.transparent,
            borderRadius: BorderRadius.circular(6),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: AppColors.black.withValues(alpha: 0.08),
                      blurRadius: 4,
                      offset: const Offset(0, 1),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 14,
                color: isSelected ? AppColors.primary : AppColors.mutedBodyText(context),
              ),
              const SizedBox(width: 4),
              Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                  color: isSelected ? AppColors.primary : AppColors.mutedBodyText(context),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

