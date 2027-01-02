import 'package:flutter/material.dart';
import '../theme/app_colors.dart';

class AppSnackBar {
  /// Computes a floating margin that anchors the SnackBar to the **top-right**
  /// corner of the screen so bottom Save buttons and table footers are never covered.
  static EdgeInsets topRightMargin(BuildContext context) {
    final mq = MediaQuery.of(context);
    final size = mq.size;
    final safeTop = mq.padding.top;
    final safeBottom = mq.padding.bottom;
    final bottomMargin =
        (size.height - safeTop - safeBottom - 116).clamp(16.0, double.infinity);
    final leftMargin = size.width >= 520
        ? (size.width - 420).clamp(16.0, double.infinity)
        : 16.0;
    return EdgeInsets.only(
      bottom: bottomMargin,
      left: leftMargin,
      right: 20,
    );
  }

  /// Shows any [SnackBar] anchored at the top-right corner of the viewport.
  static void showRaw(BuildContext context, SnackBar snackBar) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: snackBar.content,
        backgroundColor: snackBar.backgroundColor ?? const Color(0xFF1E293B),
        duration: snackBar.duration,
        action: snackBar.action,
        elevation: snackBar.elevation ?? 6,
        behavior: SnackBarBehavior.floating,
        margin: topRightMargin(context),
        padding: snackBar.padding ??
            const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        shape: snackBar.shape ??
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        showCloseIcon: snackBar.showCloseIcon,
        closeIconColor: snackBar.closeIconColor,
      ),
    );
  }

  /// Convenience helper for displaying a clean top-right notification.
  static void show(
    BuildContext context, {
    required String message,
    Color? backgroundColor,
    IconData? icon,
    Duration duration = const Duration(seconds: 3),
    SnackBarAction? action,
  }) {
    showRaw(
      context,
      SnackBar(
        duration: duration,
        backgroundColor: backgroundColor ?? const Color(0xFF1E293B),
        action: action,
        content: Row(
          children: [
            if (icon != null) ...[
              Icon(icon, size: 18, color: AppColors.white),
              const SizedBox(width: 10),
            ],
            Expanded(
              child: Text(
                message,
                style: const TextStyle(
                  color: AppColors.white,
                  fontWeight: FontWeight.w600,
                  fontSize: 12.5,
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Displays a modern, non-blocking top-right floating SnackBar for items
  /// moved to Recycle Bin with an immediate UNDO button and CLOSE (✕) button.
  static void showRecycleBinSnackBar(
    BuildContext context, {
    required String message,
    required VoidCallback onUndo,
    Duration duration = const Duration(seconds: 4),
  }) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger.hideCurrentSnackBar();

    messenger.showSnackBar(
      SnackBar(
        duration: duration,
        behavior: SnackBarBehavior.floating,
        elevation: 6,
        margin: topRightMargin(context),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        backgroundColor: const Color(0xFF1E293B),
        content: Row(
          children: [
            const Icon(Icons.delete_sweep_outlined, size: 20, color: AppColors.white),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(
                  color: AppColors.white,
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 8),
            InkWell(
              onTap: () {
                onUndo();
                messenger.hideCurrentSnackBar();
              },
              borderRadius: BorderRadius.circular(6),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: Colors.amberAccent.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: Colors.amberAccent.withValues(alpha: 0.4)),
                ),
                child: const Text(
                  'UNDO',
                  style: TextStyle(
                    color: Colors.amberAccent,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            InkWell(
              onTap: () => messenger.hideCurrentSnackBar(),
              borderRadius: BorderRadius.circular(14),
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: AppColors.white.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.close, size: 16, color: Colors.white70),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
