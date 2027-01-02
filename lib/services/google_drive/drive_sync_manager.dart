import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'drive_crypto_service.dart';
import 'google_drive_auth_service.dart';
import 'google_drive_config.dart';
import 'google_drive_service.dart';

enum DriveSyncState {
  disconnected,
  idle,
  syncing,
  offlinePending,
  pausedAfterClear,
  error,
}

typedef BackupJsonExporter = Future<String> Function();
typedef BackupJsonImporter = Future<void> Function(
  String jsonString, {
  required bool merge,
});
typedef ProgressCallback = void Function(double progress, String message);

/// Production-grade Google Drive Sync Manager handling:
/// - Encrypted LiveSync (`_latest.enc`, `_meta.json`, `_users.enc`)
/// - Daily (`Daily/<YYYY>/<MM>/`), Weekly, Monthly & Yearly snapshots
/// - Smart Merge inside `Isolate.run`
/// - Desktop 12-hour auto-backup + 90s manual cooldown
/// - Offline `pendingUserBackup` queue with auto-flush on reconnect
/// - Clear-all-local-data auto-restore pause guard
class DriveSyncManager extends ChangeNotifier {
  static const String _kLastBackupAt = 'om_drive_last_backup_at_v1';
  static const String _kLastBackupBy = 'om_drive_last_backup_by_v1';
  static const String _kLastSyncedSha256 = 'om_drive_last_sha256_v1';
  static const String _kPendingUserBackup = 'om_drive_pending_user_backup_v1';
  static const String _kAutoRestorePaused = 'om_drive_auto_restore_paused_v1';
  static const String _kAutoSyncEnabled = 'om_drive_auto_sync_enabled_v1';
  static const String _kCustomPassphrase = 'om_drive_custom_passphrase_v1';
  static const String _kSyncedTimestamps = 'om_drive_synced_timestamps_v1';
  static const String _kHasUnbackedChanges = 'om_drive_has_unbacked_changes_v1';

  final GoogleDriveAuthService auth;
  final GoogleDriveService drive;
  final FlutterSecureStorage _secureStorage;

  BackupJsonExporter? onExportLocalBackup;
  BackupJsonImporter? onImportLocalBackup;
  BackupJsonExporter? onExportUsersBackup;
  BackupJsonExporter? onExportActivityLogJson;
  String Function() currentUsernameProvider;

  SharedPreferences? _prefs;
  Timer? _autoBackupTimer;
  Timer? _changeDebounceTimer;
  StreamSubscription<List<ConnectivityResult>>? _connectivitySub;

  DriveSyncState _state = DriveSyncState.disconnected;
  double _progress = 0.0;
  String _statusMessage = 'Not connected';
  String? _lastError;
  DateTime? _lastBackupAt;
  String _lastBackupBy = 'OM MAVTAR';
  DateTime? _nextAutoBackupAt;
  DateTime? _lastManualBackupAt;
  String? _lastSyncedSha256;
  bool _autoRestorePausedAfterClear = false;
  bool _autoSyncEnabled = true;
  bool _hasPendingUserBackup = false;
  bool _isOnline = true;
  bool _isConnecting = false;
  bool _hasUnbackedChanges = false;
  String? _customPassphrase;
  Map<String, int> _syncedRecordTimestamps = {};

  factory DriveSyncManager({
    GoogleDriveAuthService? authService,
    GoogleDriveService? driveService,
    FlutterSecureStorage? secureStorage,
    BackupJsonExporter? onExportLocalBackup,
    BackupJsonImporter? onImportLocalBackup,
    BackupJsonExporter? onExportUsersBackup,
    BackupJsonExporter? onExportActivityLogJson,
    String Function()? currentUsernameProvider,
  }) {
    final resolvedAuth = authService ?? GoogleDriveAuthService();
    return DriveSyncManager._internal(
      secureStorage ?? const FlutterSecureStorage(),
      auth: resolvedAuth,
      drive: driveService ?? GoogleDriveService(resolvedAuth),
      onExportLocalBackup: onExportLocalBackup,
      onImportLocalBackup: onImportLocalBackup,
      onExportUsersBackup: onExportUsersBackup,
      onExportActivityLogJson: onExportActivityLogJson,
      currentUsernameProvider: currentUsernameProvider ?? (() => 'OM MAVTAR'),
    );
  }

  DriveSyncManager._internal(
    this._secureStorage, {
    required this.auth,
    required this.drive,
    this.onExportLocalBackup,
    this.onImportLocalBackup,
    this.onExportUsersBackup,
    this.onExportActivityLogJson,
    required this.currentUsernameProvider,
  });

  DriveSyncState get state => _state;
  double get progress => _progress;
  String get statusMessage => _statusMessage;
  String? get lastError => _lastError;
  DateTime? get lastBackupAt => _lastBackupAt;
  String get lastBackupBy => _lastBackupBy;
  DateTime? get nextAutoBackupAt => _nextAutoBackupAt;
  bool get autoRestorePausedAfterClear => _autoRestorePausedAfterClear;
  bool get autoSyncEnabled => _autoSyncEnabled;
  bool get hasPendingUserBackup => _hasPendingUserBackup;
  bool get isOnline => _isOnline;
  bool get isConnecting => _isConnecting;
  bool get isSyncing => _state == DriveSyncState.syncing;
  bool get isConnected => auth.isSignedIn;
  String? get connectedEmail => auth.signedInEmail;
  bool get hasCustomPassphrase =>
      _customPassphrase != null && _customPassphrase!.trim().isNotEmpty;
  bool get hasUnbackedChanges => _hasUnbackedChanges;
  bool get hasEverSynced =>
      _lastBackupAt != null || _syncedRecordTimestamps.isNotEmpty;
  int get syncedRecordCount => _syncedRecordTimestamps.length;

  /// Returns true if [id] was included in the last verified cloud backup/sync
  /// and has not been modified after that backup.
  bool isRecordBackedUp(String id, [DateTime? modifiedOrCreatedAt]) {
    if (_syncedRecordTimestamps.isEmpty) return false;
    final syncedMs = _syncedRecordTimestamps[id];
    if (syncedMs == null) return false;
    if (modifiedOrCreatedAt != null &&
        modifiedOrCreatedAt.millisecondsSinceEpoch > syncedMs) {
      return false;
    }
    return true;
  }

  Duration get manualCooldownRemaining {
    if (_lastManualBackupAt == null) return Duration.zero;
    final elapsed = DateTime.now().difference(_lastManualBackupAt!);
    final rem = GoogleDriveConfig.manualBackupCooldown - elapsed;
    return rem.isNegative ? Duration.zero : rem;
  }

  Future<void> initialize({SharedPreferences? prefs}) async {
    _prefs = prefs ?? await SharedPreferences.getInstance();
    _loadLocalMeta();

    try {
      _customPassphrase = await _secureStorage.read(key: _kCustomPassphrase);
    } catch (_) {}
    _customPassphrase ??= _prefs?.getString('fallback_$_kCustomPassphrase');

    final restored = await auth.initialize();
    _updateIdleState(restored);
    _startConnectivityWatcher();

    if (restored && auth.isDesktop && _autoSyncEnabled) {
      _scheduleDesktopAutoBackup();
    }
    notifyListeners();
  }

  void _loadLocalMeta() {
    final p = _prefs;
    if (p == null) return;
    final ts = p.getString(_kLastBackupAt);
    _lastBackupAt = ts != null ? DateTime.tryParse(ts) : null;
    _lastBackupBy = p.getString(_kLastBackupBy) ?? 'OM MAVTAR';
    _lastSyncedSha256 = p.getString(_kLastSyncedSha256);
    _autoRestorePausedAfterClear = p.getBool(_kAutoRestorePaused) ?? false;
    _autoSyncEnabled = p.getBool(_kAutoSyncEnabled) ?? true;
    final pending = p.getString(_kPendingUserBackup);
    _hasPendingUserBackup = pending != null && pending.isNotEmpty;
    _hasUnbackedChanges = p.getBool(_kHasUnbackedChanges) ?? false;
    final rawSynced = p.getString(_kSyncedTimestamps);
    if (rawSynced != null && rawSynced.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawSynced) as Map<String, dynamic>;
        _syncedRecordTimestamps = decoded.map(
          (k, v) => MapEntry(k, (v as num).toInt()),
        );
      } catch (_) {}
    }
  }

  Future<void> _recordSyncedIdsFromJson(String plainJson, DateTime syncTime) async {
    try {
      final decoded = jsonDecode(plainJson);
      if (decoded is! Map) return;
      final map = Map<String, dynamic>.from(decoded);
      final next = <String, int>{};
      final fallbackMs = syncTime.millisecondsSinceEpoch;
      const listKeys = [
        'challans',
        'parties',
        'paymentReceiveEntries',
        'cashBookEntries',
        'repeatedDesigns',
        'incomeExpenseEntries',
        'bankAccounts',
        'firms',
      ];
      for (final key in listKeys) {
        final rawList = map[key];
        if (rawList is! List) continue;
        for (final item in rawList) {
          if (item is Map) {
            final id = (item['id'] ?? '').toString().trim();
            if (id.isEmpty) continue;
            int ts = fallbackMs;
            for (final tf in ['lastModifiedAt', 'updatedAt', 'createdAt']) {
              final rawTs = item[tf]?.toString();
              if (rawTs != null && rawTs.isNotEmpty) {
                final dt = DateTime.tryParse(rawTs);
                if (dt != null) {
                  ts = dt.millisecondsSinceEpoch;
                  break;
                }
              }
            }
            next[id] = ts > fallbackMs ? ts : fallbackMs;
          }
        }
      }
      _syncedRecordTimestamps = next;
      _hasUnbackedChanges = false;
      await _prefs?.setString(_kSyncedTimestamps, jsonEncode(next));
      await _prefs?.setBool(_kHasUnbackedChanges, false);
    } catch (_) {}
  }

  void _updateIdleState(bool connected) {
    if (!connected) {
      _state = DriveSyncState.disconnected;
      _statusMessage = 'Not connected';
    } else if (_hasPendingUserBackup) {
      _state = DriveSyncState.offlinePending;
      _statusMessage = 'Offline — Backup pending';
    } else if (_autoRestorePausedAfterClear) {
      _state = DriveSyncState.pausedAfterClear;
      _statusMessage = 'Auto-restore paused after Clear All Data';
    } else {
      _state = DriveSyncState.idle;
      _statusMessage = 'Cloud synced';
    }
  }

  void _startConnectivityWatcher() {
    if (kIsWeb || Platform.environment.containsKey('FLUTTER_TEST')) return;
    try {
      _connectivitySub?.cancel();
      _connectivitySub = Connectivity().onConnectivityChanged.listen((results) {
        final online = results.any((r) => r != ConnectivityResult.none);
        final wasOffline = !_isOnline;
        _isOnline = online;
        if (!online && _hasPendingUserBackup) {
          _state = DriveSyncState.offlinePending;
          _statusMessage = 'Offline — Backup pending';
          notifyListeners();
        } else if (online && wasOffline && _hasPendingUserBackup && isConnected) {
          flushPendingUserBackup();
        }
      });
    } catch (_) {}
  }

  void _scheduleDesktopAutoBackup() {
    _autoBackupTimer?.cancel();
    if (!auth.isDesktop || !_autoSyncEnabled || !isConnected) {
      _nextAutoBackupAt = null;
      return;
    }
    _nextAutoBackupAt = DateTime.now().add(GoogleDriveConfig.autoBackupInterval);
    _autoBackupTimer = Timer.periodic(
      GoogleDriveConfig.autoBackupInterval,
      (_) async {
        _nextAutoBackupAt =
            DateTime.now().add(GoogleDriveConfig.autoBackupInterval);
        if (isConnected && !isSyncing) {
          await backupNow(isAuto: true, ignoreCooldown: true);
        }
      },
    );
  }

  Future<void> setAutoSyncEnabled(bool enabled) async {
    _autoSyncEnabled = enabled;
    await _prefs?.setBool(_kAutoSyncEnabled, enabled);
    if (enabled && isConnected && auth.isDesktop) {
      _scheduleDesktopAutoBackup();
    } else {
      _autoBackupTimer?.cancel();
      _nextAutoBackupAt = null;
    }
    notifyListeners();
  }

  Future<void> setCustomPassphrase(String? passphrase) async {
    final trimmed = passphrase?.trim() ?? '';
    _customPassphrase = trimmed.isEmpty ? null : trimmed;
    try {
      if (_customPassphrase == null) {
        await _secureStorage.delete(key: _kCustomPassphrase);
        await _prefs?.remove('fallback_$_kCustomPassphrase');
      } else {
        await _secureStorage.write(
          key: _kCustomPassphrase,
          value: _customPassphrase,
        );
      }
    } catch (_) {
      if (_customPassphrase == null) {
        await _prefs?.remove('fallback_$_kCustomPassphrase');
      } else {
        await _prefs?.setString('fallback_$_kCustomPassphrase', _customPassphrase!);
      }
    }
    notifyListeners();
  }

  Future<String> connectAuthorizedDrive() async {
    _lastError = null;
    _isConnecting = true;
    _setProgress(0.05, 'Waiting for Google sign-in in browser...');
    try {
      final email = await auth.signIn();
      drive.clearFolderCache();
      _setProgress(0.5, 'Preparing isolated Drive folders...');
      await drive.ensureFolderHierarchy();
      if (auth.isDesktop && _autoSyncEnabled) {
        _scheduleDesktopAutoBackup();
      }
      _setProgress(1.0, 'Connected as $email');
      _updateIdleState(true);
      notifyListeners();
      return email;
    } catch (e) {
      _lastError = e.toString().replaceFirst('Exception: ', '');
      _state = DriveSyncState.error;
      _statusMessage = _lastError!;
      notifyListeners();
      rethrow;
    } finally {
      _isConnecting = false;
      notifyListeners();
    }
  }

  Future<void> cancelConnect() async {
    await auth.cancelPendingSignIn();
    _isConnecting = false;
    _lastError = null;
    _updateIdleState(isConnected);
    notifyListeners();
  }

  Future<void> disconnectDrive() async {
    _autoBackupTimer?.cancel();
    _changeDebounceTimer?.cancel();
    _nextAutoBackupAt = null;
    drive.clearFolderCache();
    await auth.disconnect();
    _lastError = null;
    _updateIdleState(false);
    notifyListeners();
  }

  /// Called when user clears all local data: pauses auto-restore until manual sync.
  Future<void> pauseAutoRestoreAfterClear() async {
    _autoRestorePausedAfterClear = true;
    _hasUnbackedChanges = false;
    _syncedRecordTimestamps.clear();
    await _prefs?.setBool(_kAutoRestorePaused, true);
    await _prefs?.setBool(_kHasUnbackedChanges, false);
    await _prefs?.remove(_kSyncedTimestamps);
    if (isConnected) {
      _state = DriveSyncState.pausedAfterClear;
      _statusMessage = 'Auto-restore paused after Clear All Data';
    }
    notifyListeners();
  }

  /// Queues a user/profile backup locally if offline, or uploads immediately if online.
  Future<void> queueOrUploadUserBackup(String usersJson) async {
    await _prefs?.setString(_kPendingUserBackup, usersJson);
    _hasPendingUserBackup = true;

    if (!isConnected || !_isOnline) {
      _state = DriveSyncState.offlinePending;
      _statusMessage = 'Offline — Backup pending';
      notifyListeners();
      return;
    }

    await flushPendingUserBackup();
  }

  /// Flushes any queued offline user/profile backup to `LiveSync/_users.enc`.
  Future<bool> flushPendingUserBackup() async {
    final pending = _prefs?.getString(_kPendingUserBackup);
    if (pending == null || pending.isEmpty) {
      _hasPendingUserBackup = false;
      return true;
    }
    if (!isConnected) return false;

    try {
      final h = await drive.ensureFolderHierarchy();
      final encrypted = await DriveCryptoService.encryptJson(
        plainJson: pending,
        passphrase: _customPassphrase,
      );
      await drive.uploadTextFile(
        folderId: h.liveSyncId,
        fileName: GoogleDriveConfig.usersEncFileName,
        content: encrypted,
        mimeType: 'application/octet-stream',
      );
      await _prefs?.remove(_kPendingUserBackup);
      _hasPendingUserBackup = false;
      _updateIdleState(true);
      notifyListeners();
      return true;
    } catch (e) {
      _state = DriveSyncState.offlinePending;
      _statusMessage = 'Offline — Backup pending';
      _lastError = e.toString();
      notifyListeners();
      return false;
    }
  }

  /// Marks local data as modified since last cloud backup and schedules a
  /// debounced (45s) automatic cloud backup on Desktop when enabled.
  void scheduleAutoBackupOnChange() {
    if (!_hasUnbackedChanges && (_lastBackupAt != null || isConnected)) {
      _hasUnbackedChanges = true;
      _prefs?.setBool(_kHasUnbackedChanges, true);
      notifyListeners();
    }
    if (!auth.isDesktop ||
        !_autoSyncEnabled ||
        !isConnected ||
        isSyncing ||
        _autoRestorePausedAfterClear) {
      return;
    }
    _changeDebounceTimer?.cancel();
    _changeDebounceTimer = Timer(const Duration(seconds: 45), () async {
      if (!auth.isDesktop ||
          !_autoSyncEnabled ||
          !isConnected ||
          isSyncing ||
          _autoRestorePausedAfterClear) {
        return;
      }
      try {
        await backupNow(isAuto: true, ignoreCooldown: true);
      } catch (_) {}
    });
  }

  /// Full encrypted backup to LiveSync + Daily/Weekly/Monthly/Yearly snapshots + ActivityLogs.
  Future<bool> backupNow({
    bool isAuto = false,
    bool ignoreCooldown = false,
    ProgressCallback? onProgress,
  }) async {
    if (!isConnected) {
      throw const DriveAuthException('Connect Google Drive first.');
    }
    if (!isAuto && !ignoreCooldown && manualCooldownRemaining > Duration.zero) {
      final secs = manualCooldownRemaining.inSeconds;
      throw DriveAuthException(
        'Please wait ${secs}s before running another manual backup.',
      );
    }
    if (onExportLocalBackup == null) {
      throw StateError('Backup exporter not configured.');
    }

    void report(double p, String msg) {
      _setProgress(p, msg);
      onProgress?.call(p, msg);
    }

    _lastError = null;
    try {
      report(0.05, 'Checking for database changes...');
      final plainJson = await onExportLocalBackup!();
      final sha = DriveCryptoService.computeContentSha256(plainJson);
      if (isAuto && _lastSyncedSha256 != null && sha == _lastSyncedSha256) {
        report(1.0, 'No changes since last cloud backup');
        _updateIdleState(true);
        notifyListeners();
        return false;
      }

      report(0.25, 'Encrypting backup (AES-256-GCM)...');
      final encryptedPayload = await DriveCryptoService.encryptJson(
        plainJson: plainJson,
        passphrase: _customPassphrase,
      );

      report(0.45, 'Ensuring Drive folder hierarchy...');
      final hierarchy = await drive.ensureFolderHierarchy();
      final now = DateTime.now();
      final username = currentUsernameProvider();

      report(0.60, 'Uploading LiveSync backup...');
      await drive.uploadTextFile(
        folderId: hierarchy.liveSyncId,
        fileName: GoogleDriveConfig.latestEncFileName,
        content: encryptedPayload,
        mimeType: 'application/octet-stream',
      );

      final metaJson = jsonEncode({
        'app': GoogleDriveConfig.appName,
        'sha256': sha,
        'updatedAt': now.toUtc().toIso8601String(),
        'updatedBy': username,
        'platform': kIsWeb ? 'web' : Platform.operatingSystem,
        'isAuto': isAuto,
      });
      await drive.uploadTextFile(
        folderId: hierarchy.liveSyncId,
        fileName: GoogleDriveConfig.metaJsonFileName,
        content: metaJson,
      );

      if (onExportUsersBackup != null) {
        final usersJson = await onExportUsersBackup!();
        final encUsers = await DriveCryptoService.encryptJson(
          plainJson: usersJson,
          passphrase: _customPassphrase,
        );
        await drive.uploadTextFile(
          folderId: hierarchy.liveSyncId,
          fileName: GoogleDriveConfig.usersEncFileName,
          content: encUsers,
          mimeType: 'application/octet-stream',
        );
      }

      report(0.75, 'Saving Daily / Weekly / Monthly / Yearly snapshots...');
      await _uploadPeriodicSnapshots(
        hierarchy: hierarchy,
        now: now,
        encryptedPayload: encryptedPayload,
      );

      if (onExportActivityLogJson != null) {
        report(0.90, 'Uploading Activity Logs...');
        final logJson = await onExportActivityLogJson!();
        final dateTag = _formatYmd(now);
        await drive.uploadTextFile(
          folderId: hierarchy.activityLogsId,
          fileName: '${GoogleDriveConfig.filePrefix}_activity_$dateTag.json',
          content: logJson,
        );
      }

      if (_hasPendingUserBackup) {
        await flushPendingUserBackup();
      }

      _lastBackupAt = now;
      _lastBackupBy = username;
      _lastSyncedSha256 = sha;
      _autoRestorePausedAfterClear = false;
      if (!isAuto) {
        _lastManualBackupAt = now;
      }

      await _prefs?.setString(_kLastBackupAt, now.toIso8601String());
      await _prefs?.setString(_kLastBackupBy, username);
      await _prefs?.setString(_kLastSyncedSha256, sha);
      await _prefs?.setBool(_kAutoRestorePaused, false);
      await _recordSyncedIdsFromJson(plainJson, now);

      report(1.0, 'Backup complete (${_formatYmd(now)})');
      _updateIdleState(true);
      notifyListeners();
      return true;
    } catch (e) {
      _lastError = e.toString();
      _state = DriveSyncState.error;
      _statusMessage = 'Backup failed: $_lastError';
      notifyListeners();
      rethrow;
    }
  }

  Future<void> _uploadPeriodicSnapshots({
    required DriveFolderHierarchy hierarchy,
    required DateTime now,
    required String encryptedPayload,
  }) async {
    final dailyFolderId = await drive.ensureDailyDateFolder(now);
    final ymd = _formatYmd(now);
    final weekStr = _isoWeekTag(now);
    final monthStr =
        '${now.year}-${now.month.toString().padLeft(2, '0')}';
    final yearStr = '${now.year}';

    await Future.wait([
      drive.uploadTextFile(
        folderId: dailyFolderId,
        fileName: '${GoogleDriveConfig.filePrefix}_daily_$ymd.enc',
        content: encryptedPayload,
        mimeType: 'application/octet-stream',
      ),
      drive.uploadTextFile(
        folderId: hierarchy.weeklyId,
        fileName: '${GoogleDriveConfig.filePrefix}_weekly_$weekStr.enc',
        content: encryptedPayload,
        mimeType: 'application/octet-stream',
      ),
      drive.uploadTextFile(
        folderId: hierarchy.monthlyId,
        fileName: '${GoogleDriveConfig.filePrefix}_monthly_$monthStr.enc',
        content: encryptedPayload,
        mimeType: 'application/octet-stream',
      ),
      drive.uploadTextFile(
        folderId: hierarchy.yearlyId,
        fileName: '${GoogleDriveConfig.filePrefix}_yearly_$yearStr.enc',
        content: encryptedPayload,
        mimeType: 'application/octet-stream',
      ),
    ]);
  }

  /// Checks `om_khatabook_meta.json` first and skips redundant downloads if unchanged.
  /// When [force] is false, respects [autoRestorePausedAfterClear].
  Future<bool> syncAndMergeFromDrive({
    bool force = false,
    bool replaceLocal = false,
    ProgressCallback? onProgress,
  }) async {
    if (!isConnected) {
      throw const DriveAuthException('Connect Google Drive first.');
    }
    if (!force && _autoRestorePausedAfterClear) {
      _state = DriveSyncState.pausedAfterClear;
      _statusMessage = 'Auto-restore paused after Clear All Data';
      notifyListeners();
      return false;
    }
    if (onImportLocalBackup == null || onExportLocalBackup == null) {
      throw StateError('Backup importer/exporter not configured.');
    }

    void report(double p, String msg) {
      _setProgress(p, msg);
      onProgress?.call(p, msg);
    }

    _lastError = null;
    try {
      report(0.10, 'Checking remote metadata...');
      final meta = await drive.fetchLiveMeta();
      if (meta == null) {
        report(1.0, 'No remote LiveSync backup found yet.');
        _updateIdleState(true);
        notifyListeners();
        return false;
      }

      final remoteSha = meta['sha256']?.toString();
      if (!force &&
          !replaceLocal &&
          remoteSha != null &&
          remoteSha.isNotEmpty &&
          remoteSha == _lastSyncedSha256) {
        report(1.0, 'Already up to date (skipped redundant download).');
        _updateIdleState(true);
        notifyListeners();
        return false;
      }

      report(0.30, 'Downloading encrypted LiveSync backup...');
      final hierarchy = await drive.ensureFolderHierarchy();
      final latestFile = await drive.findItemInFolder(
        name: GoogleDriveConfig.latestEncFileName,
        parentId: hierarchy.liveSyncId,
      );
      if (latestFile == null) {
        report(1.0, 'Remote backup file not found.');
        _updateIdleState(true);
        notifyListeners();
        return false;
      }

      final encContent = await drive.downloadTextFile(latestFile.id);
      report(0.55, 'Decrypting backup (AES-256-GCM)...');
      final remoteJson = await DriveCryptoService.decryptJson(
        encryptedEnvelope: encContent,
        passphrase: _customPassphrase,
      );

      String jsonToImport = remoteJson;
      if (!replaceLocal) {
        report(0.75, 'Smart-merging local & cloud records...');
        final localJson = await onExportLocalBackup!();
        jsonToImport = await DriveCryptoService.smartMergeBackups(
          localJson: localJson,
          remoteJson: remoteJson,
        );
      }

      report(0.90, 'Applying merged database locally...');
      await onImportLocalBackup!(jsonToImport, merge: !replaceLocal);

      _autoRestorePausedAfterClear = false;
      if (remoteSha != null && remoteSha.isNotEmpty) {
        _lastSyncedSha256 = remoteSha;
        await _prefs?.setString(_kLastSyncedSha256, remoteSha);
      }
      final updatedAtStr = meta['updatedAt']?.toString();
      if (updatedAtStr != null) {
        _lastBackupAt = DateTime.tryParse(updatedAtStr) ?? DateTime.now();
        await _prefs?.setString(
          _kLastBackupAt,
          _lastBackupAt!.toIso8601String(),
        );
      }
      final updatedBy = meta['updatedBy']?.toString();
      if (updatedBy != null && updatedBy.isNotEmpty) {
        _lastBackupBy = updatedBy;
        await _prefs?.setString(_kLastBackupBy, updatedBy);
      }
      await _prefs?.setBool(_kAutoRestorePaused, false);
      await _recordSyncedIdsFromJson(jsonToImport, _lastBackupAt ?? DateTime.now());

      report(1.0, 'Cloud sync complete');
      _updateIdleState(true);
      notifyListeners();
      return true;
    } catch (e) {
      _lastError = e.toString();
      _state = DriveSyncState.error;
      _statusMessage = 'Sync failed: $_lastError';
      notifyListeners();
      rethrow;
    }
  }

  /// Restores a specific Daily/Weekly/Monthly/Yearly snapshot file from Drive.
  Future<void> restoreSnapshotFile(
    String fileId, {
    bool merge = true,
    ProgressCallback? onProgress,
  }) async {
    if (!isConnected) {
      throw const DriveAuthException('Connect Google Drive first.');
    }
    if (onImportLocalBackup == null || onExportLocalBackup == null) {
      throw StateError('Backup importer/exporter not configured.');
    }

    void report(double p, String msg) {
      _setProgress(p, msg);
      onProgress?.call(p, msg);
    }

    _lastError = null;
    try {
      report(0.20, 'Downloading snapshot from Drive...');
      final enc = await drive.downloadTextFile(fileId);

      report(0.50, 'Decrypting snapshot...');
      final remoteJson = await DriveCryptoService.decryptJson(
        encryptedEnvelope: enc,
        passphrase: _customPassphrase,
      );

      String finalJson = remoteJson;
      if (merge) {
        report(0.75, 'Smart-merging snapshot with local data...');
        final localJson = await onExportLocalBackup!();
        finalJson = await DriveCryptoService.smartMergeBackups(
          localJson: localJson,
          remoteJson: remoteJson,
        );
      }

      report(0.92, 'Restoring database...');
      await onImportLocalBackup!(finalJson, merge: merge);
      _autoRestorePausedAfterClear = false;
      await _prefs?.setBool(_kAutoRestorePaused, false);

      report(1.0, 'Snapshot restored cleanly');
      _updateIdleState(true);
      notifyListeners();
    } catch (e) {
      _lastError = e.toString();
      _state = DriveSyncState.error;
      _statusMessage = 'Restore failed: $_lastError';
      notifyListeners();
      rethrow;
    }
  }

  /// Verifies local database against Google Drive `om_khatabook_meta.json` SHA-256.
  Future<({bool matchesCloud, String message})> verifyCloudBackup() async {
    if (!isConnected) {
      throw const DriveAuthException('Connect Google Drive first.');
    }
    if (onExportLocalBackup == null) {
      throw StateError('Backup exporter not configured.');
    }
    final localJson = await onExportLocalBackup!();
    final localSha = DriveCryptoService.computeContentSha256(localJson);
    final meta = await drive.fetchLiveMeta();
    if (meta == null) {
      _hasUnbackedChanges = true;
      await _prefs?.setBool(_kHasUnbackedChanges, true);
      notifyListeners();
      return (
        matchesCloud: false,
        message: 'No backup found on Google Drive yet. Click "Backup Now" to upload.',
      );
    }
    final remoteSha = (meta['sha256'] ?? '').toString();
    if (remoteSha == localSha) {
      await _recordSyncedIdsFromJson(localJson, _lastBackupAt ?? DateTime.now());
      _lastSyncedSha256 = remoteSha;
      await _prefs?.setString(_kLastSyncedSha256, remoteSha);
      notifyListeners();
      return (
        matchesCloud: true,
        message: 'Verified: 100% of local data (${_syncedRecordTimestamps.length} records) is backed up on Google Drive.',
      );
    }
    _hasUnbackedChanges = true;
    await _prefs?.setBool(_kHasUnbackedChanges, true);
    notifyListeners();
    return (
      matchesCloud: false,
      message: 'Pending changes detected! Local database has new/edited data not yet backed up to Google Drive.',
    );
  }

  /// Lists snapshots for a period folder: `'daily'`, `'weekly'`, `'monthly'`, `'yearly'`.
  Future<List<DriveFileMetadata>> listSnapshots(String period) async {
    if (!isConnected) return const [];
    final h = await drive.ensureFolderHierarchy();
    switch (period) {
      case 'daily':
        final dailyMonthId = await drive.ensureDailyDateFolder(DateTime.now());
        return drive.listFilesInFolder(dailyMonthId);
      case 'weekly':
        return drive.listFilesInFolder(h.weeklyId);
      case 'monthly':
        return drive.listFilesInFolder(h.monthlyId);
      case 'yearly':
        return drive.listFilesInFolder(h.yearlyId);
      default:
        return drive.listFilesInFolder(h.liveSyncId);
    }
  }

  /// Auto-syncs on Mobile app open/resume (respects Clear All Data guard).
  Future<void> onAppResumed() async {
    if (!isConnected) return;
    if (_hasPendingUserBackup) {
      await flushPendingUserBackup();
    }
    if (auth.isMobile && !_autoRestorePausedAfterClear && _autoSyncEnabled) {
      try {
        await syncAndMergeFromDrive(force: false);
      } catch (e) {
        debugPrint('Mobile resume sync skipped: $e');
      }
    }
  }

  void _setProgress(double p, String msg) {
    _state = DriveSyncState.syncing;
    _progress = p.clamp(0.0, 1.0);
    _statusMessage = msg;
    notifyListeners();
  }

  static String _formatYmd(DateTime dt) =>
      '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';

  static String _isoWeekTag(DateTime dt) {
    final dayOfYear = int.parse(
      dt.difference(DateTime(dt.year, 1, 1)).inDays.toString(),
    ) +
        1;
    final week = ((dayOfYear - dt.weekday + 10) / 7).floor().clamp(1, 53);
    return '${dt.year}-W${week.toString().padLeft(2, '0')}';
  }

  @override
  void dispose() {
    _autoBackupTimer?.cancel();
    _changeDebounceTimer?.cancel();
    _connectivitySub?.cancel();
    super.dispose();
  }
}

