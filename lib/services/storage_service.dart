import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import '../data/database_helper.dart';
import '../models/app_user.dart';
import '../models/audit_log_entry.dart';
import '../models/bank_account.dart';
import '../models/cash_book_entry.dart';
import '../models/challan_entry.dart';
import '../models/income_expense_entry.dart';
import '../models/ledger_category_item.dart';
import '../models/party.dart';

class StorageService {
  static const String _keyParties = 'om_parties_v2';
  static const String _keyChallans = 'om_challans_v2';
  static const String _keyThemeMode = 'om_theme_mode_v2';
  static const String _keyFirstRun = 'om_first_run_v2';
  static const String _keyLedgerViewMode = 'om_ledger_view_mode_v2';
  static const String _keyPartyViewMode = 'om_party_view_mode_v2';
  static const String _keyTextCasingRule = 'om_text_casing_rule_v2';
  static const String _keyCleanMigration = 'om_clean_parties_v3';
  static const String _keyAppLogoBase64 = 'om_app_logo_base64_v2';
  static const String _keySelectedLogoPreset = 'om_selected_logo_preset_v1';
  static const String _keyProfileLogoBase64 = 'om_profile_logo_base64_v2';
  static const String _keyPdfBillTitle = 'om_pdf_bill_title_v1';
  static const String _keyPdfPageFormat = 'om_pdf_page_format_v1';
  static const String _keyPdfShowLogo = 'om_pdf_show_logo_v1';
  static const String _keyPdfShowBankDetails = 'om_pdf_show_bank_v1';
  static const String _keyPdfShowQrCode = 'om_pdf_show_qr_v1';
  static const String _keyPdfShowTerms = 'om_pdf_show_terms_v1';
  static const String _keyPdfTermsText = 'om_pdf_terms_text_v1';
  static const String _keyAutoSyncCashToCashbook = 'om_auto_sync_cash_cashbook_v1';
  static const String _keyCompanyName = 'om_company_name_v2';
  static const String _keyCompanyTagline = 'om_company_tagline_v2';
  static const String _keyCompanyAddress = 'om_company_address';
  static const String _keyCompanyGstin = 'om_company_gstin';
  static const String _keyCompanyPhone = 'om_company_phone';
  static const String _keyCompanyEmail = 'om_company_email';
  static const String _keyBankName = 'om_company_bank_name';
  static const String _keyBankAccountNo = 'om_company_bank_account';
  static const String _keyBankIfsc = 'om_company_bank_ifsc';
  static const String _keyBankBranch = 'om_company_bank_branch';
  static const String _keyAdminName = 'om_admin_name_v2';
  static const String _keyAdminRole = 'om_admin_role_v2';
  static const String _keySidebarCollapsed = 'om_sidebar_collapsed_v2';
  static const String _keyUsers = 'om_users_v2';
  static const String _keyActiveSession = 'om_active_session_v2';
  static const String _keyAuditLogs = 'om_audit_logs_v2';
  static const String _keyRolePermissions = 'om_role_permissions_v2';
  static const String _keyCustomRoles = 'om_custom_roles_v2';
  static const String _keyIncomeExpenseEntries = 'om_income_expense_entries_v1';
  static const String _keyLedgerCategoryItems = 'om_ledger_category_items_v1';
  static const String _keyChallanDescriptions = 'om_challan_descriptions_v1';
  static const String _keyChallanSizes = 'om_challan_sizes_v1';
  static const String _keyBankAccounts = 'om_bank_accounts_v1';
  static const String _keyLastUsedChallanDate = 'om_last_used_challan_date_v1';
  static const String _keyCashBookEntries = 'om_cash_book_entries_v1';
  static const String _keyCashBookAlertLimit = 'om_cash_book_alert_limit_v1';
  static const String _keyUiScale = 'om_ui_scale_v1';

  late SharedPreferences _prefs;
  final DatabaseHelper _db;

  StorageService({bool useInMemoryDb = false})
      : _db = DatabaseHelper(inMemory: useInMemoryDb);

  DatabaseHelper get db => _db;

  Future<void> init() async {
    _prefs = await SharedPreferences.getInstance();
    await migrateDatabase();
    await _migratePrefsToSqliteIfNeeded();
  }

  /// One-time seamless migration of legacy SharedPreferences JSON lists
  /// into indexed SQLite tables so 1L–10L records never hit JSON size limits.
  Future<void> _migratePrefsToSqliteIfNeeded() async {
    try {
      final dbChallans = await _db.countChallans(isDeleted: false) +
          await _db.countChallans(isDeleted: true);
      final dbParties = await _db.countParties(isDeleted: false) +
          await _db.countParties(isDeleted: true);

      if (dbParties == 0) {
        final legacyParties = _safeDecodeList(
          _prefs.getString(_keyParties),
          Party.fromJson,
          'parties',
        );
        if (legacyParties.isNotEmpty) {
          await _db.replaceAllParties(legacyParties);
        }
      }

      if (dbChallans == 0) {
        final legacyChallans = _safeDecodeList(
          _prefs.getString(_keyChallans),
          ChallanEntry.fromJson,
          'challans',
        );
        if (legacyChallans.isNotEmpty) {
          await _db.replaceAllChallans(legacyChallans);
        }
      }

      if ((await _db.loadLedgerItems()).isEmpty) {
        final legacyLedger = _safeDecodeList(
          _prefs.getString(_keyIncomeExpenseEntries),
          IncomeExpenseEntry.fromJson,
          'income/expense',
        );
        if (legacyLedger.isNotEmpty) {
          await _db.replaceAllLedgerItems(legacyLedger);
        }
      }

      if ((await _db.loadCashBookEntries()).isEmpty) {
        final legacyCash = _safeDecodeList(
          _prefs.getString(_keyCashBookEntries),
          CashBookEntry.fromJson,
          'cashbook',
        );
        if (legacyCash.isNotEmpty) {
          await _db.replaceAllCashBookEntries(legacyCash);
        }
      }

      if ((await _db.loadBanks()).isEmpty) {
        final legacyBanks = _safeDecodeList(
          _prefs.getString(_keyBankAccounts),
          BankAccount.fromJson,
          'banks',
        );
        if (legacyBanks.isNotEmpty) {
          await _db.replaceAllBanks(legacyBanks);
        }
      }

      if ((await _db.loadCategories()).isEmpty) {
        final legacyCats = _safeDecodeList(
          _prefs.getString(_keyLedgerCategoryItems),
          LedgerCategoryItem.fromJson,
          'categories',
        );
        if (legacyCats.isNotEmpty) {
          await _db.replaceAllCategories(legacyCats);
        }
      }

      if ((await _db.loadAuditLogs()).isEmpty) {
        final legacyLogs = _safeDecodeList(
          _prefs.getString(_keyAuditLogs),
          AuditLogEntry.fromJson,
          'audit logs',
        );
        if (legacyLogs.isNotEmpty) {
          await _db.replaceAllAuditLogs(legacyLogs);
        }
      }
    } catch (e) {
      debugPrint('SQLite migration warning: $e');
    }
  }

  /// Automatically discovers and upgrades database schemas, legacy keys,
  /// and missing fields when installing or updating across systems.
  Future<void> migrateDatabase() async {
    try {
      // 1. Migrate legacy party keys (e.g. from v1.0.0 or pre-v2 builds)
      final currentPartiesStr = _prefs.getString(_keyParties);
      if (currentPartiesStr == null || currentPartiesStr.trim() == '[]' || currentPartiesStr.isEmpty) {
        final legacyPartiesStr = _prefs.getString('om_parties') ?? _prefs.getString('om_parties_data');
        if (legacyPartiesStr != null && legacyPartiesStr.isNotEmpty && legacyPartiesStr.trim() != '[]') {
          await _prefs.setString(_keyParties, legacyPartiesStr);
          debugPrint('Successfully migrated legacy parties into $_keyParties');
        }
      }

      // 2. Migrate legacy challans or transactions
      final currentChallansStr = _prefs.getString(_keyChallans);
      if (currentChallansStr == null || currentChallansStr.trim() == '[]' || currentChallansStr.isEmpty) {
        final legacyChallansStr = _prefs.getString('om_challans');
        if (legacyChallansStr != null && legacyChallansStr.isNotEmpty && legacyChallansStr.trim() != '[]') {
          await _prefs.setString(_keyChallans, legacyChallansStr);
          debugPrint('Successfully migrated legacy challans into $_keyChallans');
        } else {
          final legacyTxStr = _prefs.getString('om_transactions_data');
          if (legacyTxStr != null && legacyTxStr.isNotEmpty && legacyTxStr.trim() != '[]') {
            try {
              final List txList = jsonDecode(legacyTxStr) as List;
              final converted = txList.map((tx) {
                if (tx is Map) {
                  final m = Map<String, dynamic>.from(tx);
                  final amt = (m['amount'] as num?)?.toDouble() ?? 0.0;
                  return {
                    'id': m['id'] ?? 'migrated_${DateTime.now().millisecondsSinceEpoch}',
                    'challanNo': m['referenceNo'] ?? m['id'] ?? 'CH-LEGACY',
                    'partyId': m['partyId'] ?? '',
                    'partyName': m['partyName'] ?? 'Legacy Party',
                    'date': m['date'] ?? DateTime.now().toIso8601String(),
                    'challanAmount': amt,
                    'hasGstBill': false,
                    'gstRate': 0.0,
                    'gstAmount': 0.0,
                    'finalAmount': amt,
                    'paidAmount': amt,
                    'paymentOption': 'cash',
                    'paymentStatus': 'paid',
                    'notes': m['description'] ?? 'Migrated legacy transaction',
                    'createdAt': m['createdAt'] ?? DateTime.now().toIso8601String(),
                    'createdBy': 'OM MAVTAR',
                  };
                }
                return tx;
              }).toList();
              await _prefs.setString(_keyChallans, jsonEncode(converted));
              debugPrint('Successfully converted legacy transactions into $_keyChallans');
            } catch (e) {
              debugPrint('Error converting legacy transactions: $e');
            }
          }
        }
      }

      // 2b. Auto-discover exported backup file if active database has 0 challans
      // Only run in live app environment, skip during unit test execution
      final isTestEnv = Platform.environment.containsKey('FLUTTER_TEST');
      if (!isTestEnv) {
        final challansCheck = _prefs.getString(_keyChallans);
        if (challansCheck == null || challansCheck.trim() == '[]' || challansCheck.isEmpty) {
          final recentBackups = await getRecentBackupFiles();
          for (final backupFile in recentBackups) {
            try {
              if (await backupFile.exists()) {
                final content = await backupFile.readAsString();
                final dynamic decoded = jsonDecode(content);
                if (decoded is Map<String, dynamic>) {
                  final cList = decoded['challans'];
                  final pList = decoded['parties'];
                  if (cList is List && cList.isNotEmpty) {
                    await _prefs.setString(_keyChallans, jsonEncode(cList));
                    if (pList is List && pList.isNotEmpty) {
                      await _prefs.setString(_keyParties, jsonEncode(pList));
                    }
                    debugPrint('Auto-restored ${cList.length} challans and ${(pList as List?)?.length ?? 0} parties from backup: ${backupFile.path}');
                    break;
                  }
                }
              }
            } catch (e) {
              debugPrint('Error inspecting backup file ${backupFile.path}: $e');
            }
          }
        }
      }

      // 3. Upgrade existing challans schema (ensure paidAmount & createdBy = OM MAVTAR)
      final existingChallansJson = _prefs.getString(_keyChallans);
      if (existingChallansJson != null && existingChallansJson.isNotEmpty) {
        try {
          final List list = jsonDecode(existingChallansJson) as List;
          bool modified = false;
          final upgraded = list.map((item) {
            if (item is Map) {
              final m = Map<String, dynamic>.from(item);
              // Ensure discountAmount
              if (!m.containsKey('discountAmount') || m['discountAmount'] == null) {
                final disc = (m['discount'] as num?)?.toDouble() ?? 0.0;
                m['discountAmount'] = disc;
                modified = true;
              }
              // Ensure notes
              if (!m.containsKey('notes') || m['notes'] == null) {
                m['notes'] = m['note'] ?? m['remarks'] ?? m['description'] ?? '';
                modified = true;
              }
              // Ensure paymentDueDate from dueDate if present
              if (!m.containsKey('paymentDueDate') && m.containsKey('dueDate')) {
                m['paymentDueDate'] = m['dueDate'];
                modified = true;
              }
              if (!m.containsKey('paidAmount') || m['paidAmount'] == null) {
                final status = (m['paymentStatus'] as String?)?.toLowerCase();
                final finalAmt = (m['finalAmount'] as num?)?.toDouble() ??
                    (m['challanAmount'] as num?)?.toDouble() ??
                    0.0;
                if (status == 'paid') {
                  m['paidAmount'] = finalAmt;
                } else if (status == 'pending' || status == 'unpaid' || status == 'warning') {
                  m['paidAmount'] = 0.0;
                } else {
                  m['paidAmount'] = finalAmt;
                }
                modified = true;
              }
              if (m['createdBy'] == null ||
                  m['createdBy'] == 'system' ||
                  m['createdBy'] == 'developer' ||
                  m['createdBy'] == 'admin') {
                m['createdBy'] = 'OM MAVTAR';
                modified = true;
              }
              return m;
            }
            return item;
          }).toList();
          if (modified) {
            await _prefs.setString(_keyChallans, jsonEncode(upgraded));
            debugPrint('Upgraded existing challan entries schema (paidAmount & createdBy).');
          }
        } catch (e) {
          debugPrint('Error upgrading existing challans: $e');
        }
      }

      // 4. Migrate legacy users if needed
      final currentUsersStr = _prefs.getString(_keyUsers);
      if (currentUsersStr == null || currentUsersStr.trim() == '[]') {
        final legacyUsers = _prefs.getString('om_users');
        if (legacyUsers != null && legacyUsers.isNotEmpty) {
          await _prefs.setString(_keyUsers, legacyUsers);
        }
      }

      // 5. Migrate active session: normalize any developer/admin to OMMAVTAR36
      final sessionStr = _prefs.getString(_keyActiveSession) ?? _prefs.getString('om_active_session');
      if (sessionStr != null && sessionStr.isNotEmpty) {
        try {
          final sessionMap = jsonDecode(sessionStr) as Map<String, dynamic>;
          sessionMap['id'] = 'user_ommavtar36';
          sessionMap['username'] = 'OMMAVTAR36';
          sessionMap['displayName'] = 'OM MAVTAR';
          sessionMap['password'] = 'OMMAVTAR36';
          sessionMap['role'] = 'admin';
          sessionMap['roleId'] = 'admin';
          sessionMap['createdAt'] = sessionMap['createdAt'] ?? DateTime.now().toIso8601String();
          sessionMap['createdBy'] = 'system';
          await _prefs.setString(_keyActiveSession, jsonEncode(sessionMap));
        } catch (e) {
          debugPrint('Session admin migration warning: $e');
        }
      }

      // 6. Migrate branding settings if existing in old non-v2 keys
      if (_prefs.getString(_keyCompanyName) == null) {
        final oldName = _prefs.getString('om_company_name');
        if (oldName != null) await _prefs.setString(_keyCompanyName, oldName);
      }
      if (_prefs.getString(_keyCompanyTagline) == null) {
        final oldTagline = _prefs.getString('om_company_tagline');
        if (oldTagline != null) await _prefs.setString(_keyCompanyTagline, oldTagline);
      }
      if (_prefs.getString(_keyAppLogoBase64) == null) {
        final oldLogo = _prefs.getString('om_app_logo_base64');
        if (oldLogo != null) await _prefs.setString(_keyAppLogoBase64, oldLogo);
      }
      if (_prefs.getString(_keyProfileLogoBase64) == null) {
        final oldProfileLogo = _prefs.getString('om_profile_logo_base64');
        if (oldProfileLogo != null) await _prefs.setString(_keyProfileLogoBase64, oldProfileLogo);
      }

      // 7. Stamp current database schema version
      await _prefs.setString('om_database_version', '2.1.0');
    } catch (e) {
      debugPrint('Database migration error: $e');
    }
  }

  bool get isFirstRun => !(_prefs.getBool(_keyFirstRun) ?? false);

  Future<void> markFirstRunComplete() async {
    await _prefs.setBool(_keyFirstRun, true);
  }

  bool get isCleanDataMigrated => _prefs.getBool(_keyCleanMigration) ?? false;

  Future<void> markCleanDataMigrated() async {
    await _prefs.setBool(_keyCleanMigration, true);
  }

  // --- THEME ---
  bool get isDarkMode => _prefs.getBool(_keyThemeMode) ?? false;
  Future<void> setDarkMode(bool value) async {
    await _prefs.setBool(_keyThemeMode, value);
  }

  // --- GLOBAL UI & FONT SCALE ---
  double get uiScale {
    final val = _prefs.getDouble(_keyUiScale) ?? 1.0;
    return val.clamp(0.85, 1.25);
  }

  Future<void> setUiScale(double scale) async {
    await _prefs.setDouble(_keyUiScale, scale.clamp(0.85, 1.25));
  }

  // --- VIEW MODE (TABLE / CARDS / COMPACT) ---
  String get ledgerViewMode => _prefs.getString(_keyLedgerViewMode) ?? 'table';
  Future<void> setLedgerViewMode(String mode) async {
    await _prefs.setString(_keyLedgerViewMode, mode);
  }

  String get partyViewMode => _prefs.getString(_keyPartyViewMode) ?? 'table';
  Future<void> setPartyViewMode(String mode) async {
    await _prefs.setString(_keyPartyViewMode, mode);
  }

  // --- COLLAPSIBLE SIDEBAR ---
  bool get isSidebarCollapsed => _prefs.getBool(_keySidebarCollapsed) ?? false;
  Future<void> setSidebarCollapsed(bool value) async {
    await _prefs.setBool(_keySidebarCollapsed, value);
  }

  // --- TEXT CASING PREFERENCE (UPPERCASE DEFAULT) ---
  String get textCasingStyle => _prefs.getString(_keyTextCasingRule) ?? 'uppercase';
  Future<void> setTextCasingStyle(String style) async {
    await _prefs.setString(_keyTextCasingRule, style);
  }

  // --- BRANDING & LOGOS (SIDEBAR & PROFILE) ---
  String get appLogoBase64 => _prefs.getString(_keyAppLogoBase64) ?? '';
  Future<void> setAppLogoBase64(String base64) async {
    await _prefs.setString(_keyAppLogoBase64, base64);
  }

  static const String defaultLogoAsset = 'assets/logo/app_logo.png';
  static const String classicLogoAsset = 'assets/logo/app_logo_classic.png';
  static const String defaultPdfTerms =
      '1. Goods once sold will not be taken back or exchanged.\n'
      '2. Please verify quantity & description at delivery.\n'
      '3. Commercial Challan / Bill for business accounting only.';

  String get selectedLogoPreset =>
      _prefs.getString(_keySelectedLogoPreset) ?? defaultLogoAsset;
  Future<void> setSelectedLogoPreset(String assetPath) async {
    await _prefs.setString(_keySelectedLogoPreset, assetPath);
  }

  String get pdfBillTitle => _prefs.getString(_keyPdfBillTitle) ?? '';
  Future<void> setPdfBillTitle(String title) async {
    await _prefs.setString(_keyPdfBillTitle, title);
  }

  String get pdfPageFormat => _prefs.getString(_keyPdfPageFormat) ?? 'a4';
  Future<void> setPdfPageFormat(String format) async {
    await _prefs.setString(_keyPdfPageFormat, format);
  }

  bool get pdfShowLogo => _prefs.getBool(_keyPdfShowLogo) ?? true;
  Future<void> setPdfShowLogo(bool show) async {
    await _prefs.setBool(_keyPdfShowLogo, show);
  }

  bool get pdfShowBankDetails => _prefs.getBool(_keyPdfShowBankDetails) ?? true;
  Future<void> setPdfShowBankDetails(bool show) async {
    await _prefs.setBool(_keyPdfShowBankDetails, show);
  }

  bool get pdfShowQrCode => _prefs.getBool(_keyPdfShowQrCode) ?? true;
  Future<void> setPdfShowQrCode(bool show) async {
    await _prefs.setBool(_keyPdfShowQrCode, show);
  }

  bool get pdfShowTerms => _prefs.getBool(_keyPdfShowTerms) ?? true;
  Future<void> setPdfShowTerms(bool show) async {
    await _prefs.setBool(_keyPdfShowTerms, show);
  }

  String get pdfTermsText =>
      _prefs.getString(_keyPdfTermsText) ?? defaultPdfTerms;
  Future<void> setPdfTermsText(String text) async {
    await _prefs.setString(_keyPdfTermsText, text);
  }

  bool get autoSyncCashToCashbook =>
      _prefs.getBool(_keyAutoSyncCashToCashbook) ?? true;
  Future<void> setAutoSyncCashToCashbook(bool value) async {
    await _prefs.setBool(_keyAutoSyncCashToCashbook, value);
  }

  String get profileLogoBase64 => _prefs.getString(_keyProfileLogoBase64) ?? '';
  Future<void> setProfileLogoBase64(String base64) async {
    await _prefs.setString(_keyProfileLogoBase64, base64);
  }

  String get companyName => _prefs.getString(_keyCompanyName) ?? 'OM Mavtar Group';
  Future<void> setCompanyName(String name) async {
    await _prefs.setString(_keyCompanyName, name);
  }

  String get companyTagline => _prefs.getString(_keyCompanyTagline) ?? 'Khata Book Desktop';
  Future<void> setCompanyTagline(String tagline) async {
    await _prefs.setString(_keyCompanyTagline, tagline);
  }

  String get companyAddress => _prefs.getString(_keyCompanyAddress) ?? 'Ring Road, Surat, Gujarat - 395002';
  Future<void> setCompanyAddress(String address) async {
    await _prefs.setString(_keyCompanyAddress, address);
  }

  String get companyGstin => _prefs.getString(_keyCompanyGstin) ?? '24AAAFO8899M1Z3';
  Future<void> setCompanyGstin(String gstin) async {
    await _prefs.setString(_keyCompanyGstin, gstin);
  }

  String get companyPhone => _prefs.getString(_keyCompanyPhone) ?? '+91 98250 12345';
  Future<void> setCompanyPhone(String phone) async {
    await _prefs.setString(_keyCompanyPhone, phone);
  }

  String get companyEmail => _prefs.getString(_keyCompanyEmail) ?? 'om.mavtar.group@gmail.com';
  Future<void> setCompanyEmail(String email) async {
    await _prefs.setString(_keyCompanyEmail, email);
  }

  String get bankName => _prefs.getString(_keyBankName) ?? 'State Bank of India';
  Future<void> setBankName(String name) async {
    await _prefs.setString(_keyBankName, name);
  }

  String get bankAccountNo => _prefs.getString(_keyBankAccountNo) ?? '39820011002233';
  Future<void> setBankAccountNo(String accountNo) async {
    await _prefs.setString(_keyBankAccountNo, accountNo);
  }

  String get bankIfsc => _prefs.getString(_keyBankIfsc) ?? 'SBIN0001234';
  Future<void> setBankIfsc(String ifsc) async {
    await _prefs.setString(_keyBankIfsc, ifsc);
  }

  String get bankBranch => _prefs.getString(_keyBankBranch) ?? 'Ring Road Branch, Surat';
  Future<void> setBankBranch(String branch) async {
    await _prefs.setString(_keyBankBranch, branch);
  }

  String get adminName => _prefs.getString(_keyAdminName) ?? 'OM Mavtar Admin';
  Future<void> setAdminName(String name) async {
    await _prefs.setString(_keyAdminName, name);
  }

  String get adminRole => _prefs.getString(_keyAdminRole) ?? 'Administrator';
  Future<void> setAdminRole(String role) async {
    await _prefs.setString(_keyAdminRole, role);
  }

  // --- GENERIC INT PREFERENCE (for session timeout, custom days, etc.) ---
  int? getInt(String key) => _prefs.getInt(key);
  Future<void> setInt(String key, int value) async {
    await _prefs.setInt(key, value);
  }

  // --- THEME & STATUS COLORS ---
  int? get themePrimaryColorValue => _prefs.getInt('om_theme_primary_color');
  Future<void> setThemePrimaryColorValue(int value) => _prefs.setInt('om_theme_primary_color', value);

  int? get statusSuccessColorValue => _prefs.getInt('om_status_success_color');
  Future<void> setStatusSuccessColorValue(int value) => _prefs.setInt('om_status_success_color', value);

  int? get statusPartialColorValue => _prefs.getInt('om_status_partial_color');
  Future<void> setStatusPartialColorValue(int value) => _prefs.setInt('om_status_partial_color', value);

  int? get statusWarningColorValue => _prefs.getInt('om_status_warning_color');
  Future<void> setStatusWarningColorValue(int value) => _prefs.setInt('om_status_warning_color', value);

  bool get isHighContrast => _prefs.getBool('om_high_contrast_text') ?? true;
  Future<void> setHighContrast(bool value) => _prefs.setBool('om_high_contrast_text', value);

  String get themePresetName => _prefs.getString('om_theme_preset') ?? 'Teal';
  Future<void> setThemePresetName(String name) => _prefs.setString('om_theme_preset', name);

  List<T> _safeDecodeList<T>(
    String? str,
    T Function(Map<String, dynamic>) fromJson,
    String label,
  ) {
    if (str == null || str.isEmpty) return [];
    try {
      final decoded = jsonDecode(str);
      if (decoded is! List) return [];
      final items = <T>[];
      for (final e in decoded) {
        if (e is Map) {
          try {
            items.add(fromJson(Map<String, dynamic>.from(e)));
          } catch (itemErr) {
            debugPrint('Skipped malformed $label record: $itemErr');
          }
        }
      }
      return items;
    } catch (e) {
      debugPrint('Error loading $label: $e');
      return [];
    }
  }

  // --- PARTIES ---
  Future<List<Party>> loadParties() async {
    return _db.loadAllParties();
  }

  Future<void> saveParties(List<Party> parties) async {
    await _db.replaceAllParties(parties);
  }

  // --- CHALLAN ENTRIES ---
  Future<List<ChallanEntry>> loadChallans() async {
    return _db.loadAllChallans();
  }

  Future<void> saveChallans(List<ChallanEntry> challans) async {
    await _db.replaceAllChallans(challans);
  }

  // --- USERS & AUTHENTICATION (RBAC) ---
  Future<List<AppUser>> loadUsers() async {
    return _safeDecodeList(_prefs.getString(_keyUsers), AppUser.fromJson, 'users');
  }

  Future<void> saveUsers(List<AppUser> users) async {
    final list = users.map((u) => u.toJson()).toList();
    await _prefs.setString(_keyUsers, jsonEncode(list));
  }

  Future<AppUser?> loadActiveSessionUser() async {
    final str = _prefs.getString(_keyActiveSession);
    if (str != null && str.isNotEmpty) {
      try {
        final map = jsonDecode(str) as Map<String, dynamic>;
        return AppUser.fromJson(map);
      } catch (e) {
        debugPrint('Error loading active session user: $e');
        try {
          final map = jsonDecode(str) as Map<String, dynamic>;
          if (map.containsKey('username')) {
            return AppUser(
              id: map['id'] ?? 'user_ommavtar36',
              username: map['username'] ?? 'OMMAVTAR36',
              password: map['password'] ?? 'OMMAVTAR36',
              displayName: map['displayName'] ?? 'OM MAVTAR',
              roleId: map['roleId'] ?? 'admin',
              role: UserRole.admin,
              createdAt: DateTime.now(),
              createdBy: 'system',
            );
          }
        } catch (e) {
          debugPrint('Active session decode warning: $e');
        }
      }
    }
    return null;
  }

  Future<void> saveActiveSessionUser(AppUser? user) async {
    if (user == null) {
      await _prefs.remove(_keyActiveSession);
    } else {
      await _prefs.setString(_keyActiveSession, jsonEncode(user.toJson()));
    }
  }

  // --- CUSTOM ROLES & DYNAMIC ROLE PERMISSIONS (RBAC) ---
  Future<List<AppRole>> loadCustomRoles() async {
    final str = _prefs.getString(_keyCustomRoles);
    if (str != null && str.isNotEmpty) {
      try {
        final list = jsonDecode(str) as List<dynamic>;
        return list
            .map((e) => AppRole.fromJson(e as Map<String, dynamic>))
            .toList();
      } catch (e) {
        debugPrint('Error loading custom roles: $e');
      }
    }
    return [];
  }

  Future<void> saveCustomRoles(List<AppRole> roles) async {
    final list = roles.map((r) => r.toJson()).toList();
    await _prefs.setString(_keyCustomRoles, jsonEncode(list));
  }

  Future<Map<String, RolePermissions>> loadRolePermissions() async {
    final str = _prefs.getString(_keyRolePermissions);
    if (str != null && str.isNotEmpty) {
      try {
        final map = jsonDecode(str) as Map<String, dynamic>;
        final result = <String, RolePermissions>{};
        for (final entry in map.entries) {
          result[entry.key] =
              RolePermissions.fromJson(entry.value as Map<String, dynamic>);
        }
        return result;
      } catch (e) {
        debugPrint('Error loading role permissions: $e');
      }
    }
    return {};
  }

  Future<void> saveRolePermissions(
      Map<String, RolePermissions> permissions) async {
    final map = <String, dynamic>{};
    for (final entry in permissions.entries) {
      map[entry.key] = entry.value.toJson();
    }
    await _prefs.setString(_keyRolePermissions, jsonEncode(map));
  }

  // --- AUDIT TRAIL & HISTORY LOGS ---
  Future<List<AuditLogEntry>> loadAuditLogs() async {
    final logs = await _db.loadAuditLogs();

    // Normalize any legacy/default entries to the single master operator OM MAVTAR [MASTER]
    bool needsResave = false;
    final normalized = <AuditLogEntry>[];
    for (final entry in logs) {
      if (entry.performedBy != 'OM MAVTAR' || entry.userRole != 'MASTER') {
        needsResave = true;
        normalized.add(entry.copyWith(
          performedBy: 'OM MAVTAR',
          userRole: 'MASTER',
        ));
      } else {
        normalized.add(entry);
      }
    }

    // If completely empty, seed an initial master session log
    if (normalized.isEmpty) {
      normalized.add(AuditLogEntry(
        id: const Uuid().v4(),
        timestamp: DateTime.now(),
        action: AuditAction.login,
        entityType: AuditEntityType.auth,
        entityId: 'OM_MAVTAR',
        entityTitle: 'Master System Session',
        performedBy: 'OM MAVTAR',
        userRole: 'MASTER',
        description: 'Master operator OM MAVTAR session initialized',
      ));
      needsResave = true;
    }

    if (needsResave) {
      await saveAuditLogs(normalized);
    }

    return normalized;
  }

  Future<void> saveAuditLogs(List<AuditLogEntry> logs) async {
    // Keep up to 2000 most recent logs
    final trimmed = logs.length > 2000 ? logs.sublist(0, 2000) : logs;
    await _db.replaceAllAuditLogs(trimmed);
  }

  // --- INCOME & EXPENSE LEDGER ENTRIES (PROFIT & LOSS) ---
  Future<List<IncomeExpenseEntry>> loadIncomeExpenseEntries() async {
    final existing = await _db.loadLedgerItems();
    if (existing.isEmpty) {
      final str = _prefs.getString(_keyIncomeExpenseEntries);
      if (str == null || str.isEmpty) {
        final now = DateTime.now();
        return [
          IncomeExpenseEntry(
            id: 'exp_default_1',
            type: EntryType.expense,
            date: now,
            particular: 'Electricity Bill (Light Bill)',
            amount: 50.0,
            category: 'Utility & Bills',
            paymentMode: 'Cash',
            createdAt: now,
            createdBy: 'OM MAVTAR',
          ),
          IncomeExpenseEntry(
            id: 'exp_default_2',
            type: EntryType.expense,
            date: now,
            particular: 'Staff Salary (Monthly Wages)',
            amount: 50.0,
            category: 'Salary & Wages',
            paymentMode: 'Cash',
            createdAt: now,
            createdBy: 'OM MAVTAR',
          ),
          IncomeExpenseEntry(
            id: 'inc_default_1',
            type: EntryType.income,
            date: now,
            particular: 'Om Kiran (Sales Income)',
            amount: 10.0,
            category: 'Party Sales',
            paymentMode: 'Cash',
            createdAt: now,
            createdBy: 'OM MAVTAR',
          ),
          IncomeExpenseEntry(
            id: 'inc_default_2',
            type: EntryType.income,
            date: now,
            particular: 'Pradip (Sales Income)',
            amount: 20.0,
            category: 'Party Sales',
            paymentMode: 'Cash',
            createdAt: now,
            createdBy: 'OM MAVTAR',
          ),
        ];
      }
      return _safeDecodeList(
        str,
        IncomeExpenseEntry.fromJson,
        'income/expense entries',
      ).where((e) => !e.isDeleted).toList();
    }
    return existing.where((e) => !e.isDeleted).toList();
  }

  Future<void> saveIncomeExpenseEntries(List<IncomeExpenseEntry> entries) async {
    await _db.replaceAllLedgerItems(entries);
  }

  // --- CASH BOOK (GREEN-RED LEDGER) ---
  Future<List<CashBookEntry>> loadCashBookEntries() async {
    return _db.loadCashBookEntries();
  }

  Future<void> saveCashBookEntries(List<CashBookEntry> entries) async {
    await _db.replaceAllCashBookEntries(entries);
  }

  double get cashBookAlertLimit => _prefs.getDouble(_keyCashBookAlertLimit) ?? 0.0;
  Future<void> setCashBookAlertLimit(double limit) =>
      _prefs.setDouble(_keyCashBookAlertLimit, limit);

  // --- LEDGER CATEGORY ITEMS (EXPENSE & INCOME PRESETS) ---
  Future<List<LedgerCategoryItem>> loadLedgerCategoryItems() async {
    final existing = await _db.loadCategories();
    if (existing.isNotEmpty) return existing;

    final str = _prefs.getString(_keyLedgerCategoryItems);
    if (str == null || str.isEmpty) {
      final defaults = LedgerCategoryItem.defaultItems();
      await saveLedgerCategoryItems(defaults);
      return defaults;
    }
    try {
      final List decoded = jsonDecode(str) as List;
      final parsed = decoded
          .map((e) => LedgerCategoryItem.fromJson(e as Map<String, dynamic>))
          .toList();
      await saveLedgerCategoryItems(parsed);
      return parsed;
    } catch (e) {
      debugPrint('Error loading ledger category items: $e');
      return LedgerCategoryItem.defaultItems();
    }
  }

  Future<void> saveLedgerCategoryItems(List<LedgerCategoryItem> items) async {
    await _db.replaceAllCategories(items);
  }

  // --- CHALLAN DESCRIPTIONS & SIZES MASTER LISTS ---
  static const List<String> defaultChallanDescriptions = [
    'TOP',
    'KALLI',
    'SLEEV',
    'ALLOVER',
    'DUPATTA',
    'PALAZZO',
    'SAREE',
    'SUIT',
  ];

  static const List<String> defaultChallanSizes = [
    '18',
    '20',
    '22',
    '24',
    '26',
    '28',
    '30',
    '32',
    '34',
    '36',
    '38',
    '40',
    '42',
  ];

  static const List<String> _legacyDefaultSizes = [
    'S',
    'M',
    'L',
    'XL',
    'XXL',
    '3XL',
    'FREE SIZE',
    '3.5',
    '4.0',
  ];

  Future<List<String>> loadChallanDescriptions() async {
    final str = _prefs.getString(_keyChallanDescriptions);
    if (str == null || str.isEmpty) {
      await saveChallanDescriptions(defaultChallanDescriptions);
      return List<String>.from(defaultChallanDescriptions);
    }
    try {
      final List decoded = jsonDecode(str) as List;
      final loaded = decoded
          .map((e) => e.toString().trim())
          .where((e) => e.isNotEmpty)
          .toList();
      // Auto-upgrade untouched legacy S..3XL default list to 18..42 farma sizes
      if (loaded.length == _legacyDefaultSizes.length &&
          List.generate(
            loaded.length,
            (i) => loaded[i] == _legacyDefaultSizes[i],
          ).every((match) => match)) {
        final migrated = List<String>.from(defaultChallanSizes);
        await saveChallanSizes(migrated);
        return migrated;
      }
      return loaded;
    } catch (_) {
      return List<String>.from(defaultChallanDescriptions);
    }
  }

  Future<void> saveChallanDescriptions(List<String> items) async {
    await _prefs.setString(_keyChallanDescriptions, jsonEncode(items));
  }

  Future<List<String>> loadChallanSizes() async {
    final str = _prefs.getString(_keyChallanSizes);
    if (str == null || str.isEmpty) {
      await saveChallanSizes(defaultChallanSizes);
      return List<String>.from(defaultChallanSizes);
    }
    try {
      final List decoded = jsonDecode(str) as List;
      final loaded = decoded
          .map((e) => e.toString().trim())
          .where((e) => e.isNotEmpty)
          .toList();
      // Auto-upgrade untouched legacy S..3XL default list to 18..42 farma sizes
      if (loaded.length == _legacyDefaultSizes.length &&
          List.generate(
            loaded.length,
            (i) => loaded[i] == _legacyDefaultSizes[i],
          ).every((match) => match)) {
        final migrated = List<String>.from(defaultChallanSizes);
        await saveChallanSizes(migrated);
        return migrated;
      }
      return loaded;
    } catch (_) {
      return List<String>.from(defaultChallanSizes);
    }
  }

  Future<void> saveChallanSizes(List<String> items) async {
    await _prefs.setString(_keyChallanSizes, jsonEncode(items));
  }

  Future<List<BankAccount>> loadBankAccounts() async {
    return _db.loadBanks();
  }

  Future<void> saveBankAccounts(List<BankAccount> accounts) async {
    await _db.replaceAllBanks(accounts);
  }

  DateTime? loadLastUsedChallanDate() {
    final raw = _prefs.getString(_keyLastUsedChallanDate);
    if (raw == null || raw.isEmpty) return null;
    return DateTime.tryParse(raw);
  }

  Future<void> saveLastUsedChallanDate(DateTime date) async {
    await _prefs.setString(_keyLastUsedChallanDate, date.toIso8601String());
  }

  // --- BACKUP & RESTORE ---
  Future<String> exportBackupJson() async {
    final results = await Future.wait([
      loadParties(),
      loadChallans(),
      loadAuditLogs(),
      loadIncomeExpenseEntries(),
      loadLedgerCategoryItems(),
      loadBankAccounts(),
      loadCashBookEntries(),
    ]);

    final parties = results[0] as List<Party>;
    final challans = results[1] as List<ChallanEntry>;
    final auditLogs = results[2] as List<AuditLogEntry>;
    final incomeExpense = results[3] as List<IncomeExpenseEntry>;
    final categories = results[4] as List<LedgerCategoryItem>;
    final banks = results[5] as List<BankAccount>;
    final cashBook = results[6] as List<CashBookEntry>;

    final usersStr = _prefs.getString(_keyUsers) ?? '[]';
    final permissionsStr = _prefs.getString(_keyRolePermissions) ?? '{}';
    final customRolesStr = _prefs.getString(_keyCustomRoles) ?? '[]';
    final challanDescStr = _prefs.getString(_keyChallanDescriptions) ?? '[]';
    final challanSizesStr = _prefs.getString(_keyChallanSizes) ?? '[]';

    dynamic safeDecode(String? raw, dynamic fallback) {
      if (raw == null || raw.isEmpty) return fallback;
      try {
        return jsonDecode(raw);
      } catch (e) {
        debugPrint('Backup safeDecode fallback: $e');
        return fallback;
      }
    }

    final data = {
      'app': 'OM Mavtar Group Khata Book',
      'version': '2.5.0',
      'buildNumber': 9,
      'exportedAt': DateTime.now().toIso8601String(),
      'parties': parties.map((e) => e.toJson()).toList(),
      'challans': challans.map((e) => e.toJson()).toList(),
      'users': safeDecode(usersStr, []),
      'auditLogs': auditLogs.map((e) => e.toJson()).toList(),
      'rolePermissions': safeDecode(permissionsStr, {}),
      'customRoles': safeDecode(customRolesStr, []),
      'incomeExpenseEntries': incomeExpense.map((e) => e.toJson()).toList(),
      'ledgerCategoryItems': categories.map((e) => e.toJson()).toList(),
      'challanDescriptions': safeDecode(challanDescStr, []),
      'challanSizes': safeDecode(challanSizesStr, []),
      'bankAccounts': banks.map((e) => e.toJson()).toList(),
      'cashBookEntries': cashBook.map((e) => e.toJson()).toList(),
      'cashBookAlertLimit': cashBookAlertLimit,
      'branding': {
        'companyName': companyName,
        'companyTagline': companyTagline,
        'companyAddress': companyAddress,
        'companyGstin': companyGstin,
        'companyPhone': companyPhone,
        'companyEmail': companyEmail,
        'bankName': bankName,
        'bankAccountNo': bankAccountNo,
        'bankIfsc': bankIfsc,
        'bankBranch': bankBranch,
        'adminName': adminName,
        'adminRole': adminRole,
        'appLogoBase64': appLogoBase64,
        'selectedLogoPreset': selectedLogoPreset,
        'profileLogoBase64': profileLogoBase64,
        'pdfBillTitle': pdfBillTitle,
        'pdfPageFormat': pdfPageFormat,
        'pdfShowLogo': pdfShowLogo,
        'pdfShowBankDetails': pdfShowBankDetails,
        'pdfShowQrCode': pdfShowQrCode,
        'pdfShowTerms': pdfShowTerms,
        'pdfTermsText': pdfTermsText,
        'autoSyncCashToCashbook': autoSyncCashToCashbook,
        'textCasingStyle': textCasingStyle,
        'ledgerViewMode': ledgerViewMode,
        'partyViewMode': partyViewMode,
        'uiScale': uiScale,
        'isDarkMode': isDarkMode,
      },
    };
    return const JsonEncoder.withIndent('  ').convert(data);
  }

  Future<String> saveBackupToDocuments() async {
    final jsonStr = await exportBackupJson();
    final dir = await getApplicationDocumentsDirectory();
    final filename =
        'OM_Mavtar_ChallanLedger_Backup_${DateTime.now().millisecondsSinceEpoch}.json';
    final file = File('${dir.path}/$filename');
    await file.writeAsString(jsonStr);
    return file.path;
  }

  Future<List<File>> getRecentBackupFiles() async {
    final files = <File>[];
    final seenPaths = <String>{};

    void scanDir(Directory dir) {
      try {
        if (!dir.existsSync()) return;
        final entities = dir.listSync();
        for (final e in entities) {
          if (e is File) {
            final name = e.uri.pathSegments.last;
            if ((name.startsWith('OM_Mavtar_') || name.startsWith('OM_Khatabook_')) &&
                name.endsWith('.json')) {
              if (seenPaths.add(e.path)) {
                files.add(e);
              }
            }
          }
        }
      } catch (e) {
        debugPrint('Error scanning dir ${dir.path}: $e');
      }
    }

    try {
      final docDir = await getApplicationDocumentsDirectory();
      scanDir(docDir);

      final home = Platform.environment['HOME'] ?? Platform.environment['USERPROFILE'];
      if (home != null && home.isNotEmpty) {
        scanDir(Directory('$home/Downloads'));
        scanDir(Directory('$home/Documents'));
        scanDir(Directory('$home/Desktop'));
      }
    } catch (e) {
      debugPrint('Error listing backup files: $e');
    }

    files.sort((a, b) {
      try {
        return b.lastModifiedSync().compareTo(a.lastModifiedSync());
      } catch (_) {
        return 0;
      }
    });

    return files;
  }

  /// Writes one daily JSON snapshot into `Documents/OM_Mavtar_Backups/AutoDaily/`
  /// and auto-rotates keeping the latest 10 daily backups.
  Future<void> runAutoDailyBackup() async {
    if (Platform.environment.containsKey('FLUTTER_TEST')) return;
    try {
      final docDir = await getApplicationDocumentsDirectory();
      final backupDir = Directory('${docDir.path}/OM_Mavtar_Backups/AutoDaily');
      if (!backupDir.existsSync()) {
        backupDir.createSync(recursive: true);
      }
      final now = DateTime.now();
      final dateStr =
          '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
      final todayFile = File('${backupDir.path}/OM_Mavtar_AutoBackup_$dateStr.json');
      if (todayFile.existsSync()) return;

      final jsonStr = await exportBackupJson();
      await todayFile.writeAsString(jsonStr);

      final existing = backupDir
          .listSync()
          .whereType<File>()
          .where((f) => f.path.endsWith('.json'))
          .toList()
        ..sort((a, b) => b.path.compareTo(a.path));
      if (existing.length > 10) {
        for (final old in existing.sublist(10)) {
          try {
            old.deleteSync();
          } catch (e) {
            debugPrint('Auto-backup cleanup skipped ${old.path}: $e');
          }
        }
      }
    } catch (e) {
      debugPrint('Auto-daily backup skipped: $e');
    }
  }

  Future<bool> importBackupJson(String jsonString) async {
    try {
      final decoded = jsonDecode(jsonString);
      final Map<String, dynamic> data = decoded is Map
          ? Map<String, dynamic>.from(decoded)
          : (decoded is List
              ? {'challans': decoded}
              : throw const FormatException('Unsupported backup JSON root'));
      if (data.containsKey('parties')) {
        await _prefs.setString(_keyParties, jsonEncode(data['parties']));
      }
      if (data.containsKey('challans')) {
        await _prefs.setString(_keyChallans, jsonEncode(data['challans']));
      } else if (data.containsKey('transactions')) {
        final txList = data['transactions'] as List;
        final converted = txList.map((tx) {
          if (tx is Map) {
            final m = Map<String, dynamic>.from(tx);
            final rawAmt = m['amount'];
            double amt = 0.0;
            if (rawAmt is num) {
              amt = rawAmt.toDouble();
            } else if (rawAmt != null) {
              final clean = rawAmt.toString().replaceAll('₹', '').replaceAll(',', '').replaceAll('Rs.', '').replaceAll(' ', '').trim();
              amt = double.tryParse(clean) ?? 0.0;
            }
            return {
              'id': m['id'] ?? 'migrated_${DateTime.now().millisecondsSinceEpoch}',
              'challanNo': m['referenceNo'] ?? m['id'] ?? 'CH-LEGACY',
              'partyId': m['partyId'] ?? '',
              'partyName': m['partyName'] ?? 'Legacy Party',
              'date': m['date'] ?? DateTime.now().toIso8601String(),
              'challanAmount': amt,
              'discountAmount': 0.0,
              'hasGstBill': false,
              'gstRate': 0.0,
              'gstAmount': 0.0,
              'finalAmount': amt,
              'paidAmount': amt,
              'designNo': m['designNo'] ?? m['design_no'] ?? m['design'] ?? '',
              'paymentOption': 'cash',
              'paymentStatus': 'paid',
              'notes': m['description'] ?? m['notes'] ?? m['remarks'] ?? 'Migrated from legacy backup',
              'createdAt': m['createdAt'] ?? DateTime.now().toIso8601String(),
              'createdBy': 'OM MAVTAR',
            };
          }
          return tx;
        }).toList();
        await _prefs.setString(_keyChallans, jsonEncode(converted));
      }

      if (data.containsKey('users')) {
        await _prefs.setString(_keyUsers, jsonEncode(data['users']));
      }
      if (data.containsKey('auditLogs')) {
        await _prefs.setString(_keyAuditLogs, jsonEncode(data['auditLogs']));
      }
      if (data.containsKey('rolePermissions')) {
        await _prefs.setString(_keyRolePermissions, jsonEncode(data['rolePermissions']));
      }
      if (data.containsKey('customRoles')) {
        await _prefs.setString(_keyCustomRoles, jsonEncode(data['customRoles']));
      }
      if (data.containsKey('incomeExpenseEntries')) {
        await _prefs.setString(_keyIncomeExpenseEntries, jsonEncode(data['incomeExpenseEntries']));
      } else if (data.containsKey('dayEntries')) {
        final deList = data['dayEntries'] as List;
        final converted = deList.map((de) {
          if (de is Map) {
            final m = Map<String, dynamic>.from(de);
            final typeStr = (m['type'] as String?)?.toLowerCase() ?? 'expense';
            final rawAmt = m['amount'];
            double amt = 0.0;
            if (rawAmt is num) {
              amt = rawAmt.toDouble();
            } else if (rawAmt != null) {
              final clean = rawAmt.toString().replaceAll('₹', '').replaceAll(',', '').replaceAll('Rs.', '').replaceAll(' ', '').trim();
              amt = double.tryParse(clean) ?? 0.0;
            }
            return {
              'id': m['id'] ?? 'de_${DateTime.now().millisecondsSinceEpoch}',
              'type': typeStr == 'income' ? 'income' : 'expense',
              'date': m['date'] ?? DateTime.now().toIso8601String(),
              'particular': m['description'] ?? m['particular'] ?? '',
              'amount': amt,
              'category': m['category'] ?? m['group'] ?? (typeStr == 'income' ? 'Income' : 'Expense'),
              'paymentMode': m['paymentMode'] ?? m['mode'] ?? 'Cash',
              'notes': m['remarks'] ?? m['remark'] ?? m['notes'] ?? m['note'] ?? '',
              'createdAt': m['createdAt'] ?? DateTime.now().toIso8601String(),
              'createdBy': 'OM MAVTAR',
            };
          }
          return de;
        }).toList();
        await _prefs.setString(_keyIncomeExpenseEntries, jsonEncode(converted));
      }
      if (data.containsKey('ledgerCategoryItems')) {
        await _prefs.setString(_keyLedgerCategoryItems, jsonEncode(data['ledgerCategoryItems']));
      } else {
        final existing = _prefs.getString(_keyLedgerCategoryItems);
        if (existing == null || existing.isEmpty || existing == '[]') {
          await saveLedgerCategoryItems(LedgerCategoryItem.defaultItems());
        }
      }
      if (data['challanDescriptions'] is List) {
        await _prefs.setString(
          _keyChallanDescriptions,
          jsonEncode(data['challanDescriptions']),
        );
      }
      if (data['challanSizes'] is List) {
        await _prefs.setString(
          _keyChallanSizes,
          jsonEncode(data['challanSizes']),
        );
      }
      if (data['bankAccounts'] is List) {
        await _prefs.setString(
          _keyBankAccounts,
          jsonEncode(data['bankAccounts']),
        );
      }
      if (data.containsKey('cashBookEntries')) {
        await _prefs.setString(_keyCashBookEntries, jsonEncode(data['cashBookEntries']));
      }
      if (data['cashBookAlertLimit'] is num) {
        await setCashBookAlertLimit((data['cashBookAlertLimit'] as num).toDouble());
      }

      if (data.containsKey('branding') && data['branding'] is Map) {
        final b = Map<String, dynamic>.from(data['branding'] as Map);
        if (b['companyName'] is String) await setCompanyName(b['companyName'] as String);
        if (b['companyTagline'] is String) await setCompanyTagline(b['companyTagline'] as String);
        if (b['companyAddress'] is String) await setCompanyAddress(b['companyAddress'] as String);
        if (b['companyGstin'] is String) await setCompanyGstin(b['companyGstin'] as String);
        if (b['companyPhone'] is String) await setCompanyPhone(b['companyPhone'] as String);
        if (b['companyEmail'] is String) await setCompanyEmail(b['companyEmail'] as String);
        if (b['bankName'] is String) await setBankName(b['bankName'] as String);
        if (b['bankAccountNo'] is String) await setBankAccountNo(b['bankAccountNo'] as String);
        if (b['bankIfsc'] is String) await setBankIfsc(b['bankIfsc'] as String);
        if (b['bankBranch'] is String) await setBankBranch(b['bankBranch'] as String);
        if (b['adminName'] is String) await setAdminName(b['adminName'] as String);
        if (b['adminRole'] is String) await setAdminRole(b['adminRole'] as String);
        if (b['appLogoBase64'] is String) await setAppLogoBase64(b['appLogoBase64'] as String);
        if (b['selectedLogoPreset'] is String) {
          await setSelectedLogoPreset(b['selectedLogoPreset'] as String);
        }
        if (b['profileLogoBase64'] is String) await setProfileLogoBase64(b['profileLogoBase64'] as String);
        if (b['pdfBillTitle'] is String) await setPdfBillTitle(b['pdfBillTitle'] as String);
        if (b['pdfPageFormat'] is String) await setPdfPageFormat(b['pdfPageFormat'] as String);
        if (b['pdfShowLogo'] is bool) await setPdfShowLogo(b['pdfShowLogo'] as bool);
        if (b['pdfShowBankDetails'] is bool) {
          await setPdfShowBankDetails(b['pdfShowBankDetails'] as bool);
        }
        if (b['pdfShowQrCode'] is bool) await setPdfShowQrCode(b['pdfShowQrCode'] as bool);
        if (b['pdfShowTerms'] is bool) await setPdfShowTerms(b['pdfShowTerms'] as bool);
        if (b['pdfTermsText'] is String) await setPdfTermsText(b['pdfTermsText'] as String);
        if (b['autoSyncCashToCashbook'] is bool) {
          await setAutoSyncCashToCashbook(b['autoSyncCashToCashbook'] as bool);
        }
        if (b['textCasingStyle'] is String) await setTextCasingStyle(b['textCasingStyle'] as String);
        if (b['ledgerViewMode'] is String) await setLedgerViewMode(b['ledgerViewMode'] as String);
        if (b['partyViewMode'] is String) await setPartyViewMode(b['partyViewMode'] as String);
        if (b['uiScale'] is num) await setUiScale((b['uiScale'] as num).toDouble());
        if (b['isDarkMode'] is bool) await setDarkMode(b['isDarkMode'] as bool);
      }
      if (data['appLogoBase64'] is String) {
        await setAppLogoBase64(data['appLogoBase64'] as String);
      }
      if (data['profileLogoBase64'] is String) {
        await setProfileLogoBase64(data['profileLogoBase64'] as String);
      }
      await _syncPrefsToSqliteAfterImport();
      return true;
    } catch (e) {
      debugPrint('Import backup failed: $e');
      return false;
    }
  }

  Future<void> _syncPrefsToSqliteAfterImport() async {
    await _db.replaceAllParties(
      _safeDecodeList(_prefs.getString(_keyParties), Party.fromJson, 'parties'),
    );
    await _db.replaceAllChallans(
      _safeDecodeList(_prefs.getString(_keyChallans), ChallanEntry.fromJson, 'challans'),
    );
    await _db.replaceAllAuditLogs(
      _safeDecodeList(_prefs.getString(_keyAuditLogs), AuditLogEntry.fromJson, 'audit logs'),
    );
    await _db.replaceAllLedgerItems(
      _safeDecodeList(
        _prefs.getString(_keyIncomeExpenseEntries),
        IncomeExpenseEntry.fromJson,
        'income/expense',
      ),
    );
    await _db.replaceAllCategories(
      _safeDecodeList(
        _prefs.getString(_keyLedgerCategoryItems),
        LedgerCategoryItem.fromJson,
        'categories',
      ),
    );
    await _db.replaceAllBanks(
      _safeDecodeList(_prefs.getString(_keyBankAccounts), BankAccount.fromJson, 'banks'),
    );
    await _db.replaceAllCashBookEntries(
      _safeDecodeList(
        _prefs.getString(_keyCashBookEntries),
        CashBookEntry.fromJson,
        'cashbook',
      ),
    );
  }

  Future<void> clearAllData() async {
    await _db.replaceAllParties([]);
    await _db.replaceAllChallans([]);
    await _db.replaceAllAuditLogs([]);
    await _db.replaceAllLedgerItems([]);
    await _db.replaceAllCategories([]);
    await _db.replaceAllBanks([]);
    await _db.replaceAllCashBookEntries([]);
    await _prefs.remove(_keyParties);
    await _prefs.remove(_keyChallans);
    await _prefs.remove(_keyFirstRun);
    await _prefs.remove(_keyUsers);
    await _prefs.remove(_keyActiveSession);
    await _prefs.remove(_keyAuditLogs);
    await _prefs.remove(_keyRolePermissions);
    await _prefs.remove(_keyCustomRoles);
    await _prefs.remove(_keyIncomeExpenseEntries);
    await _prefs.remove(_keyLedgerCategoryItems);
    await _prefs.remove(_keyChallanDescriptions);
    await _prefs.remove(_keyChallanSizes);
  }
}
