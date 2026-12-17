import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../constants/app_strings.dart';
import '../providers/challan_provider.dart';
import '../theme/app_colors.dart';
import 'audit_log_view.dart';
import 'settings/settings_backup_tab.dart';
import 'settings/settings_branding_tab.dart';
import 'settings/settings_changelog_tab.dart';
import 'settings/settings_security_tab.dart';
import 'settings/settings_theme_tab.dart';

/// Unified Settings shell with horizontal category tabs delegating to modular tab widgets.
class SettingsView extends StatefulWidget {
  final int initialCategoryIndex;

  const SettingsView({
    super.key,
    this.initialCategoryIndex = 0,
  });

  @override
  State<SettingsView> createState() => _SettingsViewState();
}

class _SettingsViewState extends State<SettingsView> {
  late int _selectedCategoryIndex;

  static const _categories = <({int id, String title, IconData icon})>[
    (id: 0, title: AppStrings.settingsTabTheme, icon: Icons.palette_outlined),
    (id: 1, title: AppStrings.settingsTabBranding, icon: Icons.business_outlined),
    (id: 2, title: AppStrings.settingsTabSecurity, icon: Icons.tune_rounded),
    (id: 3, title: AppStrings.settingsTabBackup, icon: Icons.backup_outlined),
    (id: 4, title: AppStrings.settingsTabLogs, icon: Icons.history_rounded),
    (id: 5, title: AppStrings.settingsTabChangelog, icon: Icons.new_releases_outlined),
  ];

  @override
  void initState() {
    super.initState();
    _selectedCategoryIndex = widget.initialCategoryIndex.clamp(0, 5);
  }

  @override
  Widget build(BuildContext context) {
    final companyName = context.select<ChallanProvider, String>((p) => p.companyName);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isMobile = MediaQuery.of(context).size.width < 768;

    return Scaffold(
      backgroundColor: AppColors.transparent,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: EdgeInsets.fromLTRB(
              isMobile ? 14 : 24,
              isMobile ? 12 : 18,
              isMobile ? 14 : 24,
              12,
            ),
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              border: Border(
                bottom: BorderSide(color: AppColors.dividerLine(context, alpha: 0.16)),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        Icons.settings_outlined,
                        color: AppColors.primary,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            AppStrings.settingsTitle,
                            style: TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.bold,
                              letterSpacing: -0.3,
                            ),
                          ),
                          Text(
                            AppStrings.settingsSubtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.mutedBodyText(context, alpha: 0.72),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (!isMobile)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: AppColors.primary.withValues(alpha: 0.28),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.storefront_outlined,
                              size: 14,
                              color: AppColors.primary,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              '$companyName  •  v2.5.0',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                color: AppColors.primary,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: _categories.map((cat) {
                      final isSelected = _selectedCategoryIndex == cat.id;
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: InkWell(
                          onTap: () => setState(() => _selectedCategoryIndex = cat.id),
                          borderRadius: BorderRadius.circular(10),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 9,
                            ),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? AppColors.primary.withValues(
                                      alpha: isDark ? 0.22 : 0.12,
                                    )
                                  : Theme.of(context)
                                      .scaffoldBackgroundColor
                                      .withValues(alpha: isDark ? 0.5 : 0.7),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: isSelected
                                    ? AppColors.primary
                                    : AppColors.dividerLine(context, alpha: 0.2),
                                width: isSelected ? 1.4 : 1.0,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  cat.icon,
                                  size: 16,
                                  color: isSelected
                                      ? AppColors.primary
                                      : (isDark
                                          ? AppColors.white70
                                          : AppColors.slateText),
                                ),
                                const SizedBox(width: 7),
                                Text(
                                  cat.title,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight:
                                        isSelected ? FontWeight.bold : FontWeight.w500,
                                    color: isSelected ? AppColors.primary : null,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
          ),
          Expanded(child: _buildSelectedCategoryContent()),
        ],
      ),
    );
  }

  Widget _buildSelectedCategoryContent() {
    switch (_selectedCategoryIndex) {
      case 0:
        return const SettingsThemeTab();
      case 1:
        return const SettingsBrandingTab();
      case 2:
        return const SettingsSecurityTab();
      case 3:
        return const SettingsBackupTab();
      case 4:
        return const AuditLogView();
      case 5:
        return const SettingsChangelogTab();
      default:
        return const SettingsThemeTab();
    }
  }
}
