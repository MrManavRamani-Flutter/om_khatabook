import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../constants/app_strings.dart';
import '../../providers/challan_provider.dart';
import '../../theme/app_colors.dart';
import '../../widgets/common/app_ui.dart';
import '../../widgets/import_backup_dialog.dart';
import '../../widgets/app_snack_bar.dart';

/// Backup & Database Settings Tab (Record Counts, JSON Export, Restore, Sample Reset).
class SettingsBackupTab extends StatelessWidget {
  const SettingsBackupTab({super.key});

  Future<void> _revealFileInExplorer(String path) async {
    try {
      if (Platform.isMacOS) {
        await Process.run('open', ['-R', path]);
      } else if (Platform.isWindows) {
        await Process.run('explorer.exe', ['/select,', path]);
      } else if (Platform.isLinux) {
        await Process.run('xdg-open', [File(path).parent.path]);
      }
    } catch (e) {
      debugPrint('Error revealing file: $e');
    }
  }

  Future<void> _exportBackup(BuildContext context) async {
    try {
      final path = await context.read<ChallanProvider>().exportBackup();
      if (!context.mounted) return;
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          title: const Row(
            children: [
              Icon(Icons.check_circle, color: AppColors.successText),
              SizedBox(width: 8),
              Text('Backup Exported Successfully!'),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Data backup JSON file saved successfully:'),
              const SizedBox(height: 8),
              SelectableText(
                path,
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
              ),
              const SizedBox(height: 12),
              const Text(
                'You can upload this exact .json file in "Restore Data" to recover or merge records at any time.',
                style: TextStyle(fontSize: 12, color: AppColors.grey),
              ),
            ],
          ),
          actions: [
            AppSecondaryButton(
              icon: Icons.folder_open,
              label: 'Show in Folder / Finder',
              onPressed: () => _revealFileInExplorer(path),
            ),
            AppPrimaryButton(
              label: AppStrings.ok,
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
              onPressed: () => Navigator.of(ctx).pop(),
            ),
          ],
        ),
      );
    } catch (e) {
      if (context.mounted) {
        AppSnackBar.showRaw(context, 
          SnackBar(content: Text('Export failed: $e')),
        );
      }
    }
  }

  void _showImportDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (_) => const ImportBackupDialog(),
    );
  }

  void _showResetConfirm(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reset to Sample Data?'),
        content: const Text(
          'This will restore default sample parties and challan records for OM Mavtar Group.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text(AppStrings.cancel),
          ),
          AppPrimaryButton(
            label: 'Reset Data',
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
            onPressed: () async {
              Navigator.of(ctx).pop();
              await context.read<ChallanProvider>().initialize();
              if (context.mounted) {
                AppSnackBar.showRaw(context, 
                  const SnackBar(content: Text('Sample data reloaded.')),
                );
              }
            },
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ChallanProvider>();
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
                title: 'Database & Data Safety',
                subtitle: 'Database stats, JSON backups, and restore.',
              ),
              const SizedBox(height: 20),
              AppCard(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.storage_outlined, color: AppColors.primary),
                        const SizedBox(width: 10),
                        const Text(
                          AppStrings.databaseOverviewTitle,
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        SizedBox(
                          width: isMobile ? double.infinity : 230,
                          child: AppKpiCard(
                            label: 'Active Challans',
                            value: '${provider.challans.length}',
                            icon: Icons.receipt_long,
                            color: AppColors.primary,
                          ),
                        ),
                        SizedBox(
                          width: isMobile ? double.infinity : 230,
                          child: AppKpiCard(
                            label: 'Registered Parties',
                            value: '${provider.parties.length}',
                            icon: Icons.people,
                            color: AppColors.primary,
                          ),
                        ),
                        SizedBox(
                          width: isMobile ? double.infinity : 230,
                          child: AppKpiCard(
                            label: 'Payment Receive',
                            value: '${provider.paymentReceiveEntries.length}',
                            icon: Icons.payments_outlined,
                            color: AppColors.successText,
                          ),
                        ),
                        SizedBox(
                          width: isMobile ? double.infinity : 230,
                          child: AppKpiCard(
                            label: 'Cashbook Entries',
                            value: '${provider.cashBookEntries.length}',
                            icon: Icons.account_balance_wallet_outlined,
                            color: AppColors.infoBlue,
                          ),
                        ),
                        SizedBox(
                          width: isMobile ? double.infinity : 230,
                          child: AppKpiCard(
                            label: 'P&L Entries',
                            value: '${provider.incomeExpenseEntries.length}',
                            icon: Icons.analytics_outlined,
                            color: AppColors.amberAccent,
                          ),
                        ),
                        SizedBox(
                          width: isMobile ? double.infinity : 230,
                          child: AppKpiCard(
                            label: 'Bank Accounts',
                            value: '${provider.bankAccounts.length}',
                            icon: Icons.account_balance_outlined,
                            color: AppColors.infoBlue,
                          ),
                        ),
                        SizedBox(
                          width: isMobile ? double.infinity : 230,
                          child: AppKpiCard(
                            label: 'Recycle Bin Items',
                            value: '${provider.recycleBinCount}',
                            icon: Icons.delete_outline,
                            color: provider.recycleBinCount > 0
                                ? AppColors.warningText
                                : AppColors.primary,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              AppCard(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.backup_outlined, color: AppColors.primary),
                        const SizedBox(width: 10),
                        const Text(
                          AppStrings.backupSafekeepingTitle,
                          style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Records are stored locally. Export JSON snapshot anytime or enable automatic daily backups (keeps last 10 snapshots).',
                      style: TextStyle(fontSize: 12.5, color: AppColors.grey),
                    ),
                    const SizedBox(height: 14),
                    Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.primary.withValues(alpha: 0.2)),
                        color: AppColors.primary.withValues(alpha: 0.05),
                      ),
                      child: SwitchListTile(
                        dense: true,
                        title: const Text(
                          'Auto Daily Local Backup (Last 10 Retained)',
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                        ),
                        subtitle: const Text(
                          'Saves a daily JSON snapshot in Documents/OM_Mavtar_Backups/AutoDaily/',
                          style: TextStyle(fontSize: 11.5),
                        ),
                        value: provider.autoBackupEnabled,
                        onChanged: (v) => provider.setAutoBackupEnabled(v),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 12,
                      runSpacing: 12,
                      children: [
                        AppPrimaryButton(
                          icon: Icons.download,
                          label: AppStrings.exportBackupJson,
                          onPressed: () => _exportBackup(context),
                        ),
                        AppSecondaryButton(
                          icon: Icons.save_alt,
                          label: 'Run Auto-Backup Now',
                          onPressed: () async {
                            final path = await provider.runAutoBackupNow();
                            if (!context.mounted) return;
                            if (path != null) {
                              AppSnackBar.show(
                                context,
                                message: 'Auto-backup saved: ${path.split(Platform.pathSeparator).last}',
                                backgroundColor: AppColors.cashInGreen,
                                icon: Icons.check_circle_outline,
                              );
                            }
                          },
                        ),
                        AppSecondaryButton(
                          icon: Icons.upload,
                          label: AppStrings.restoreData,
                          onPressed: () => _showImportDialog(context),
                        ),
                        AppDangerButton(
                          icon: Icons.restart_alt,
                          label: AppStrings.resetToSampleData,
                          onPressed: () => _showResetConfirm(context),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

