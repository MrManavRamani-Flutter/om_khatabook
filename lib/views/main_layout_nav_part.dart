part of 'main_layout.dart';

extension _MainLayoutNavExt on _MainLayoutState {
  Widget _buildNavItem({
    required int index,
    required IconData icon,
    required IconData activeIcon,
    required String label,
    String? badge,
    bool isWarningBadge = false,
    bool isCollapsed = false,
    bool isDrawer = false,
  }) {
    final isSelected = _selectedIndex == index;

    if (isCollapsed) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Tooltip(
          message: label,
          child: Material(
            color: isSelected
                ? AppColors.primary.withValues(alpha: 0.15)
                : AppColors.transparent,
            borderRadius: BorderRadius.circular(10),
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => _updateState(() => _selectedIndex = index),
              child: SizedBox(
                height: 44,
                child: Center(
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Icon(
                        isSelected ? activeIcon : icon,
                        color: isSelected
                            ? AppColors.primary
                            : Theme.of(context).iconTheme.color?.withValues(alpha: 0.7),
                        size: 22,
                      ),
                      if (badge != null)
                        Positioned(
                          top: -3,
                          right: -5,
                          child: Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: isWarningBadge ? AppColors.warningText : AppColors.primary,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Material(
        color: isSelected
            ? AppColors.primary.withValues(alpha: 0.12)
            : AppColors.transparent,
        borderRadius: BorderRadius.circular(10),
        child: ListTile(
          dense: true,
          leading: Icon(
            isSelected ? activeIcon : icon,
            color: isSelected
                ? AppColors.primary
                : Theme.of(context).iconTheme.color?.withValues(alpha: 0.7),
            size: 20,
          ),
          title: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 14,
              fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
              color: isSelected
                  ? AppColors.primary
                  : Theme.of(context).textTheme.bodyMedium?.color,
            ),
          ),
          trailing: badge != null
              ? Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: isWarningBadge
                        ? AppColors.warningText
                        : isSelected
                            ? AppColors.primary
                            : AppColors.dividerLine(context, alpha: 0.2),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    badge,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: (isWarningBadge || isSelected)
                          ? AppColors.white
                          : Theme.of(context).textTheme.bodySmall?.color,
                    ),
                  ),
                )
              : null,
          onTap: () {
            if (isDrawer) Navigator.of(context).pop();
            _updateState(() => _selectedIndex = index);
          },
        ),
      ),
    );
  }

  Widget _buildMobileBottomBar(
    BuildContext context,
    ChallanProvider provider,
    int warningCount,
  ) {
    final primaryColor = provider.primaryColor;
    final items = [
      (
        index: 0,
        icon: Icons.receipt_long_outlined,
        activeIcon: Icons.receipt_long,
        label: AppStrings.mobileTabChallans,
        badge: warningCount,
      ),
      (
        index: 1,
        icon: Icons.people_alt_outlined,
        activeIcon: Icons.people_alt,
        label: AppStrings.mobileTabParties,
        badge: 0,
      ),
      (
        index: 3,
        icon: Icons.analytics_outlined,
        activeIcon: Icons.analytics,
        label: AppStrings.mobileTabProfitLoss,
        badge: 0,
      ),
      (
        index: 4,
        icon: Icons.assessment_outlined,
        activeIcon: Icons.assessment,
        label: AppStrings.mobileTabReports,
        badge: 0,
      ),
    ];

    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        border: Border(
          top: BorderSide(color: AppColors.dividerLine(context)),
        ),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 62,
          child: Row(
            children: items.map((item) {
              final isSelected = _selectedIndex == item.index;
              final iconWidget = Icon(
                isSelected ? item.activeIcon : item.icon,
                size: 22,
                color: isSelected
                    ? primaryColor
                    : AppColors.mutedBodyText(context),
              );

              return Expanded(
                child: InkWell(
                  onTap: () => _updateState(() => _selectedIndex = item.index),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? primaryColor.withValues(alpha: 0.14)
                              : AppColors.transparent,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: item.badge > 0
                            ? Badge(
                                label: Text('${item.badge}'),
                                backgroundColor: AppColors.warningAccent,
                                child: iconWidget,
                              )
                            : iconWidget,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        item.label,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                          color: isSelected
                              ? primaryColor
                              : AppColors.mutedBodyText(context, alpha: 0.8),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ),
      ),
    );
  }
}
