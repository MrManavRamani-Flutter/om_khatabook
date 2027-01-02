import 'package:flutter/material.dart';
import '../constants/app_strings.dart';
import '../theme/app_colors.dart';
import 'audit_log_view.dart';
import 'settings/settings_backup_tab.dart';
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
    (id: 1, title: AppStrings.settingsTabSecurity, icon: Icons.tune_rounded),
    (id: 2, title: AppStrings.settingsTabBackup, icon: Icons.backup_outlined),
    (id: 3, title: AppStrings.settingsTabLogs, icon: Icons.history_rounded),
    (id: 4, title: AppStrings.settingsTabChangelog, icon: Icons.new_releases_outlined),
  ];

  @override
  void initState() {
    super.initState();
    _selectedCategoryIndex = widget.initialCategoryIndex.clamp(0, 4);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isMobile = MediaQuery.of(context).size.width < 768;

    return Scaffold(
      backgroundColor: AppColors.transparent,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: EdgeInsets.fromLTRB(
              isMobile ? 16 : 28,
              isMobile ? 12 : 16,
              isMobile ? 16 : 28,
              14,
            ),
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor.withValues(alpha: 0.72),
              border: Border(
                bottom: BorderSide(color: AppColors.dividerLine(context, alpha: 0.14)),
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
                        size: 19,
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
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              letterSpacing: -0.3,
                            ),
                          ),
                          Text(
                            AppStrings.settingsSubtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11.5,
                              color: AppColors.mutedBodyText(context, alpha: 0.72),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: Theme.of(context)
                        .scaffoldBackgroundColor
                        .withValues(alpha: isDark ? 0.55 : 0.75),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: AppColors.dividerLine(context, alpha: 0.16),
                    ),
                  ),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: _categories.map((cat) {
                        final isSelected = _selectedCategoryIndex == cat.id;
                        return Padding(
                          padding: const EdgeInsets.only(right: 4),
                          child: InkWell(
                            onTap: () => setState(() => _selectedCategoryIndex = cat.id),
                            borderRadius: BorderRadius.circular(9),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 160),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? AppColors.primary.withValues(
                                        alpha: isDark ? 0.24 : 0.14,
                                      )
                                    : AppColors.transparent,
                                borderRadius: BorderRadius.circular(9),
                                border: Border.all(
                                  color: isSelected
                                      ? AppColors.primary.withValues(alpha: 0.55)
                                      : AppColors.transparent,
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
                                      fontWeight: isSelected
                                          ? FontWeight.bold
                                          : FontWeight.w500,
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
                ),
              ],
            ),
          ),
          Expanded(
            child: _selectedCategoryIndex == 3
                ? _buildSelectedCategoryContent()
                : Align(
                    alignment: Alignment.topCenter,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 1120),
                      child: _buildSelectedCategoryContent(),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildSelectedCategoryContent() {
    switch (_selectedCategoryIndex) {
      case 0:
        return const SettingsThemeTab();
      case 1:
        return const SettingsSecurityTab();
      case 2:
        return const SettingsBackupTab();
      case 3:
        return const AuditLogView();
      case 4:
        return const SettingsChangelogTab();
      default:
        return const SettingsThemeTab();
    }
  }
}
