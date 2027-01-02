import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'providers/auth_provider.dart';
import 'providers/challan_provider.dart';
import 'services/google_drive/drive_sync_manager.dart';
import 'services/storage_service.dart';
import 'theme/app_theme.dart';
import 'views/login_view.dart';
import 'views/main_layout.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final storageService = StorageService();
  await storageService.init();

  final challanProvider = ChallanProvider(storageService)..initialize();
  final authProvider = AuthProvider(storageService);

  // Wire audit logs from AuthProvider to ChallanProvider
  authProvider.onAuditLog = (entry) => challanProvider.addAuditLog(entry);
  await authProvider.initialize();

  final driveSyncManager = DriveSyncManager(
    onExportLocalBackup: () => storageService.exportBackupJson(),
    onImportLocalBackup: (jsonStr, {required bool merge}) async {
      await challanProvider.importBackupWithStrategy(
        jsonString: jsonStr,
        mode: merge ? BackupImportMode.merge : BackupImportMode.replace,
      );
      await authProvider.reloadFromStorage();
    },
    onExportUsersBackup: () async => jsonEncode({
      'users': authProvider.users.map((u) => u.toJson()).toList(),
      'exportedAt': DateTime.now().toIso8601String(),
    }),
    onExportActivityLogJson: () async => jsonEncode({
      'auditLogs': challanProvider.auditLogs.map((a) => a.toJson()).toList(),
      'exportedAt': DateTime.now().toIso8601String(),
    }),
    currentUsernameProvider: () =>
        authProvider.currentUser?.username ?? 'OM MAVTAR',
  );
  await driveSyncManager.initialize();

  challanProvider.addListener(() {
    if (!challanProvider.isLoading && !driveSyncManager.isSyncing) {
      driveSyncManager.scheduleAutoBackupOnChange();
    }
  });

  runApp(
    MultiProvider(
      providers: [
        Provider<StorageService>.value(value: storageService),
        ChangeNotifierProvider<ChallanProvider>.value(value: challanProvider),
        ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
        ChangeNotifierProvider<DriveSyncManager>.value(value: driveSyncManager),
      ],
      child: const OmKhataBookApp(),
    ),
  );
}

class OmKhataBookApp extends StatefulWidget {
  const OmKhataBookApp({super.key});

  @override
  State<OmKhataBookApp> createState() => _OmKhataBookAppState();
}

class _OmKhataBookAppState extends State<OmKhataBookApp> {
  AppLifecycleListener? _lifecycleListener;

  @override
  void initState() {
    super.initState();
    _lifecycleListener = AppLifecycleListener(
      onResume: () => context.read<DriveSyncManager>().onAppResumed(),
    );
  }

  @override
  void dispose() {
    _lifecycleListener?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final themeData = context.select<
        ChallanProvider,
        ({
          bool isDark,
          double uiScale,
          Color primary,
          Color success,
          Color warning,
          Color partial,
        })>((p) => (
          isDark: p.isDarkMode,
          uiScale: p.uiScale,
          primary: p.primaryColor,
          success: p.successColor,
          warning: p.warningColor,
          partial: p.partialColor,
        ));
    final isDark = themeData.isDark;
    final uiScale = themeData.uiScale;

    return MaterialApp(
      theme: AppTheme.buildTheme(
        isDark: false,
        primary: themeData.primary,
        success: themeData.success,
        warning: themeData.warning,
        partial: themeData.partial,
        uiScale: uiScale,
      ),
      darkTheme: AppTheme.buildTheme(
        isDark: true,
        primary: themeData.primary,
        success: themeData.success,
        warning: themeData.warning,
        partial: themeData.partial,
        uiScale: uiScale,
      ),
      themeMode: isDark ? ThemeMode.dark : ThemeMode.light,
      builder: (context, child) {
        final media = MediaQuery.of(context);
        return MediaQuery(
          data: media.copyWith(
            textScaler: TextScaler.linear(uiScale * 0.90),
          ),
          child: child ?? const SizedBox.shrink(),
        );
      },
      home: Consumer<AuthProvider>(
        builder: (context, auth, _) {
          if (!auth.isAuthenticated) {
            return const LoginView();
          }
          return const MainLayout();
        },
      ),
    );
  }
}
