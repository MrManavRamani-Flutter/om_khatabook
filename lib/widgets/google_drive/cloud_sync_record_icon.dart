import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../services/google_drive/drive_sync_manager.dart';
import '../../theme/app_colors.dart';

/// Compact per-record cloud backup verification icon.
/// - Green cloud (`cloud_done_rounded`): verified in last cloud backup
/// - Amber cloud (`cloud_upload_outlined`): new or modified since last backup
class CloudSyncRecordIcon extends StatelessWidget {
  final String recordId;
  final DateTime? timestamp;
  final double size;

  const CloudSyncRecordIcon({
    super.key,
    required this.recordId,
    this.timestamp,
    this.size = 13,
  });

  @override
  Widget build(BuildContext context) {
    DriveSyncManager? mgr;
    try {
      mgr = context.watch<DriveSyncManager?>();
    } catch (_) {
      return const SizedBox.shrink();
    }
    if (mgr == null || (!mgr.isConnected && !mgr.hasEverSynced)) {
      return const SizedBox.shrink();
    }

    final isBackedUp = mgr.isRecordBackedUp(recordId, timestamp);
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: Tooltip(
        message: isBackedUp
            ? 'Backed up on Google Drive'
            : 'Pending Google Drive backup',
        child: Icon(
          isBackedUp ? Icons.cloud_done_rounded : Icons.cloud_upload_outlined,
          size: size,
          color: isBackedUp ? AppColors.cashInGreen : AppColors.amberAccent,
        ),
      ),
    );
  }
}

