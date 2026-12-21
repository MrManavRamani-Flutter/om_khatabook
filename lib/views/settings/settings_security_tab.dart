import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../constants/app_strings.dart';
import '../../models/challan_entry.dart';
import '../../providers/auth_provider.dart';
import '../../providers/challan_provider.dart';
import '../../theme/app_colors.dart';
import '../../widgets/common/app_ui.dart';
import '../../widgets/app_snack_bar.dart';

/// Preferences & Security Settings Tab (Text Casing, Auto-Logout, Change Password, Sign Out).
class SettingsSecurityTab extends StatelessWidget {
  const SettingsSecurityTab({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ChallanProvider>();
    final auth = context.watch<AuthProvider>();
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
                title: AppStrings.settingsTabSecurity,
                subtitle:
                    'Configure data-entry text formatting, idle lock timeout, password, and session.',
              ),
              const SizedBox(height: 20),
              _buildTextCasingCard(context, provider),
              const SizedBox(height: 18),
              _buildSessionAndSecurityCard(context, auth, isDark),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTextCasingCard(BuildContext context, ChallanProvider provider) {
    return AppCard(
      padding: const EdgeInsets.all(22),
      borderRadius: 14,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.text_fields_rounded, color: AppColors.primary, size: 20),
              const SizedBox(width: 8),
              const Text(
                AppStrings.textCasingCardTitle,
                style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Automatic text formatting for entries',
            style: TextStyle(fontSize: 12, color: AppColors.mutedBodyText(context)),
          ),
          const SizedBox(height: 14),
          ...TextCasingStyle.values.map((style) {
            final isSelected = provider.textCasingStyle == style;
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: AppListTile(
                selected: isSelected,
                leadingIcon: isSelected
                    ? Icons.radio_button_checked
                    : Icons.radio_button_off,
                leadingColor: isSelected ? AppColors.primary : AppColors.grey,
                title: style.label,
                subtitle: style.example,
                titleTrailingBadge: style == TextCasingStyle.uppercase
                    ? AppStatusBadge(
                        label: 'Default',
                        color: AppColors.primary,
                        backgroundColor: AppColors.primary.withValues(alpha: 0.15),
                      )
                    : null,
                onTap: () => provider.setTextCasingStyle(style),
              ),
            );
          }),
          const SizedBox(height: 8),
          const Divider(height: 1),
          const SizedBox(height: 8),
          Material(
            type: MaterialType.transparency,
            child: SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: const Text(
                'Auto-Sync Cash Challan Payments to Cashbook',
                style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.bold),
              ),
              subtitle: Text(
                'Automatically records Cash Paid / Partial Challans as Cash In entries in Cashbook.',
                style: TextStyle(fontSize: 11.5, color: AppColors.mutedBodyText(context)),
              ),
              value: provider.autoSyncCashToCashbook,
              onChanged: provider.setAutoSyncCashToCashbook,
              secondary: Icon(Icons.sync_alt_rounded, color: AppColors.primary),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSessionAndSecurityCard(
    BuildContext context,
    AuthProvider auth,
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
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(Icons.verified_user_rounded, color: AppColors.primary, size: 20),
              ),
              const SizedBox(width: 12),
              const Text(
                AppStrings.operatorSessionTitle,
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: isDark ? AppColors.tableRowEvenDark : AppColors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.dividerLine(context, alpha: 0.2)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.account_circle, size: 16, color: AppColors.primary),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Master Operator: OMMAVTAR36',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                const Divider(height: 1),
                const SizedBox(height: 10),
                LayoutBuilder(
                  builder: (ctx, box) {
                    final isNarrow = box.maxWidth < 460;
                    final dropdown = Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                      decoration: BoxDecoration(
                        color: isDark ? AppColors.black : AppColors.white,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: AppColors.primary.withValues(alpha: 0.4),
                          width: 1.2,
                        ),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<int>(
                          isExpanded: isNarrow,
                          value: auth.sessionTimeoutMinutes,
                          dropdownColor:
                              isDark ? AppColors.tableRowEvenDark : AppColors.white,
                          borderRadius: BorderRadius.circular(10),
                          icon: Icon(
                            Icons.keyboard_arrow_down_rounded,
                            color: AppColors.primary,
                            size: 20,
                          ),
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.bold,
                            color: Theme.of(context).textTheme.bodyMedium?.color,
                          ),
                          items: const [
                            DropdownMenuItem(value: 0, child: Text('On Sleep (Immediate)')),
                            DropdownMenuItem(value: 5, child: Text('5 Minutes')),
                            DropdownMenuItem(value: 15, child: Text('15 Minutes')),
                            DropdownMenuItem(value: 30, child: Text('30 Minutes')),
                            DropdownMenuItem(value: -1, child: Text('Never')),
                          ],
                          onChanged: (val) {
                            if (val != null) {
                              auth.setSessionTimeoutMinutes(val);
                            }
                          },
                        ),
                      ),
                    );

                    final labelRow = Row(
                      mainAxisSize: isNarrow ? MainAxisSize.max : MainAxisSize.min,
                      children: [
                        Icon(Icons.bedtime_outlined, size: 16, color: AppColors.primary),
                        const SizedBox(width: 8),
                        const Expanded(
                          child: Text(
                            'Auto-Logout on Sleep / Idle',
                            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12.5),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    );

                    if (isNarrow) {
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [labelRow, const SizedBox(height: 10), dropdown],
                      );
                    }
                    return Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Flexible(child: labelRow),
                        const SizedBox(width: 12),
                        dropdown,
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 12,
            runSpacing: 10,
            children: [
              AppSecondaryButton(
                icon: Icons.lock_reset,
                label: AppStrings.changePassword,
                foregroundColor: AppColors.primary,
                borderColor: AppColors.primary,
                onPressed: () => _showChangePasswordDialog(context, auth),
              ),
              AppDangerButton(
                icon: Icons.logout,
                label: AppStrings.signOutLogout,
                filled: true,
                onPressed: () => _confirmLogout(context, auth),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _confirmLogout(BuildContext context, AuthProvider auth) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Confirm Logout'),
        content: const Text(
          'Are you sure you want to sign out from OM Mavtar Group Khata Book?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text(AppStrings.cancel),
          ),
          AppDangerButton(
            label: 'Log Out',
            filled: true,
            onPressed: () {
              Navigator.of(ctx).pop();
              auth.logout();
            },
          ),
        ],
      ),
    );
  }

  void _showChangePasswordDialog(BuildContext context, AuthProvider auth) {
    final oldController = TextEditingController();
    final newController = TextEditingController();
    final confirmController = TextEditingController();
    bool obscureOld = true;
    bool obscureNew = true;
    bool obscureConfirm = true;
    String? localError;
    bool isSubmitting = false;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            Future<void> submit() async {
              setDialogState(() {
                localError = null;
                isSubmitting = true;
              });

              final result = await auth.updatePassword(
                oldPassword: oldController.text,
                newPassword: newController.text,
                confirmPassword: confirmController.text,
              );

              if (!ctx.mounted) return;

              if (result.success) {
                Navigator.of(ctx).pop();
                AppSnackBar.showRaw(context, 
                  SnackBar(
                    content: Row(
                      children: [
                        const Icon(Icons.check_circle, color: AppColors.white, size: 20),
                        const SizedBox(width: 8),
                        Expanded(child: Text(result.message)),
                      ],
                    ),
                    backgroundColor: AppColors.primary,
                    behavior: SnackBarBehavior.floating,
                  ),
                );
              } else {
                setDialogState(() {
                  localError = result.message;
                  isSubmitting = false;
                });
              }
            }

            Widget passwordField({
              required String title,
              required TextEditingController controller,
              required bool obscure,
              required String hint,
              required IconData prefixIcon,
              required VoidCallback onToggleObscure,
            }) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: controller,
                    obscureText: obscure,
                    decoration: InputDecoration(
                      hintText: hint,
                      prefixIcon: Icon(prefixIcon, size: 18),
                      suffixIcon: IconButton(
                        icon: Icon(
                          obscure ? Icons.visibility_off : Icons.visibility,
                          size: 18,
                        ),
                        onPressed: onToggleObscure,
                      ),
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 12,
                      ),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                    ),
                  ),
                ],
              );
            }

            return AlertDialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
              title: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(Icons.lock_reset, color: AppColors.primary, size: 22),
                  ),
                  const SizedBox(width: 12),
                  const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppStrings.changePassword,
                        style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'Master Operator: OM MAVTAR (OMMAVTAR36)',
                        style: TextStyle(fontSize: 12, color: AppColors.grey),
                      ),
                    ],
                  ),
                ],
              ),
              content: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (localError != null) ...[
                        AppAlertBanner(
                          icon: Icons.error_outline,
                          title: localError!,
                          color: AppColors.warningText,
                          backgroundColor: AppColors.warningBgLight,
                          borderColor: AppColors.warningText.withValues(alpha: 0.3),
                        ),
                        const SizedBox(height: 14),
                      ],
                      passwordField(
                        title: 'Current (Old) Password',
                        controller: oldController,
                        obscure: obscureOld,
                        hint: 'Enter current password (Default: OMMAVTAR36)',
                        prefixIcon: Icons.key,
                        onToggleObscure: () =>
                            setDialogState(() => obscureOld = !obscureOld),
                      ),
                      const SizedBox(height: 14),
                      passwordField(
                        title: 'New Password',
                        controller: newController,
                        obscure: obscureNew,
                        hint: 'Enter at least 4 characters',
                        prefixIcon: Icons.lock_outline,
                        onToggleObscure: () =>
                            setDialogState(() => obscureNew = !obscureNew),
                      ),
                      const SizedBox(height: 14),
                      passwordField(
                        title: 'Confirm New Password',
                        controller: confirmController,
                        obscure: obscureConfirm,
                        hint: 'Re-enter new password to confirm',
                        prefixIcon: Icons.check_circle_outline,
                        onToggleObscure: () =>
                            setDialogState(() => obscureConfirm = !obscureConfirm),
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: isSubmitting ? null : () => Navigator.of(ctx).pop(),
                  child: const Text(AppStrings.cancel),
                ),
                AppPrimaryButton(
                  icon: Icons.save,
                  label: isSubmitting ? 'Updating...' : 'Update Password',
                  isLoading: isSubmitting,
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                  onPressed: isSubmitting ? null : submit,
                ),
              ],
            );
          },
        );
      },
    ).whenComplete(() {
      oldController.dispose();
      newController.dispose();
      confirmController.dispose();
    });
  }
}

