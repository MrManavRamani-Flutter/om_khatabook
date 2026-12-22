import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../constants/app_strings.dart';
import '../../providers/challan_provider.dart';
import '../../services/storage_service.dart';
import '../../theme/app_colors.dart';
import '../../widgets/app_snack_bar.dart';
import '../../widgets/common/app_ui.dart';

/// Theme & Display Settings Tab (Dark Mode, Theme Palette, Status Colors, UI Scale).
class SettingsThemeTab extends StatelessWidget {
  const SettingsThemeTab({super.key});

  static const _themePresets = <({String name, Color primary, String label})>[
    (name: 'Sapphire Blue', primary: Color(0xFF0066FF), label: 'Sapphire Blue (Default)'),
    (name: 'Teal', primary: Color(0xFF0F766E), label: 'Teal Classic'),
    (name: 'Royal Blue', primary: Color(0xFF1D4ED8), label: 'Royal Blue'),
    (name: 'Indigo', primary: Color(0xFF4F46E5), label: 'Indigo Violet'),
    (name: 'Emerald', primary: Color(0xFF059669), label: 'Emerald Forest'),
    (name: 'Crimson', primary: Color(0xFFBE123C), label: 'Ruby Crimson'),
    (name: 'Slate', primary: Color(0xFF334155), label: 'Slate Gray'),
    (name: 'Amber', primary: Color(0xFFD97706), label: 'Golden Amber'),
    (name: 'Cyan', primary: Color(0xFF0891B2), label: 'Ocean Cyan'),
  ];

  static const _successOptions = <({Color color, String name})>[
    (color: Color(0xFF16A34A), name: 'Emerald Green'),
    (color: Color(0xFF15803D), name: 'Deep Forest'),
    (color: Color(0xFF0D9488), name: 'Teal Green'),
    (color: Color(0xFF0284C7), name: 'Sky Blue'),
  ];

  static const _partialOptions = <({Color color, String name})>[
    (color: Color(0xFFD97706), name: 'Vibrant Amber'),
    (color: Color(0xFFEA580C), name: 'Warm Orange'),
    (color: Color(0xFFCA8A04), name: 'Golden Yellow'),
    (color: Color(0xFF92400E), name: 'Ochre Bronze'),
  ];

  static const _warningOptions = <({Color color, String name})>[
    (color: Color(0xFFE11D48), name: 'Rose Red'),
    (color: Color(0xFFDC2626), name: 'Vivid Crimson'),
    (color: Color(0xFFF97316), name: 'Coral Orange'),
    (color: Color(0xFF9F1239), name: 'Deep Ruby'),
  ];

  static const _scalePresets = <({String label, String pct, double value})>[
    (label: 'Compact', pct: '85%', value: 0.85),
    (label: 'Small', pct: '92%', value: 0.92),
    (label: 'Normal', pct: '100%', value: 1.00),
    (label: 'Large', pct: '110%', value: 1.10),
    (label: 'XL', pct: '120%', value: 1.20),
  ];

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ChallanProvider>();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isMobile = MediaQuery.of(context).size.width < 768;

    return SingleChildScrollView(
      padding: EdgeInsets.all(isMobile ? 14 : 24),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1080),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const AppSectionHeader(
                title: AppStrings.settingsTabTheme,
                subtitle:
                    'Customize light/dark mode, theme colors, status highlights, and global UI/font size.',
              ),
              const SizedBox(height: 20),
              _buildThemeModeCard(provider),
              const SizedBox(height: 18),
              _buildAppIconCard(context, provider, isDark),
              const SizedBox(height: 18),
              _buildPaletteAndStatusCard(context, provider, isDark),
              const SizedBox(height: 18),
              _buildDisplayScaleCard(context, provider, isDark),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAppIconCard(
    BuildContext context,
    ChallanProvider provider,
    bool isDark,
  ) {
    final activePreset = provider.selectedLogoPreset;
    final hasCustom = provider.appLogoBase64.isNotEmpty;

    return AppCard(
      padding: const EdgeInsets.all(22),
      borderRadius: 14,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.apps_rounded, color: AppColors.primary),
              const SizedBox(width: 10),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'App & Desktop Icon Manager',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'Switch between the 2 bundled app icons (updates Dock, .app & Desktop icon).',
                      style: TextStyle(fontSize: 12, color: AppColors.grey),
                    ),
                  ],
                ),
              ),
              OutlinedButton.icon(
                onPressed: () {
                  final nextPreset =
                      activePreset == StorageService.defaultLogoAsset
                          ? StorageService.classicLogoAsset
                          : StorageService.defaultLogoAsset;
                  provider.setSelectedLogoPreset(nextPreset, restartApp: true);
                },
                icon: const Icon(Icons.restart_alt, size: 16),
                label: const Text('Switch & Restart App'),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              for (final preset in ChallanProvider.logoPresets)
                InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () {
                    provider.setSelectedLogoPreset(preset.assetPath);
                    AppSnackBar.show(
                      context,
                      message: 'App & Desktop Icon set to ${preset.label}',
                      icon: Icons.check_circle_outline,
                      action: SnackBarAction(
                        label: 'Restart',
                        textColor: AppColors.white,
                        onPressed: () => provider.setSelectedLogoPreset(
                          preset.assetPath,
                          restartApp: true,
                        ),
                      ),
                    );
                  },
                  child: Container(
                    width: 295,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: !hasCustom && activePreset == preset.assetPath
                          ? AppColors.primary.withValues(alpha: isDark ? 0.2 : 0.1)
                          : AppColors.transparent,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: !hasCustom && activePreset == preset.assetPath
                            ? AppColors.primary
                            : AppColors.dividerLine(context, alpha: 0.35),
                        width: !hasCustom && activePreset == preset.assetPath
                            ? 1.8
                            : 1.0,
                      ),
                    ),
                    child: Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: Image.asset(
                            preset.assetPath,
                            width: 48,
                            height: 48,
                            fit: BoxFit.cover,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                preset.label,
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 4),
                              AppStatusBadge(
                                label: !hasCustom &&
                                        activePreset == preset.assetPath
                                    ? 'Active Icon'
                                    : 'Click to Apply',
                                color: !hasCustom &&
                                        activePreset == preset.assetPath
                                    ? AppColors.cashInGreen
                                    : (AppColors.mutedBodyText(context) ??
                                        AppColors.grey),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildThemeModeCard(ChallanProvider provider) {
    return AppCard(
      padding: const EdgeInsets.all(22),
      borderRadius: 14,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.palette_outlined, color: AppColors.primary),
              const SizedBox(width: 10),
              const Text(
                AppStrings.themeModeTitle,
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Material(
            type: MaterialType.transparency,
            child: SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text(AppStrings.darkModeLabel),
              subtitle: const Text(AppStrings.darkModeSubtitle),
              value: provider.isDarkMode,
              onChanged: (_) => provider.toggleTheme(),
              secondary: Icon(
                provider.isDarkMode ? Icons.dark_mode : Icons.light_mode,
                color: AppColors.primary,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPaletteAndStatusCard(
    BuildContext context,
    ChallanProvider provider,
    bool isDark,
  ) {
    return AppCard(
      padding: const EdgeInsets.all(22),
      borderRadius: 14,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.color_lens_outlined, color: provider.primaryColor, size: 22),
              const SizedBox(width: 10),
              const Expanded(
                child: Text(
                  AppStrings.themePaletteCardTitle,
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            AppStrings.themePaletteCardSubtitle,
            style: TextStyle(fontSize: 12, color: AppColors.mutedBodyText(context)),
          ),
          const SizedBox(height: 18),
          const Text(
            'Theme Palette Combinations',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: _themePresets.map((p) {
              final isSelected =
                  provider.primaryColor.toARGB32() == p.primary.toARGB32();
              return InkWell(
                onTap: () => provider.setThemePreset(p.name, p.primary),
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? p.primary.withValues(alpha: 0.15)
                        : (isDark
                            ? AppColors.white.withValues(alpha: 0.04)
                            : AppColors.lightGradientTop),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: isSelected
                          ? p.primary
                          : AppColors.dividerLine(context, alpha: 0.2),
                      width: isSelected ? 2 : 1,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 16,
                        height: 16,
                        decoration: BoxDecoration(
                          color: p.primary,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        p.label,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                          color: isSelected ? p.primary : null,
                        ),
                      ),
                      if (isSelected) ...[
                        const SizedBox(width: 6),
                        Icon(Icons.check_circle, size: 14, color: p.primary),
                      ],
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 22),
          const Divider(height: 1),
          const SizedBox(height: 18),
          const Text(
            'Ledger Status Colors',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          _buildStatusColorPickerRow(
            label: 'Fully Paid:',
            options: _successOptions,
            selectedColor: provider.successColor,
            onSelect: provider.setSuccessColor,
          ),
          const SizedBox(height: 12),
          _buildStatusColorPickerRow(
            label: 'Partially Paid:',
            options: _partialOptions,
            selectedColor: provider.partialColor,
            onSelect: provider.setPartialColor,
          ),
          const SizedBox(height: 12),
          _buildStatusColorPickerRow(
            label: 'Unpaid Due:',
            options: _warningOptions,
            selectedColor: provider.warningColor,
            onSelect: provider.setWarningColor,
          ),
          const SizedBox(height: 20),
          const Divider(height: 1),
          const SizedBox(height: 14),
          Material(
            type: MaterialType.transparency,
            child: SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text(
                'Enhanced High-Contrast Text (Eye Comfort)',
                style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold),
              ),
              subtitle: Text(
                'Numbers and warning text will have crisp, high-luminance contrast against dark backgrounds, preventing eye strain.',
                style: TextStyle(fontSize: 11.5, color: AppColors.mutedBodyText(context)),
              ),
              value: provider.isHighContrast,
              onChanged: provider.setHighContrast,
              secondary: Icon(Icons.visibility, color: provider.primaryColor),
            ),
          ),
          const SizedBox(height: 14),
          _buildLivePreviewBox(context, provider, isDark),
        ],
      ),
    );
  }

  Widget _buildStatusColorPickerRow({
    required String label,
    required List<({Color color, String name})> options,
    required Color selectedColor,
    required ValueChanged<Color> onSelect,
  }) {
    return Row(
      children: [
        SizedBox(
          width: 130,
          child: Text(
            label,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
          ),
        ),
        Wrap(
          spacing: 8,
          children: options.map((opt) {
            final isSel = selectedColor.toARGB32() == opt.color.toARGB32();
            return Tooltip(
              message: opt.name,
              child: InkWell(
                onTap: () => onSelect(opt.color),
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: opt.color,
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: isSel ? AppColors.white : AppColors.transparent,
                      width: 2.5,
                    ),
                    boxShadow: isSel
                        ? [
                            BoxShadow(
                              color: opt.color.withValues(alpha: 0.6),
                              blurRadius: 6,
                            ),
                          ]
                        : null,
                  ),
                  child: isSel
                      ? const Icon(Icons.check, size: 15, color: AppColors.white)
                      : null,
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildLivePreviewBox(
    BuildContext context,
    ChallanProvider provider,
    bool isDark,
  ) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkGradientTop : AppColors.lightGradientTop,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.dividerLine(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'Live Preview:',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
              ),
              Text(
                'Active Theme: ${provider.themePreset}',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: provider.primaryColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [
              AppStatusBadge(
                label: '✓ ${AppStrings.statusPaid}',
                color: provider.getEffectiveSuccessTextColor(isDark),
                backgroundColor: provider.successColor.withValues(alpha: 0.15),
                borderColor: provider.successColor.withValues(alpha: 0.4),
              ),
              AppStatusBadge(
                label: '◐ ${AppStrings.statusPartial}',
                color: provider.getEffectivePartialTextColor(isDark),
                backgroundColor: AppColors.pendingBgLight,
                borderColor: provider.partialColor.withValues(alpha: 0.4),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: provider.warningColor,
                  borderRadius: BorderRadius.circular(5),
                ),
                child: const Text(
                  '⚠ UNPAID DUE',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                    color: AppColors.white,
                  ),
                ),
              ),
              AppStatusBadge(
                label: 'Final: ₹ 57,200',
                color: provider.getEffectiveWarningTextColor(isDark),
                backgroundColor: provider.getEffectiveWarningBgColor(isDark),
                borderColor: provider.warningColor.withValues(alpha: 0.4),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDisplayScaleCard(
    BuildContext context,
    ChallanProvider provider,
    bool isDark,
  ) {
    final currentScale = provider.uiScale;
    final pct = (currentScale * 100).round();

    return AppCard(
      padding: const EdgeInsets.all(22),
      borderRadius: 14,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.format_size_rounded, color: AppColors.primary, size: 20),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  AppStrings.displayScaleTitle,
                  style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.bold),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: AppColors.primary.withValues(alpha: 0.4),
                  ),
                ),
                child: Text(
                  '$pct%',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: AppColors.primary,
                  ),
                ),
              ),
              if ((currentScale - 1.0).abs() > 0.005) ...[
                const SizedBox(width: 8),
                TextButton.icon(
                  onPressed: () => provider.setUiScale(1.0),
                  icon: const Icon(Icons.restart_alt_rounded, size: 16),
                  label: const Text('Reset'),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 4),
          Text(
            AppStrings.displayScaleSubtitle,
            style: TextStyle(fontSize: 12, color: AppColors.mutedBodyText(context)),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _scalePresets.map((preset) {
              final isSelected = (currentScale - preset.value).abs() < 0.015;
              return AppFilterChip(
                label: '${preset.label} (${preset.pct})',
                selected: isSelected,
                onSelected: (_) => provider.setUiScale(preset.value),
              );
            }).toList(),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              const Text('A', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
              Expanded(
                child: Slider(
                  value: currentScale.clamp(0.85, 1.25),
                  min: 0.85,
                  max: 1.25,
                  divisions: 8,
                  label: '$pct%',
                  activeColor: AppColors.primary,
                  onChanged: provider.setUiScale,
                ),
              ),
              const Text('A', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            ],
          ),
          const SizedBox(height: 6),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: Theme.of(context).scaffoldBackgroundColor.withValues(alpha: 0.6),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.dividerLine(context, alpha: 0.2)),
            ),
            child: Wrap(
              spacing: 14,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              alignment: WrapAlignment.spaceBetween,
              children: [
                const Text(
                  'Preview: Challan #168 • MANAV FAB',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
                Text(
                  '₹ 46,49,749.84',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: AppColors.primary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

