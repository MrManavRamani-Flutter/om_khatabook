import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../services/google_drive/drive_sync_manager.dart';
import '../../theme/app_colors.dart';

/// Compact Cloud Sync status badge for the top header bar.
class DriveSyncStatusBadge extends StatelessWidget {
  final VoidCallback onTap;

  const DriveSyncStatusBadge({super.key, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final mgr = context.watch<DriveSyncManager>();
    Color color;
    IconData icon;
    String label;

    switch (mgr.state) {
      case DriveSyncState.idle:
        if (mgr.hasUnbackedChanges) {
          color = AppColors.amberAccent;
          icon = Icons.cloud_upload_outlined;
          label = 'Pending Backup';
        } else {
          color = AppColors.cashInGreen;
          icon = Icons.cloud_done_outlined;
          label = 'Cloud Synced';
        }
        break;
      case DriveSyncState.syncing:
        color = AppColors.infoBlue;
        icon = Icons.cloud_sync_outlined;
        label = mgr.isConnecting
            ? 'Connecting...'
            : 'Sync ${(mgr.progress * 100).round()}%';
        break;
      case DriveSyncState.offlinePending:
        color = AppColors.amberAccent;
        icon = Icons.cloud_off_outlined;
        label = 'Backup Pending';
        break;
      case DriveSyncState.pausedAfterClear:
        color = AppColors.amberAccent;
        icon = Icons.pause_circle_outline;
        label = 'Sync Paused';
        break;
      case DriveSyncState.error:
        color = AppColors.overdueRed;
        icon = Icons.cloud_off_rounded;
        label = 'Sync Error';
        break;
      case DriveSyncState.disconnected:
        color = AppColors.grey;
        icon = Icons.cloud_queue_outlined;
        label = 'Drive Off';
        break;
    }

    return Padding(
      padding: const EdgeInsets.only(right: 4),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: color.withValues(alpha: 0.4)),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 14, color: color),
              const SizedBox(width: 4),
              Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

