import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../services/google_drive/drive_sync_manager.dart';
import '../../services/google_drive/google_drive_config.dart';
import '../../services/google_drive/google_drive_service.dart';
import '../../theme/app_colors.dart';
import '../../utils/formatters.dart';
import '../app_snack_bar.dart';
import '../common/app_ui.dart';
import '../password_confirmation_dialog.dart';

/// Full Google Drive Cloud Backup, Encryption, Smart Merge & Periodic Snapshot card
/// displayed inside Settings -> Backup & Database.
class GoogleDriveSyncCard extends StatefulWidget {
  const GoogleDriveSyncCard({super.key});

  @override
  State<GoogleDriveSyncCard> createState() => _GoogleDriveSyncCardState();
}

class _GoogleDriveSyncCardState extends State<GoogleDriveSyncCard> {
  String _snapshotPeriod = 'daily';
  List<DriveFileMetadata> _snapshots = const [];
  bool _loadingSnapshots = false;
  Timer? _countdownTicker;

  int _tickCount = 0;

  @override
  void initState() {
    super.initState();
    _countdownTicker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      _tickCount++;
      final mgr = context.read<DriveSyncManager>();
      if (mgr.manualCooldownRemaining > Duration.zero || _tickCount % 30 == 0) {
        setState(() {});
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final mgr = context.read<DriveSyncManager>();
      if (mgr.isConnected) {
        _loadSnapshots();
      }
    });
  }

  @override
  void dispose() {
    _countdownTicker?.cancel();
    super.dispose();
  }

  Future<void> _loadSnapshots() async {
    final mgr = context.read<DriveSyncManager>();
    if (!mgr.isConnected) return;
    setState(() => _loadingSnapshots = true);
    try {
      final list = await mgr.listSnapshots(_snapshotPeriod);
      if (mounted) setState(() => _snapshots = list);
    } catch (_) {
      if (mounted) setState(() => _snapshots = const []);
    } finally {
      if (mounted) setState(() => _loadingSnapshots = false);
    }
  }

  Future<void> _connect(DriveSyncManager mgr) async {
    try {
      final email = await mgr.connectAuthorizedDrive();
      if (!mounted) return;
      AppSnackBar.show(
        context,
        message: 'Connected to Google Drive ($email)',
        backgroundColor: AppColors.cashInGreen,
      );
      await _loadSnapshots();
    } catch (e) {
      if (!mounted) return;
      AppSnackBar.show(
        context,
        message: e.toString().replaceFirst('Exception: ', ''),
        backgroundColor: AppColors.overdueRed,
      );
    }
  }

  Future<void> _backupNow(DriveSyncManager mgr) async {
    try {
      await mgr.backupNow();
      if (!mounted) return;
      AppSnackBar.show(
        context,
        message: 'Encrypted backup & Daily/Weekly/Monthly/Yearly snapshots uploaded!',
        backgroundColor: AppColors.cashInGreen,
      );
      await _loadSnapshots();
    } catch (e) {
      if (!mounted) return;
      AppSnackBar.show(
        context,
        message: e.toString(),
        backgroundColor: AppColors.overdueRed,
      );
    }
  }

  Future<void> _syncFromDrive(
    DriveSyncManager mgr, {
    required bool replaceLocal,
  }) async {
    if (replaceLocal) {
      final ok = await promptPasswordConfirmation(
        context,
        title: 'Replace Local Data with Cloud?',
        message:
            'This will overwrite your local database with the latest encrypted Drive backup.',
        actionLabel: 'Replace Local',
        icon: Icons.cloud_download_outlined,
        iconColor: AppColors.warningText,
      );
      if (!ok || !mounted) return;
    }
    try {
      final changed = await mgr.syncAndMergeFromDrive(
        force: true,
        replaceLocal: replaceLocal,
      );
      if (!mounted) return;
      AppSnackBar.show(
        context,
        message: changed
            ? (replaceLocal
                ? 'Local database replaced from Drive!'
                : 'Cloud & local data smart-merged cleanly!')
            : mgr.statusMessage,
        backgroundColor: AppColors.cashInGreen,
      );
    } catch (e) {
      if (!mounted) return;
      AppSnackBar.show(
        context,
        message: 'Cloud sync failed: $e',
        backgroundColor: AppColors.overdueRed,
      );
    }
  }

  Future<void> _editPassphrase(DriveSyncManager mgr) async {
    final ctrl = TextEditingController();
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('AES-256-GCM Sync Passphrase'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Leave empty to use the built-in default encryption key, or set a custom passphrase (must match across Desktop & Mobile).',
              style: TextStyle(fontSize: 12),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: ctrl,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'Custom Sync Passphrase',
                hintText: 'Leave empty for default key',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          AppPrimaryButton(
            label: 'Save Key',
            onPressed: () => Navigator.of(ctx).pop(true),
          ),
        ],
      ),
    );
    if (saved == true) {
      await mgr.setCustomPassphrase(ctrl.text);
      if (mounted) {
        AppSnackBar.show(
          context,
          message: mgr.hasCustomPassphrase
              ? 'Custom encryption passphrase saved.'
              : 'Using built-in default encryption key.',
        );
      }
    }
    ctrl.dispose();
  }

  String _formatCountdown(DateTime? target) {
    if (target == null) return '-';
    final diff = target.difference(DateTime.now());
    if (diff.isNegative) return 'Due soon';
    final hrs = diff.inHours;
    final mins = diff.inMinutes.remainder(60);
    return '${hrs}h ${mins}m';
  }

  @override
  Widget build(BuildContext context) {
    final mgr = context.watch<DriveSyncManager>();
    final cooldown = mgr.manualCooldownRemaining;

    Color badgeColor;
    String badgeText;
    switch (mgr.state) {
      case DriveSyncState.idle:
        if (mgr.hasUnbackedChanges) {
          badgeColor = AppColors.amberAccent;
          badgeText = 'Pending Backup';
        } else {
          badgeColor = AppColors.cashInGreen;
          badgeText = 'Cloud Synced';
        }
        break;
      case DriveSyncState.syncing:
        badgeColor = AppColors.infoBlue;
        badgeText = mgr.isConnecting
            ? 'Connecting...'
            : 'Syncing ${(mgr.progress * 100).round()}%';
        break;
      case DriveSyncState.offlinePending:
        badgeColor = AppColors.amberAccent;
        badgeText = 'Offline — Backup pending';
        break;
      case DriveSyncState.pausedAfterClear:
        badgeColor = AppColors.amberAccent;
        badgeText = 'Auto-Restore Paused';
        break;
      case DriveSyncState.error:
        badgeColor = AppColors.overdueRed;
        badgeText = 'Sync Error';
        break;
      case DriveSyncState.disconnected:
        badgeColor = AppColors.grey;
        badgeText = 'Not Connected';
        break;
    }

    return AppCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.cloud_done_outlined, color: AppColors.primary),
              const SizedBox(width: 10),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Google Drive Cloud Backup & Sync (AES-256-GCM)',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      'Authorized Gmail: ${GoogleDriveConfig.allowedDriveEmail} • Folder: ${GoogleDriveConfig.rootFolderName}',
                      style: TextStyle(fontSize: 11.5, color: AppColors.grey),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: badgeColor.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: badgeColor.withValues(alpha: 0.45)),
                ),
                child: Text(
                  badgeText,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.bold,
                    color: badgeColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          if (mgr.isSyncing) ...[
            if (mgr.isConnecting)
              const LinearProgressIndicator()
            else
              TweenAnimationBuilder<double>(
                tween: Tween<double>(end: mgr.progress),
                duration: const Duration(milliseconds: 350),
                curve: Curves.easeOutCubic,
                builder: (_, val, _) => LinearProgressIndicator(value: val),
              ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: Text(
                    mgr.isConnecting
                        ? mgr.statusMessage
                        : '${(mgr.progress * 100).round()}% • ${mgr.statusMessage}',
                    style: TextStyle(fontSize: 12, color: AppColors.primary),
                  ),
                ),
                if (mgr.isConnecting)
                  TextButton.icon(
                    onPressed: () => mgr.cancelConnect(),
                    icon: const Icon(Icons.close, size: 16),
                    label: const Text('Cancel'),
                  ),
              ],
            ),
            const SizedBox(height: 12),
          ] else if (mgr.lastError != null) ...[
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.overdueRed.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: AppColors.overdueRed.withValues(alpha: 0.3),
                ),
              ),
              child: Text(
                mgr.lastError!,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.overdueRed,
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],
          if (GoogleDriveConfig.isMobileDevice) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: AppColors.infoBlue.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: AppColors.infoBlue.withValues(alpha: 0.3),
                ),
              ),
              child: const Row(
                children: [
                  Icon(
                    Icons.visibility_outlined,
                    size: 16,
                    color: AppColors.infoBlue,
                  ),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Mobile Read-Only Mode: View records, export PDFs, and sync/restore from Google Drive. Add, Edit & Delete are available on Desktop.',
                      style: TextStyle(fontSize: 11.5),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
          Wrap(
            spacing: 12,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (!mgr.isConnected)
                AppPrimaryButton(
                  icon: Icons.login_rounded,
                  label: 'Connect Google Drive (${GoogleDriveConfig.allowedDriveEmail})',
                  onPressed: mgr.isSyncing ? null : () => _connect(mgr),
                )
              else ...[
                if (!GoogleDriveConfig.isMobileDevice)
                  AppPrimaryButton(
                    icon: Icons.cloud_upload_outlined,
                    label: cooldown > Duration.zero
                        ? 'Backup Now (${cooldown.inSeconds}s)'
                        : 'Backup Now',
                    onPressed: mgr.isSyncing || cooldown > Duration.zero
                        ? null
                        : () => _backupNow(mgr),
                  ),
                AppSecondaryButton(
                  icon: Icons.merge_type_rounded,
                  label: 'Smart Merge from Drive',
                  onPressed: mgr.isSyncing
                      ? null
                      : () => _syncFromDrive(mgr, replaceLocal: false),
                ),
                AppSecondaryButton(
                  icon: Icons.cloud_download_outlined,
                  label: 'Replace Local from Drive',
                  onPressed: mgr.isSyncing
                      ? null
                      : () => _syncFromDrive(mgr, replaceLocal: true),
                ),
                AppSecondaryButton(
                  icon: Icons.verified_outlined,
                  label: 'Verify Backup',
                  onPressed: mgr.isSyncing
                      ? null
                      : () async {
                          try {
                            final res = await mgr.verifyCloudBackup();
                            if (!context.mounted) return;
                            AppSnackBar.show(
                              context,
                              message: res.message,
                              backgroundColor: res.matchesCloud
                                  ? AppColors.cashInGreen
                                  : AppColors.amberAccent,
                            );
                          } catch (e) {
                            if (!context.mounted) return;
                            AppSnackBar.show(
                              context,
                              message: 'Verification failed: $e',
                              backgroundColor: AppColors.overdueRed,
                            );
                          }
                        },
                ),
                AppSecondaryButton(
                  icon: Icons.key_outlined,
                  label: mgr.hasCustomPassphrase
                      ? 'Passphrase: Custom'
                      : 'Passphrase: Default',
                  onPressed: () => _editPassphrase(mgr),
                ),
                AppDangerButton(
                  icon: Icons.link_off_rounded,
                  label: 'Disconnect',
                  onPressed: mgr.isSyncing ? null : () => mgr.disconnectDrive(),
                ),
              ],
            ],
          ),
          if (mgr.isConnected) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: AppColors.primary.withValues(alpha: 0.2),
                ),
                color: AppColors.primary.withValues(alpha: 0.04),
              ),
              child: Column(
                children: [
                  SwitchListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      GoogleDriveConfig.isMobileDevice
                          ? 'Auto-Sync on App Open & Resume (Mobile)'
                          : 'Auto Cloud Backup (On Change & 12h Desktop)',
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: Text(
                      'Last backup: ${mgr.lastBackupAt != null ? "${Formatters.date(mgr.lastBackupAt!)} ${TimeOfDay.fromDateTime(mgr.lastBackupAt!).format(context)} By ${mgr.lastBackupBy}" : "Never"}'
                      '${mgr.nextAutoBackupAt != null ? "  •  Next auto: ${_formatCountdown(mgr.nextAutoBackupAt)}" : ""}',
                      style: const TextStyle(fontSize: 11.5),
                    ),
                    value: mgr.autoSyncEnabled,
                    onChanged: (v) => mgr.setAutoSyncEnabled(v),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                const Text(
                  'Periodic Cloud Snapshots:',
                  style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.bold),
                ),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'daily', label: Text('Daily')),
                    ButtonSegment(value: 'weekly', label: Text('Weekly')),
                    ButtonSegment(value: 'monthly', label: Text('Monthly')),
                    ButtonSegment(value: 'yearly', label: Text('Yearly')),
                  ],
                  selected: {_snapshotPeriod},
                  onSelectionChanged: (s) {
                    setState(() => _snapshotPeriod = s.first);
                    _loadSnapshots();
                  },
                ),
                IconButton(
                  tooltip: 'Refresh Snapshots',
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  onPressed: _loadingSnapshots ? null : _loadSnapshots,
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (_loadingSnapshots)
              const Padding(
                padding: EdgeInsets.all(12),
                child: Center(child: CircularProgressIndicator()),
              )
            else if (_snapshots.isEmpty)
              const Padding(
                padding: EdgeInsets.all(8),
                child: Text(
                  'No snapshots in this folder yet. Click "Backup Now" to create Daily, Weekly, Monthly & Yearly snapshots.',
                  style: TextStyle(fontSize: 12, color: AppColors.grey),
                ),
              )
            else
              Container(
                constraints: const BoxConstraints(maxHeight: 200),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: AppColors.dividerLine(context, alpha: 0.2),
                  ),
                ),
                child: ListView.separated(
                  shrinkWrap: true,
                  itemCount: _snapshots.length,
                  separatorBuilder: (_, _) => Divider(
                    height: 1,
                    color: AppColors.dividerLine(context, alpha: 0.12),
                  ),
                  itemBuilder: (_, idx) {
                    final f = _snapshots[idx];
                    return ListTile(
                      dense: true,
                      leading: Icon(
                        Icons.lock_outline_rounded,
                        size: 16,
                        color: AppColors.primary,
                      ),
                      title: Text(
                        f.name,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      subtitle: Text(
                        f.modifiedTime != null
                            ? Formatters.date(f.modifiedTime!.toLocal())
                            : '',
                        style: const TextStyle(fontSize: 11),
                      ),
                      trailing: TextButton.icon(
                        icon: const Icon(Icons.restore_rounded, size: 15),
                        label: const Text(
                          'Merge Restore',
                          style: TextStyle(fontSize: 11.5),
                        ),
                        onPressed: mgr.isSyncing
                            ? null
                            : () async {
                                try {
                                  await mgr.restoreSnapshotFile(
                                    f.id,
                                    merge: true,
                                  );
                                  if (!context.mounted) return;
                                  AppSnackBar.show(
                                    context,
                                    message: 'Snapshot "${f.name}" smart-merged cleanly!',
                                    backgroundColor: AppColors.cashInGreen,
                                  );
                                } catch (e) {
                                  if (!context.mounted) return;
                                  AppSnackBar.show(
                                    context,
                                    message: 'Snapshot restore failed: $e',
                                    backgroundColor: AppColors.overdueRed,
                                  );
                                }
                              },
                      ),
                    );
                  },
                ),
              ),
          ],
        ],
      ),
    );
  }
}

