import 'dart:io';
import 'package:flutter/foundation.dart';

/// Centralized Google Drive configuration & folder isolation for OM Mavtar Khata Book.
class GoogleDriveConfig {
  GoogleDriveConfig._();

  /// True on Android/iOS mobile devices (read-only viewer, PDF export & cloud restore).
  static bool get isMobileDevice =>
      !kIsWeb && (Platform.isAndroid || Platform.isIOS);

  static bool get isDesktopDevice => !isMobileDevice;

  static const String appName = 'OM_Mavtar_KhataBook';
  static const String filePrefix = 'om_khatabook';
  static const String allowedDriveEmail = 'productionpulsee@gmail.com';
  static const String unauthorizedEmailError =
      'Only authorized backup Gmail ($allowedDriveEmail) is allowed.';

  /// Least-privilege non-destructive scope: only accesses files created/opened by this app.
  static const String driveScope = 'https://www.googleapis.com/auth/drive.file';
  static const List<String> oauthScopes = [
    driveScope,
    'openid',
    'email',
  ];

  /// Dedicated isolated root folder on Google Drive.
  static const String rootFolderName = '${appName}_Backups';
  static const String liveSyncFolderName = 'LiveSync';
  static const String activityLogsFolderName = 'ActivityLogs';
  static const String dailyFolderName = 'Daily';
  static const String weeklyFolderName = 'Weekly';
  static const String monthlyFolderName = 'Monthly';
  static const String yearlyFolderName = 'Yearly';

  /// LiveSync file names.
  static const String latestEncFileName = '${filePrefix}_latest.enc';
  static const String metaJsonFileName = '${filePrefix}_meta.json';
  static const String usersEncFileName = '${filePrefix}_users.enc';

  /// Android & Google Cloud Project identifiers.
  static const String androidPackageName = 'com.ommavtargroup.om_khatabook';
  static const String googleCloudProjectId = 'om-mavtar-khatabook';

  /// Desktop OAuth2 credentials passed via `--dart-define`.
  static const String desktopClientId = String.fromEnvironment(
    'GOOGLE_DESKTOP_CLIENT_ID',
    defaultValue: '',
  );
  static const String desktopClientSecret = String.fromEnvironment(
    'GOOGLE_DESKTOP_CLIENT_SECRET',
    defaultValue: '',
  );

  /// Auto-backup interval (12 hours) & manual backup cooldown (90 seconds).
  static const Duration autoBackupInterval = Duration(hours: 12);
  static const Duration manualBackupCooldown = Duration(seconds: 90);

  /// Fallback passphrase used when user has not set a custom sync passphrase.
  static const String defaultFallbackPassphrase =
      'OM_Mavtar_KhataBook_Cloud_AES256_v1_#519405';

  static bool isEmailAllowed(String? email) {
    if (email == null) return false;
    return email.trim().toLowerCase() == allowedDriveEmail.toLowerCase();
  }

  static bool get hasDesktopCredentials =>
      desktopClientId.trim().isNotEmpty && desktopClientSecret.trim().isNotEmpty;
}

