import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import '../models/audit_log_entry.dart';
import '../models/bank_account.dart';
import '../models/cash_book_entry.dart';
import '../models/challan_entry.dart';
import '../models/income_expense_entry.dart';
import '../models/ledger_category_item.dart';
import '../models/party.dart';
import '../services/storage_service.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';

part 'challan_provider_models_part.dart';
part 'challan_provider_analytics_part.dart';
part 'challan_provider_backup_part.dart';

class ChallanProvider extends ChangeNotifier {
  final StorageService _storage;
  final Uuid _uuid = const Uuid();

  List<Party> _parties = [];
  List<ChallanEntry> _challans = [];
  bool _isDarkMode = false;
  bool _isLoading = true;

  // Theme & Status Colors
  Color _primaryColor = AppColors.primary;
  Color _successColor = const Color(0xFF16A34A);
  Color _warningColor = const Color(0xFFE11D48);
  Color _partialColor = const Color(0xFFD97706);
  bool _isHighContrast = true;
  String _themePreset = 'Sapphire Blue';

  Color get primaryColor => _primaryColor;
  Color get successColor => _successColor;
  Color get warningColor => _warningColor;
  Color get partialColor => _partialColor;
  bool get isHighContrast => _isHighContrast;
  String get themePreset => _themePreset;

  Color getEffectiveWarningTextColor(bool isDark) {
    if (isDark) {
      return _isHighContrast ? const Color(0xFFFDA4AF) : AppColors.getHighContrast(_warningColor, true);
    }
    return _warningColor;
  }

  Color getEffectiveSuccessTextColor(bool isDark) {
    if (isDark) {
      return _isHighContrast ? const Color(0xFF86EFAC) : AppColors.getHighContrast(_successColor, true);
    }
    return _successColor;
  }

  Color getEffectivePartialTextColor(bool isDark) {
    if (isDark) {
      return _isHighContrast ? const Color(0xFFFDE68A) : AppColors.getHighContrast(_partialColor, true);
    }
    return _partialColor;
  }

  Color getEffectiveWarningBgColor(bool isDark) {
    if (isDark) {
      return const Color(0xFF261418);
    }
    return const Color(0xFFFFF1F2);
  }

  Color getEffectivePartialBgColor(bool isDark) {
    if (isDark) {
      return const Color(0xFF291E05);
    }
    return const Color(0xFFFFFBEB);
  }

  // Filter state
  String _searchQuery = '';
  Set<String> _selectedPartyIds = {}; // Supports multiple or single party selection
  PaymentOption? _paymentOptionFilter;
  String? _statusFilter; // 'all', 'paid', 'unpaid', 'pending', 'bounced'
  String _dateFilter = 'recent2days'; // 'recent2days', 'all', 'today', 'week', 'month', 'custom', 'monthly_picker'
  DateTime? _customStartDate;
  DateTime? _customEndDate;
  int? _selectedMonth; // 1 - 12
  int? _selectedYear; // e.g. 2026

  // Sorting state (Field & Ascending vs Descending)
  ChallanSortField _sortField = ChallanSortField.date;
  bool _sortAscending = false; // For Date: false = Newest First, true = Oldest First. For Challan #: true = 1 to N, false = N to 1

  // View Mode (Table / Cards / Compact)
  LedgerViewMode _viewMode = LedgerViewMode.table;
  LedgerViewMode _partyViewMode = LedgerViewMode.table;

  // Text Casing Style (Uppercase default)
  TextCasingStyle _textCasingStyle = TextCasingStyle.uppercase;

  // App Branding & Profile Logos
  String _appLogoBase64 = '';
  String _selectedLogoPreset = StorageService.defaultLogoAsset;
  String _profileLogoBase64 = '';
  String _pdfBillTitle = '';
  String _pdfPageFormat = 'a4';
  bool _pdfShowLogo = true;
  bool _pdfShowBankDetails = true;
  bool _pdfShowQrCode = true;
  bool _pdfShowTerms = true;
  String _pdfTermsText = StorageService.defaultPdfTerms;
  bool _autoSyncCashToCashbook = true;
  String _companyName = 'OM Mavtar Group';
  String _companyTagline = 'Khata Book Desktop';
  String _companyAddress = 'Ring Road, Surat, Gujarat - 395002';
  String _companyGstin = '24AAAFO8899M1Z3';
  String _companyPhone = '+91 98250 12345';
  String _companyEmail = 'om.mavtar.group@gmail.com';
  String _bankName = 'State Bank of India';
  String _bankAccountNo = '39820011002233';
  String _bankIfsc = 'SBIN0001234';
  String _bankBranch = 'Ring Road Branch, Surat';
  String _adminName = 'OM Mavtar Admin';
  String _adminRole = 'Administrator';
  bool _isSidebarCollapsed = false;
  double _uiScale = 1.0;
  List<AuditLogEntry> _auditLogs = [];
  List<IncomeExpenseEntry> _incomeExpenseEntries = [];
  List<LedgerCategoryItem> _ledgerCategoryItems = [];
  List<String> _challanDescriptions = [];
  List<String> _challanSizes = [];
  List<BankAccount> _bankAccounts = [];
  DateTime? _lastUsedChallanDate;
  String? _lastAddedChallanNo;
  List<CashBookEntry> _cashBookEntries = [];
  double _cashBookAlertLimit = 0.0;

  ChallanProvider(this._storage);

  List<Party>? _cachedActiveParties;
  List<ChallanEntry>? _cachedActiveChallans;
  List<ChallanEntry>? _cachedFilteredChallans;
  List<ChallanEntry>? _cachedOverdueChallans;
  double? _cachedTotalChallan;
  double? _cachedTotalDiscount;
  double? _cachedTotalFinal;
  double? _cachedTotalPaid;
  double? _cachedTotalGst;
  double? _cachedTotalUnpaid;
  double? _cachedTotalReceived;
  int? _cachedUnpaidWarningCount;

  void _invalidateCache() {
    _cachedActiveParties = null;
    _cachedActiveChallans = null;
    _cachedFilteredChallans = null;
    _cachedOverdueChallans = null;
    _cachedTotalChallan = null;
    _cachedTotalDiscount = null;
    _cachedTotalFinal = null;
    _cachedTotalPaid = null;
    _cachedTotalGst = null;
    _cachedTotalUnpaid = null;
    _cachedTotalReceived = null;
    _cachedUnpaidWarningCount = null;
  }

  @override
  void notifyListeners() {
    _invalidateCache();
    super.notifyListeners();
  }

  List<Party> get parties =>
      _cachedActiveParties ??= _parties.where((p) => !p.isDeleted).toList();
  List<Party> get deletedParties => _parties.where((p) => p.isDeleted).toList();
  List<ChallanEntry> get challans =>
      _cachedActiveChallans ??= _challans.where((c) => !c.isDeleted).toList();
  List<ChallanEntry> get deletedChallans => _challans.where((c) => c.isDeleted).toList();
  int get recycleBinCount => deletedChallans.length + deletedParties.length;
  List<AuditLogEntry> get auditLogs => List.unmodifiable(_auditLogs);

  bool get isDarkMode => _isDarkMode;
  bool get isLoading => _isLoading;

  String get searchQuery => _searchQuery;
  Set<String> get selectedPartyIds => Set.unmodifiable(_selectedPartyIds);
  String? get selectedSinglePartyId =>
      _selectedPartyIds.length == 1 ? _selectedPartyIds.first : null;

  PaymentOption? get paymentOptionFilter => _paymentOptionFilter;
  String? get statusFilter => _statusFilter;
  String get dateFilter => _dateFilter;
  DateTime? get customStartDate => _customStartDate;
  DateTime? get customEndDate => _customEndDate;
  int? get selectedMonth => _selectedMonth;
  int? get selectedYear => _selectedYear;
  ChallanSortField get sortField => _sortField;
  bool get sortAscending => _sortAscending;
  LedgerViewMode get viewMode => _viewMode;
  LedgerViewMode get partyViewMode => _partyViewMode;
  TextCasingStyle get textCasingStyle => _textCasingStyle;

  static const List<({String assetPath, String label})> logoPresets = [
    (assetPath: StorageService.defaultLogoAsset, label: 'Mavtar Mandala (Default)'),
    (assetPath: StorageService.classicLogoAsset, label: 'OM Classic Emblem'),
  ];

  String get appLogoBase64 => _appLogoBase64;
  String get selectedLogoPreset => _selectedLogoPreset;
  String get profileLogoBase64 => _profileLogoBase64;
  String get pdfBillTitle => _pdfBillTitle;
  String get pdfPageFormat => _pdfPageFormat;
  bool get pdfShowLogo => _pdfShowLogo;
  bool get pdfShowBankDetails => _pdfShowBankDetails;
  bool get pdfShowQrCode => _pdfShowQrCode;
  bool get pdfShowTerms => _pdfShowTerms;
  String get pdfTermsText => _pdfTermsText;
  bool get autoSyncCashToCashbook => _autoSyncCashToCashbook;

  void setAutoSyncCashToCashbook(bool value) {
    if (_autoSyncCashToCashbook == value) return;
    _autoSyncCashToCashbook = value;
    _storage.setAutoSyncCashToCashbook(value);
    notifyListeners();
  }
  String get companyName => _companyName;
  String get companyTagline => _companyTagline;
  String get adminName => _adminName;
  String get adminRole => _adminRole;
  bool get isSidebarCollapsed => _isSidebarCollapsed;
  double get uiScale => _uiScale;

  void setUiScale(double scale) {
    final clamped = double.parse(scale.clamp(0.85, 1.25).toStringAsFixed(2));
    if (_uiScale == clamped) return;
    _uiScale = clamped;
    _storage.setUiScale(clamped);
    notifyListeners();
  }

  void toggleSidebar() {
    _isSidebarCollapsed = !_isSidebarCollapsed;
    _storage.setSidebarCollapsed(_isSidebarCollapsed);
    notifyListeners();
  }

  void setAppLogoBase64(String base64) {
    _appLogoBase64 = base64;
    _storage.setAppLogoBase64(base64);
    notifyListeners();
  }

  void setSelectedLogoPreset(String assetPath) {
    _selectedLogoPreset = assetPath;
    _appLogoBase64 = '';
    _storage.setSelectedLogoPreset(assetPath);
    _storage.setAppLogoBase64('');
    notifyListeners();
  }

  void setPdfFormatSettings({
    String? billTitle,
    String? pageFormat,
    bool? showLogo,
    bool? showBankDetails,
    bool? showQrCode,
    bool? showTerms,
    String? termsText,
  }) {
    if (billTitle != null) {
      _pdfBillTitle = billTitle;
      _storage.setPdfBillTitle(billTitle);
    }
    if (pageFormat != null) {
      _pdfPageFormat = pageFormat;
      _storage.setPdfPageFormat(pageFormat);
    }
    if (showLogo != null) {
      _pdfShowLogo = showLogo;
      _storage.setPdfShowLogo(showLogo);
    }
    if (showBankDetails != null) {
      _pdfShowBankDetails = showBankDetails;
      _storage.setPdfShowBankDetails(showBankDetails);
    }
    if (showQrCode != null) {
      _pdfShowQrCode = showQrCode;
      _storage.setPdfShowQrCode(showQrCode);
    }
    if (showTerms != null) {
      _pdfShowTerms = showTerms;
      _storage.setPdfShowTerms(showTerms);
    }
    if (termsText != null) {
      _pdfTermsText = termsText;
      _storage.setPdfTermsText(termsText);
    }
    notifyListeners();
  }

  void setProfileLogoBase64(String base64) {
    _profileLogoBase64 = base64;
    _storage.setProfileLogoBase64(base64);
    notifyListeners();
  }

  String get companyAddress => _companyAddress;
  String get companyGstin => _companyGstin;
  String get companyPhone => _companyPhone;
  String get companyEmail => _companyEmail;
  String get bankName => _bankName;
  String get bankAccountNo => _bankAccountNo;
  String get bankIfsc => _bankIfsc;
  String get bankBranch => _bankBranch;

  void setCompanyBranding({
    required String name,
    required String tagline,
  }) {
    _companyName = name;
    _companyTagline = tagline;
    _storage.setCompanyName(name);
    _storage.setCompanyTagline(tagline);
    notifyListeners();
  }

  void setCompanyDetails({
    required String name,
    required String tagline,
    required String address,
    required String gstin,
    required String phone,
    required String email,
    required String bankName,
    required String bankAccountNo,
    required String bankIfsc,
    required String bankBranch,
  }) {
    _companyName = name;
    _companyTagline = tagline;
    _companyAddress = address;
    _companyGstin = gstin;
    _companyPhone = phone;
    _companyEmail = email;
    _bankName = bankName;
    _bankAccountNo = bankAccountNo;
    _bankIfsc = bankIfsc;
    _bankBranch = bankBranch;
    _storage.setCompanyName(name);
    _storage.setCompanyTagline(tagline);
    _storage.setCompanyAddress(address);
    _storage.setCompanyGstin(gstin);
    _storage.setCompanyPhone(phone);
    _storage.setCompanyEmail(email);
    _storage.setBankName(bankName);
    _storage.setBankAccountNo(bankAccountNo);
    _storage.setBankIfsc(bankIfsc);
    _storage.setBankBranch(bankBranch);
    notifyListeners();
  }

  void setAdminProfile({
    required String name,
    required String role,
  }) {
    _adminName = name;
    _adminRole = role;
    _storage.setAdminName(name);
    _storage.setAdminRole(role);
    notifyListeners();
  }

  void setViewMode(LedgerViewMode mode) {
    if (_viewMode == mode) return;
    _viewMode = mode;
    _storage.setLedgerViewMode(mode.name);
    notifyListeners();
  }

  void setPartyViewMode(LedgerViewMode mode) {
    if (_partyViewMode == mode) return;
    _partyViewMode = mode;
    _storage.setPartyViewMode(mode.name);
    notifyListeners();
  }

  void setTextCasingStyle(TextCasingStyle style) {
    if (_textCasingStyle == style) return;
    _textCasingStyle = style;
    _storage.setTextCasingStyle(style.name);
    notifyListeners();
  }

  String formatCasedText(String text) => _textCasingStyle.apply(text);

  Future<void> initialize() async {
    _isLoading = true;
    notifyListeners();

    _isDarkMode = _storage.isDarkMode;
    final pVal = _storage.themePrimaryColorValue;
    if (pVal != null) {
      _primaryColor = Color(pVal);
      AppColors.primary = _primaryColor;
    }
    final sVal = _storage.statusSuccessColorValue;
    if (sVal != null) _successColor = Color(sVal);
    final wVal = _storage.statusWarningColorValue;
    if (wVal != null) _warningColor = Color(wVal);
    final ptVal = _storage.statusPartialColorValue;
    if (ptVal != null) _partialColor = Color(ptVal);
    _isHighContrast = _storage.isHighContrast;
    _themePreset = _storage.themePresetName;
    _uiScale = _storage.uiScale;
    final savedMode = _storage.ledgerViewMode;
    _viewMode = LedgerViewMode.values.firstWhere(
      (e) => e.name == savedMode,
      orElse: () => LedgerViewMode.table,
    );

    final savedPartyMode = _storage.partyViewMode;
    _partyViewMode = LedgerViewMode.values.firstWhere(
      (e) => e.name == savedPartyMode,
      orElse: () => LedgerViewMode.table,
    );

    final savedCasing = _storage.textCasingStyle;
    _textCasingStyle = TextCasingStyle.values.firstWhere(
      (e) => e.name == savedCasing,
      orElse: () => TextCasingStyle.uppercase,
    );

    _appLogoBase64 = _storage.appLogoBase64;
    _selectedLogoPreset = _storage.selectedLogoPreset;
    _profileLogoBase64 = _storage.profileLogoBase64;
    _pdfBillTitle = _storage.pdfBillTitle;
    _pdfPageFormat = _storage.pdfPageFormat;
    _pdfShowLogo = _storage.pdfShowLogo;
    _pdfShowBankDetails = _storage.pdfShowBankDetails;
    _pdfShowQrCode = _storage.pdfShowQrCode;
    _pdfShowTerms = _storage.pdfShowTerms;
    _pdfTermsText = _storage.pdfTermsText;
    _autoSyncCashToCashbook = _storage.autoSyncCashToCashbook;
    _companyName = _storage.companyName;
    _companyTagline = _storage.companyTagline;
    _companyAddress = _storage.companyAddress;
    _companyGstin = _storage.companyGstin;
    _companyPhone = _storage.companyPhone;
    _companyEmail = _storage.companyEmail;
    _bankName = _storage.bankName;
    _bankAccountNo = _storage.bankAccountNo;
    _bankIfsc = _storage.bankIfsc;
    _bankBranch = _storage.bankBranch;
    _adminName = _storage.adminName;
    _adminRole = _storage.adminRole;
    _isSidebarCollapsed = _storage.isSidebarCollapsed;

    final loaded = await Future.wait([
      _storage.loadParties(),
      _storage.loadChallans(),
      _storage.loadAuditLogs(),
      _storage.loadIncomeExpenseEntries(),
      _storage.loadLedgerCategoryItems(),
      _storage.loadChallanDescriptions(),
      _storage.loadChallanSizes(),
      _storage.loadBankAccounts(),
      _storage.loadCashBookEntries(),
    ]);
    _parties = loaded[0] as List<Party>;
    _challans = loaded[1] as List<ChallanEntry>;
    _challans.sort((a, b) => b.date.compareTo(a.date));
    _auditLogs = loaded[2] as List<AuditLogEntry>;
    _incomeExpenseEntries = loaded[3] as List<IncomeExpenseEntry>;
    _ledgerCategoryItems = loaded[4] as List<LedgerCategoryItem>;
    _challanDescriptions = loaded[5] as List<String>;
    _challanSizes = loaded[6] as List<String>;
    _bankAccounts = loaded[7] as List<BankAccount>;
    _lastUsedChallanDate = _storage.loadLastUsedChallanDate();
    _cashBookEntries = loaded[8] as List<CashBookEntry>;
    _cashBookEntries.sort((a, b) => b.date.compareTo(a.date));
    _cashBookAlertLimit = _storage.cashBookAlertLimit;

    if (!_storage.isCleanDataMigrated) {
      await _cleanAndSeedRealParties();
      await _storage.markCleanDataMigrated();
      await _storage.markFirstRunComplete();
    } else if (_storage.isFirstRun && _parties.isEmpty) {
      await _seedRealParties();
      await _storage.markFirstRunComplete();
    }

    _isLoading = false;
    notifyListeners();

    if (!Platform.environment.containsKey('FLUTTER_TEST')) {
      Future.delayed(const Duration(seconds: 4), () {
        _storage.runAutoDailyBackup();
      });
    }
  }

  // --- FILTER SETTERS ---
  void setSearchQuery(String query) {
    _searchQuery = query;
    notifyListeners();
  }

  void setSelectedPartyId(String? partyId) {
    if (partyId == null || partyId.isEmpty) {
      _selectedPartyIds.clear();
    } else {
      _selectedPartyIds = {partyId};
    }
    notifyListeners();
  }

  void togglePartySelection(String partyId) {
    if (_selectedPartyIds.contains(partyId)) {
      _selectedPartyIds.remove(partyId);
    } else {
      _selectedPartyIds.add(partyId);
    }
    notifyListeners();
  }

  void setSelectedPartyIds(Set<String> ids) {
    _selectedPartyIds = Set.from(ids);
    notifyListeners();
  }

  void clearPartySelection() {
    _selectedPartyIds.clear();
    notifyListeners();
  }

  void setPaymentOptionFilter(PaymentOption? option) {
    _paymentOptionFilter = option;
    notifyListeners();
  }

  void setStatusFilter(String? status) {
    _statusFilter = status;
    notifyListeners();
  }

  void setDateFilter(String filter, {DateTime? start, DateTime? end}) {
    _dateFilter = filter;
    _customStartDate = start;
    _customEndDate = end;
    if (filter != 'monthly_picker') {
      _selectedMonth = null;
      _selectedYear = null;
    }
    notifyListeners();
  }

  void setMonthlyFilter(int month, int year) {
    _dateFilter = 'monthly_picker';
    _selectedMonth = month;
    _selectedYear = year;
    _customStartDate = null;
    _customEndDate = null;
    notifyListeners();
  }

  void toggleSortOrder() {
    _sortAscending = !_sortAscending;
    notifyListeners();
  }

  void setSortField(ChallanSortField field) {
    if (_sortField == field) {
      _sortAscending = !_sortAscending;
    } else {
      _sortField = field;
      // When switching to Challan #, default to Ascending (1 to N). When switching to Date, default to Descending (Newest first).
      _sortAscending = field == ChallanSortField.challanNo;
    }
    notifyListeners();
  }

  void setSortOrder({required ChallanSortField field, required bool ascending}) {
    _sortField = field;
    _sortAscending = ascending;
    notifyListeners();
  }

  void setSortAscending(bool ascending) {
    _sortAscending = ascending;
    notifyListeners();
  }

  void resetFilters() {
    _searchQuery = '';
    _selectedPartyIds.clear();
    _paymentOptionFilter = null;
    _statusFilter = null;
    _dateFilter = 'all';
    _customStartDate = null;
    _customEndDate = null;
    _selectedMonth = null;
    _selectedYear = null;
    _sortField = ChallanSortField.date;
    _sortAscending = false;
    notifyListeners();
  }

  // --- FILTERED ENTRIES ---
  String? _cachedFilterDayKey;
  List<ChallanEntry> get filteredChallans {
    final now = DateTime.now();
    final dayKey = '${now.year}-${now.month}-${now.day}';
    if (_cachedFilteredChallans != null && _cachedFilterDayKey == dayKey) {
      return _cachedFilteredChallans!;
    }
    _cachedFilterDayKey = dayKey;

    final result = challans.where((item) {
      // 1. Search Query
      if (_searchQuery.isNotEmpty) {
        final q = _searchQuery.toLowerCase();
        final matchChallan = item.challanNo.toLowerCase().contains(q);
        final matchParty = item.partyName.toLowerCase().contains(q);
        final matchDesign = item.designNo.toLowerCase().contains(q) ||
            item.effectiveItems.any(
              (li) =>
                  li.designNo.toLowerCase().contains(q) ||
                  li.description.toLowerCase().contains(q),
            );
        final matchGst = item.gstBillNo.toLowerCase().contains(q);
        final matchChequeNo =
            item.chequeDetails?.chequeNo.toLowerCase().contains(q) ?? false;
        final matchBank =
            item.chequeDetails?.bankName.toLowerCase().contains(q) ?? false;

        if (!matchChallan &&
            !matchParty &&
            !matchDesign &&
            !matchGst &&
            !matchChequeNo &&
            !matchBank) {
          return false;
        }
      }

      // 2. Party Filter (All / Single / Multiple)
      if (_selectedPartyIds.isNotEmpty) {
        if (!_selectedPartyIds.contains(item.partyId)) {
          return false;
        }
      }

      // 3. Payment Option Filter
      if (_paymentOptionFilter != null) {
        if (item.paymentOption != _paymentOptionFilter) return false;
      }

      // 4. Status Filter
      if (_statusFilter != null && _statusFilter != 'all') {
        if (_statusFilter == 'unpaid') {
          if (!item.isPending && !item.hasWarning) return false;
        } else if (_statusFilter == 'overdue') {
          if (item.isFullyPaid || !item.isPaymentOverdue) return false;
        } else if (_statusFilter == 'paid') {
          if (!item.isFullyPaid) return false;
        } else if (_statusFilter == 'bounced') {
          if (item.chequeDetails?.status != ChequeStatus.bounced) return false;
        }
      }

      // 5. Date Filter
      if (_dateFilter == 'recent2days') {
        final todayStart = DateTime(now.year, now.month, now.day);
        final yesterdayStart = todayStart.subtract(const Duration(days: 1));
        final tomorrowStart = todayStart.add(const Duration(days: 1));
        if (item.date.isBefore(yesterdayStart) || !item.date.isBefore(tomorrowStart)) {
          return false;
        }
      } else if (_dateFilter == 'today') {
        if (item.date.year != now.year ||
            item.date.month != now.month ||
            item.date.day != now.day) {
          return false;
        }
      } else if (_dateFilter == 'week') {
        final sevenDaysAgo = now.subtract(const Duration(days: 7));
        if (item.date.isBefore(sevenDaysAgo)) return false;
      } else if (_dateFilter == 'month') {
        final thirtyDaysAgo = now.subtract(const Duration(days: 30));
        if (item.date.isBefore(thirtyDaysAgo)) return false;
      } else if (_dateFilter == 'monthly_picker' &&
          _selectedMonth != null &&
          _selectedYear != null) {
        if (item.date.month != _selectedMonth ||
            item.date.year != _selectedYear) {
          return false;
        }
      } else if (_dateFilter == 'custom' &&
          _customStartDate != null &&
          _customEndDate != null) {
        final startBound = DateTime(_customStartDate!.year, _customStartDate!.month, _customStartDate!.day);
        final endBound = DateTime(_customEndDate!.year, _customEndDate!.month, _customEndDate!.day, 23, 59, 59, 999);
        if (item.date.isBefore(startBound) || item.date.isAfter(endBound)) {
          return false;
        }
      }

      return true;
    }).toList();

    // 6. Sorting (Date or Challan #)
    if (_sortField == ChallanSortField.challanNo) {
      result.sort((a, b) => Formatters.compareChallanNumbers(
            a.challanNo,
            b.challanNo,
            ascending: _sortAscending,
          ));
    } else {
      result.sort((a, b) =>
          _sortAscending ? a.date.compareTo(b.date) : b.date.compareTo(a.date));
    }

    _cachedFilteredChallans = result;
    return result;
  }

  // --- FILTER SUMMARY DESCRIPTION ---
  String get activeFilterSummary {
    final List<String> parts = [];

    // Party description
    if (_selectedPartyIds.isEmpty) {
      parts.add('All Parties');
    } else if (_selectedPartyIds.length == 1) {
      final p = _parties.firstWhere((p) => p.id == _selectedPartyIds.first,
          orElse: () => Party(id: '', name: 'Selected Party', createdAt: DateTime.now()));
      parts.add('Party: ${p.name}');
    } else {
      parts.add('${_selectedPartyIds.length} Selected Parties');
    }

    // Date description
    if (_dateFilter == 'monthly_picker' && _selectedMonth != null && _selectedYear != null) {
      final date = DateTime(_selectedYear!, _selectedMonth!);
      parts.add('Month: ${DateFormat('MMMM yyyy').format(date)}');
    } else if (_dateFilter == 'recent2days') {
      parts.add('Period: Today & Yesterday');
    } else if (_dateFilter == 'today') {
      parts.add('Period: Today');
    } else if (_dateFilter == 'week') {
      parts.add('Period: Last 7 Days');
    } else if (_dateFilter == 'month') {
      parts.add('Period: Last 30 Days');
    } else if (_dateFilter == 'custom' && _customStartDate != null && _customEndDate != null) {
      parts.add(
          'Period: ${DateFormat('dd/MM/yy').format(_customStartDate!)} - ${DateFormat('dd/MM/yy').format(_customEndDate!)}');
    } else {
      parts.add('Period: All Time');
    }

    // Payment & Status
    if (_paymentOptionFilter != null) {
      parts.add('Mode: ${_paymentOptionFilter!.label}');
    }
    if (_statusFilter != null && _statusFilter != 'all') {
      if (_statusFilter == 'overdue') {
        parts.add('Status: OVERDUE 🚨');
      } else {
        parts.add('Status: ${_statusFilter!.toUpperCase()}');
      }
    }

    if (_sortField == ChallanSortField.challanNo) {
      parts.add('Sort: Challan # (${_sortAscending ? "1 → 9 (Asc)" : "9 → 1 (Desc)"})');
    } else {
      parts.add('Sort: Date (${_sortAscending ? "Oldest First (Asc)" : "Newest First (Desc)"})');
    }

    return parts.join(' • ');
  }

  // Available unique months from data (for month dropdown)
  List<DateTime> get availableMonths {
    final Set<String> seen = {};
    final List<DateTime> list = [];
    for (var c in _challans) {
      final key = '${c.date.year}-${c.date.month}';
      if (!seen.contains(key)) {
        seen.add(key);
        list.add(DateTime(c.date.year, c.date.month, 1));
      }
    }
    list.sort((a, b) => b.compareTo(a)); // Newest month first
    return list;
  }

  // --- SUMMARY TOTALS (SINGLE-PASS CACHED) ---
  void _ensureSummaryTotals() {
    if (_cachedTotalChallan != null) return;
    double challanSum = 0.0;
    double discountSum = 0.0;
    double finalSum = 0.0;
    double paidSum = 0.0;
    double gstSum = 0.0;
    double unpaidSum = 0.0;
    double receivedSum = 0.0;
    int warningCount = 0;

    for (final c in filteredChallans) {
      challanSum += c.challanAmount;
      discountSum += c.discountAmount;
      finalSum += c.finalAmount;
      paidSum += c.paidAmount;
      gstSum += c.gstAmount;
      if (c.paymentOption == PaymentOption.cash) {
        unpaidSum += c.remainingAmount;
        receivedSum += c.paidAmount;
      } else if (c.paymentOption == PaymentOption.cheque) {
        if (c.chequeDetails?.status == ChequeStatus.cleared) {
          receivedSum += c.finalAmount;
        } else {
          unpaidSum += c.finalAmount;
        }
      }
      if (c.hasWarning) warningCount++;
    }

    _cachedTotalChallan = challanSum;
    _cachedTotalDiscount = discountSum;
    _cachedTotalFinal = finalSum;
    _cachedTotalPaid = paidSum;
    _cachedTotalGst = gstSum;
    _cachedTotalUnpaid = unpaidSum;
    _cachedTotalReceived = receivedSum;
    _cachedUnpaidWarningCount = warningCount;
  }

  double get totalChallanAmount {
    _ensureSummaryTotals();
    return _cachedTotalChallan!;
  }

  double get totalDiscountAmount {
    _ensureSummaryTotals();
    return _cachedTotalDiscount!;
  }

  double get totalFinalAmount {
    _ensureSummaryTotals();
    return _cachedTotalFinal!;
  }

  double get totalPaidAmount {
    _ensureSummaryTotals();
    return _cachedTotalPaid!;
  }

  double get totalGstAmount {
    _ensureSummaryTotals();
    return _cachedTotalGst!;
  }

  double get totalUnpaidAmount {
    _ensureSummaryTotals();
    return _cachedTotalUnpaid!;
  }

  double get totalReceivedAmount {
    _ensureSummaryTotals();
    return _cachedTotalReceived!;
  }

  int get unpaidWarningCount {
    _ensureSummaryTotals();
    return _cachedUnpaidWarningCount!;
  }

  /// Active overdue unpaid challans (due date passed and entry is not fully paid)
  List<ChallanEntry> get overdueChallans => _cachedOverdueChallans ??=
      challans.where((c) => !c.isFullyPaid && c.isPaymentOverdue).toList();

  int get overdueCount => overdueChallans.length;

  double get overdueAmount {
    double sum = 0.0;
    for (var c in overdueChallans) {
      if (c.paymentOption == PaymentOption.cash) {
        sum += c.remainingAmount;
      } else if (c.paymentOption == PaymentOption.cheque &&
          c.chequeDetails?.status != ChequeStatus.cleared) {
        sum += c.finalAmount;
      }
    }
    return sum;
  }

  // --- STICKY CHALLAN DATE & AUTO-NEXT CHALLAN NO ---
  void rememberChallanDate(DateTime date) {
    _lastUsedChallanDate = date;
    _storage.saveLastUsedChallanDate(date);
  }

  DateTime get defaultNextChallanDate {
    if (_lastUsedChallanDate != null) return _lastUsedChallanDate!;
    if (_challans.isNotEmpty) {
      final latest = _challans.reduce(
        (a, b) => a.createdAt.isAfter(b.createdAt) ? a : b,
      );
      return latest.date;
    }
    return DateTime.now();
  }

  String get suggestedNextChallanNo {
    String? base = _lastAddedChallanNo;
    if ((base == null || base.trim().isEmpty) && _challans.isNotEmpty) {
      final latest = _challans.reduce(
        (a, b) => a.createdAt.isAfter(b.createdAt) ? a : b,
      );
      base = latest.challanNo;
    }
    if (base == null || base.trim().isEmpty) return '';
    return incrementChallanNo(base);
  }

  static String incrementChallanNo(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return '';
    final match = RegExp(r'^(.*?)(\d+)$').firstMatch(trimmed);
    if (match == null) return '';
    final prefix = match.group(1)!;
    final numStr = match.group(2)!;
    final next = (int.tryParse(numStr) ?? 0) + 1;
    final padded = next.toString().padLeft(numStr.length, '0');
    return '$prefix$padded';
  }

  /// All unique months formatted as 'yyyy-MM' present across challans & expense entries
  List<String> get availableProfitLossMonths {
    final Set<String> months = {};
    final now = DateTime.now();
    months.add('${now.year}-${now.month.toString().padLeft(2, '0')}');

    for (var c in challans) {
      months.add('${c.date.year}-${c.date.month.toString().padLeft(2, '0')}');
    }
    for (var e in incomeExpenseEntries) {
      months.add('${e.date.year}-${e.date.month.toString().padLeft(2, '0')}');
    }

    final list = months.toList();
    list.sort((a, b) => b.compareTo(a)); // Newest first
    return list;
  }

  ProfitLossCalculation computeProfitLoss({
    Set<String>? selectedMonthKeys,
    String searchQuery = '',
  }) {
    final cleanQuery = searchQuery.trim().toLowerCase();

    // 1. Filter Expenses
    final expList = <IncomeExpenseEntry>[];
    for (var e in allExpenses) {
      if (selectedMonthKeys != null && selectedMonthKeys.isNotEmpty) {
        final key = '${e.date.year}-${e.date.month.toString().padLeft(2, '0')}';
        if (!selectedMonthKeys.contains(key)) continue;
      }
      if (cleanQuery.isNotEmpty) {
        final matchesPart = e.particular.toLowerCase().contains(cleanQuery);
        final matchesCat = e.category.toLowerCase().contains(cleanQuery);
        if (!matchesPart && !matchesCat) continue;
      }
      expList.add(e);
    }
    expList.sort((a, b) => b.date.compareTo(a.date));

    // 2. Filter Incomes (Challan collections from parties + custom incomes)
    final partyMap = <String, ({String displayName, double amount})>{};
    final partySummaryAcc = <String, ({String name, int count, double finalAmt, double recAmt, double pendAmt})>{};
    double challanPendingSum = 0.0;
    double challanReceivedSum = 0.0;
    for (var c in challans) {
      if (selectedMonthKeys != null && selectedMonthKeys.isNotEmpty) {
        final key = '${c.date.year}-${c.date.month.toString().padLeft(2, '0')}';
        if (!selectedMonthKeys.contains(key)) continue;
      }
      final pName = c.partyName.trim();
      final normKey = pName.toLowerCase();
      final isRealized = c.paymentOption == PaymentOption.cash ||
          c.chequeDetails?.status == ChequeStatus.cleared;
      final realizedAmt = isRealized ? c.paidAmount : 0.0;
      if (realizedAmt > 0) {
        challanReceivedSum += realizedAmt;
        final prev = partyMap[normKey];
        partyMap[normKey] = (
          displayName: prev?.displayName ?? pName,
          amount: (prev?.amount ?? 0.0) + realizedAmt,
        );
      }
      if (c.remainingAmount > 0) {
        challanPendingSum += c.remainingAmount;
      }

      if (cleanQuery.isEmpty || normKey.contains(cleanQuery)) {
        final prevS = partySummaryAcc[normKey];
        partySummaryAcc[normKey] = (
          name: prevS?.name ?? pName,
          count: (prevS?.count ?? 0) + 1,
          finalAmt: (prevS?.finalAmt ?? 0.0) + c.finalAmount,
          recAmt: (prevS?.recAmt ?? 0.0) + realizedAmt,
          pendAmt: (prevS?.pendAmt ?? 0.0) + c.remainingAmount,
        );
      }
    }

    final partySummaryList = partySummaryAcc.values
        .map(
          (v) => PartyChallanSummary(
            partyName: v.name,
            challanCount: v.count,
            finalAmount: v.finalAmt,
            receivedAmount: v.recAmt,
            pendingAmount: v.pendAmt,
          ),
        )
        .toList()
      ..sort((a, b) => b.finalAmount.compareTo(a.finalAmount));

    final incList = <IncomeExpenseEntry>[];
    partyMap.forEach((_, entry) {
      final partyName = entry.displayName;
      final amt = entry.amount;
      if (cleanQuery.isNotEmpty && !partyName.toLowerCase().contains(cleanQuery)) {
        return;
      }
      incList.add(IncomeExpenseEntry(
        id: 'party_inc_$partyName',
        type: EntryType.income,
        date: DateTime.now(),
        particular: partyName,
        amount: amt,
        category: 'Party Challan Collection',
        paymentMode: 'Ledger Collection',
        createdAt: DateTime.now(),
      ));
    });

    for (var e in allCustomIncomes) {
      if (selectedMonthKeys != null && selectedMonthKeys.isNotEmpty) {
        final key = '${e.date.year}-${e.date.month.toString().padLeft(2, '0')}';
        if (!selectedMonthKeys.contains(key)) continue;
      }
      if (cleanQuery.isNotEmpty) {
        final matchesPart = e.particular.toLowerCase().contains(cleanQuery);
        final matchesCat = e.category.toLowerCase().contains(cleanQuery);
        if (!matchesPart && !matchesCat) continue;
      }
      incList.add(e);
    }
    incList.sort((a, b) => b.amount.compareTo(a.amount));

    final totalExp = expList.fold(0.0, (sum, e) => sum + e.amount);
    final totalInc = incList.fold(0.0, (sum, e) => sum + e.amount);
    final net = totalInc - totalExp;

    return ProfitLossCalculation(
      expenses: expList,
      incomes: incList,
      totalExpenses: totalExp,
      totalIncome: totalInc,
      netAmount: net.abs(),
      isProfit: net >= 0,
      totalChallanReceived: challanReceivedSum,
      totalChallanPending: challanPendingSum,
      partyWiseSummary: partySummaryList,
    );
  }

  // --- AUDIT TRAIL & HISTORY LOGGING ---
  Future<void> addAuditLog(AuditLogEntry entry) async {
    _auditLogs.insert(0, entry);
    if (_auditLogs.length > 2000) {
      _auditLogs = _auditLogs.sublist(0, 2000);
    }
    await _storage.saveAuditLogs(_auditLogs);
    notifyListeners();
  }

  Future<void> logAction({
    required AuditAction action,
    required AuditEntityType entityType,
    required String entityId,
    required String entityTitle,
    String performedBy = 'OM MAVTAR',
    String userRole = 'MASTER',
    required String description,
    Map<String, dynamic> metadata = const {},
  }) async {
    final entry = AuditLogEntry(
      id: _uuid.v4(),
      timestamp: DateTime.now(),
      action: action,
      entityType: entityType,
      entityId: entityId,
      entityTitle: entityTitle,
      performedBy: performedBy,
      userRole: userRole,
      description: description,
      metadata: metadata,
    );
    await addAuditLog(entry);
  }

  Future<void> clearAuditLogs() async {
    _auditLogs.clear();
    await _storage.saveAuditLogs(_auditLogs);
    notifyListeners();
  }

  /// Indexed SQLite query for 1L–10L record paging without full-table memory scans.
  Future<List<ChallanEntry>> queryChallansPageFromDb({
    DateTime? startDate,
    DateTime? endDate,
    String? partyId,
    String? searchQuery,
    int page = 0,
    int pageSize = 50,
  }) =>
      _storage.db.queryChallansFiltered(
        startDate: startDate,
        endDate: endDate,
        partyId: partyId,
        searchQuery: searchQuery,
        limit: pageSize,
        offset: page * pageSize,
      );

  // --- CRUD & RECYCLE BIN: PARTIES ---
  Future<Party> addParty({
    required String name,
    String phone = '',
    String address = '',
    String gstNumber = '',
    double defaultDiscountPercent = 0.0,
    String performedBy = 'OM MAVTAR',
    String userRole = 'MASTER',
  }) async {
    final party = Party(
      id: _uuid.v4(),
      name: name.trim(),
      phone: phone.trim(),
      address: address.trim(),
      gstNumber: gstNumber.trim(),
      defaultDiscountPercent: defaultDiscountPercent,
      createdAt: DateTime.now(),
      createdBy: performedBy,
    );
    _parties.add(party);
    await _storage.saveParties(_parties);

    await logAction(
      action: AuditAction.create,
      entityType: AuditEntityType.party,
      entityId: party.id,
      entityTitle: party.name,
      performedBy: performedBy,
      userRole: userRole,
      description: 'Registered new commercial party: ${party.name}',
    );

    notifyListeners();
    return party;
  }

  Future<void> updateParty(Party updated, {String performedBy = 'OM MAVTAR', String userRole = 'MASTER'}) async {
    final idx = _parties.indexWhere((p) => p.id == updated.id);
    if (idx != -1) {
      final oldName = _parties[idx].name;
      _parties[idx] = updated.copyWith(
        lastModifiedBy: performedBy,
        lastModifiedAt: DateTime.now(),
      );
      bool challansChanged = false;
      if (oldName != updated.name) {
        for (int i = 0; i < _challans.length; i++) {
          if (_challans[i].partyId == updated.id && _challans[i].partyName != updated.name) {
            _challans[i] = _challans[i].copyWith(partyName: updated.name);
            challansChanged = true;
          }
        }
      }
      await _storage.saveParties(_parties);
      if (challansChanged) {
        await _storage.saveChallans(_challans);
      }

      await logAction(
        action: AuditAction.update,
        entityType: AuditEntityType.party,
        entityId: updated.id,
        entityTitle: updated.name,
        performedBy: performedBy,
        userRole: userRole,
        description: 'Updated party profile details for ${updated.name}',
      );

      notifyListeners();
    }
  }

  Future<void> moveToBinParty(String partyId, {String performedBy = 'OM MAVTAR', String userRole = 'MASTER'}) async {
    final idx = _parties.indexWhere((p) => p.id == partyId);
    if (idx != -1) {
      final p = _parties[idx];
      _parties[idx] = p.copyWith(
        isDeleted: true,
        deletedAt: DateTime.now(),
        deletedBy: performedBy,
      );
      _selectedPartyIds.remove(partyId);
      await _storage.saveParties(_parties);

      await logAction(
        action: AuditAction.softDelete,
        entityType: AuditEntityType.party,
        entityId: p.id,
        entityTitle: p.name,
        performedBy: performedBy,
        userRole: userRole,
        description: 'Moved party ${p.name} to Recycle Bin',
      );

      notifyListeners();
    }
  }

  Future<void> restoreParty(String partyId, {String performedBy = 'OM MAVTAR', String userRole = 'MASTER'}) async {
    final idx = _parties.indexWhere((p) => p.id == partyId);
    if (idx != -1) {
      final p = _parties[idx];
      _parties[idx] = p.copyWith(
        isDeleted: false,
        clearDeletedAt: true,
      );
      await _storage.saveParties(_parties);

      await logAction(
        action: AuditAction.restore,
        entityType: AuditEntityType.party,
        entityId: p.id,
        entityTitle: p.name,
        performedBy: performedBy,
        userRole: userRole,
        description: 'Restored party ${p.name} from Recycle Bin to active directory',
      );

      notifyListeners();
    }
  }

  Future<void> deletePermanentlyParty(String partyId, {String performedBy = 'OM MAVTAR', String userRole = 'MASTER'}) async {
    final idx = _parties.indexWhere((p) => p.id == partyId);
    final partyName = idx != -1 ? _parties[idx].name : partyId;
    _parties.removeWhere((p) => p.id == partyId);
    _selectedPartyIds.remove(partyId);
    await _storage.saveParties(_parties);

    await logAction(
      action: AuditAction.permanentDelete,
      entityType: AuditEntityType.party,
      entityId: partyId,
      entityTitle: partyName,
      performedBy: performedBy,
      userRole: userRole,
      description: 'Permanently purged party record for $partyName from database',
    );

    notifyListeners();
  }

  /// Backward compatibility: Deleting a party moves it to the Recycle Bin
  Future<void> deleteParty(String partyId) => moveToBinParty(partyId);

  // --- CRUD & RECYCLE BIN: CHALLAN ENTRIES ---
  /// Returns an active Challan matching the same Date + Party + Challan No.,
  /// or `null` if none exists (used to prevent accidental duplicate entries).
  ChallanEntry? findDuplicateChallan({
    required DateTime date,
    required String challanNo,
    required String partyId,
    String? partyName,
    String? excludeId,
  }) {
    final normNo = challanNo.trim().toUpperCase();
    if (normNo.isEmpty) return null;
    final normParty = (partyName ?? '').trim().toUpperCase();

    for (final c in _challans) {
      if (c.isDeleted) continue;
      if (excludeId != null && c.id == excludeId) continue;
      final sameDate = c.date.year == date.year &&
          c.date.month == date.month &&
          c.date.day == date.day;
      if (!sameDate) continue;
      if (c.challanNo.trim().toUpperCase() != normNo) continue;
      final sameParty = (partyId.isNotEmpty && c.partyId == partyId) ||
          (normParty.isNotEmpty && c.partyName.trim().toUpperCase() == normParty);
      if (sameParty) return c;
    }
    return null;
  }

  Future<ChallanEntry> addChallan({
    required DateTime date,
    required String challanNo,
    required String partyId,
    required String partyName,
    String designNo = '',
    String description = '',
    double qty = 0.0,
    double rate = 0.0,
    required double challanAmount,
    double discountAmount = 0.0,
    double discountPercent = 0.0,
    required double finalAmount,
    double? paidAmount,
    String gstBillNo = '',
    double gstAmount = 0.0,
    PaymentOption paymentOption = PaymentOption.cash,
    bool isCashPaid = true,
    ChequeDetails? chequeDetails,
    DateTime? paymentDueDate,
    String notes = '',
    List<ChallanLineItem> items = const [],
    String performedBy = 'OM MAVTAR',
    String userRole = 'MASTER',
  }) async {
    final entry = ChallanEntry(
      id: _uuid.v4(),
      date: date,
      challanNo: challanNo.trim(),
      partyId: partyId,
      partyName: partyName.trim(),
      designNo: designNo.trim(),
      description: description.trim(),
      qty: qty,
      rate: rate,
      challanAmount: challanAmount,
      discountAmount: discountAmount,
      discountPercent: discountPercent,
      finalAmount: finalAmount,
      paidAmount: paidAmount,
      gstBillNo: gstBillNo.trim(),
      gstAmount: gstAmount,
      paymentOption: paymentOption,
      isCashPaid: isCashPaid,
      chequeDetails: chequeDetails,
      paymentDueDate: paymentDueDate,
      notes: notes.trim(),
      items: items,
      createdAt: DateTime.now(),
      createdBy: performedBy,
    );

    _challans.insert(0, entry);
    _lastUsedChallanDate = date;
    _lastAddedChallanNo = challanNo.trim();
    await _storage.saveLastUsedChallanDate(date);
    await _storage.saveChallans(_challans);
    await _syncChallanCashbookEntry(entry);

    await logAction(
      action: AuditAction.create,
      entityType: AuditEntityType.challan,
      entityId: entry.id,
      entityTitle: 'Challan #${entry.challanNo} (${entry.partyName})',
      performedBy: performedBy,
      userRole: userRole,
      description: 'Created delivery challan #${entry.challanNo} for ${entry.partyName} (Final Amt: ₹${Formatters.currency(entry.finalAmount)})',
    );

    notifyListeners();
    return entry;
  }

  Future<void> updateChallan(ChallanEntry updated, {String performedBy = 'OM MAVTAR', String userRole = 'MASTER'}) async {
    final idx = _challans.indexWhere((c) => c.id == updated.id);
    if (idx != -1) {
      final stamped = updated.copyWith(
        lastModifiedBy: performedBy,
        lastModifiedAt: DateTime.now(),
      );
      _challans[idx] = stamped;
      await _storage.saveChallans(_challans);
      await _syncChallanCashbookEntry(stamped);

      await logAction(
        action: AuditAction.update,
        entityType: AuditEntityType.challan,
        entityId: stamped.id,
        entityTitle: 'Challan #${stamped.challanNo} (${stamped.partyName})',
        performedBy: performedBy,
        userRole: userRole,
        description: 'Updated challan #${stamped.challanNo} details (Final Amt: ₹${Formatters.currency(stamped.finalAmount)})',
      );

      notifyListeners();
    }
  }

  Future<void> moveToBinChallan(String id, {String performedBy = 'OM MAVTAR', String userRole = 'MASTER'}) async {
    final idx = _challans.indexWhere((c) => c.id == id);
    if (idx != -1) {
      final c = _challans[idx];
      _challans[idx] = c.copyWith(
        isDeleted: true,
        deletedAt: DateTime.now(),
        deletedBy: performedBy,
      );
      await _storage.saveChallans(_challans);
      await _removeChallanCashbookEntry(c.id);

      await logAction(
        action: AuditAction.softDelete,
        entityType: AuditEntityType.challan,
        entityId: c.id,
        entityTitle: 'Challan #${c.challanNo} (${c.partyName})',
        performedBy: performedBy,
        userRole: userRole,
        description: 'Moved challan #${c.challanNo} to Recycle Bin',
      );

      notifyListeners();
    }
  }

  Future<void> restoreChallan(String id, {String performedBy = 'OM MAVTAR', String userRole = 'MASTER'}) async {
    final idx = _challans.indexWhere((c) => c.id == id);
    if (idx != -1) {
      final c = _challans[idx];
      final restored = c.copyWith(
        isDeleted: false,
        clearDeletedAt: true,
      );
      _challans[idx] = restored;
      await _storage.saveChallans(_challans);
      await _syncChallanCashbookEntry(restored);

      await logAction(
        action: AuditAction.restore,
        entityType: AuditEntityType.challan,
        entityId: c.id,
        entityTitle: 'Challan #${c.challanNo} (${c.partyName})',
        performedBy: performedBy,
        userRole: userRole,
        description: 'Restored challan #${c.challanNo} from Recycle Bin to active ledger',
      );

      notifyListeners();
    }
  }

  Future<void> deletePermanentlyChallan(String id, {String performedBy = 'OM MAVTAR', String userRole = 'MASTER'}) async {
    final idx = _challans.indexWhere((c) => c.id == id);
    final title = idx != -1 ? 'Challan #${_challans[idx].challanNo} (${_challans[idx].partyName})' : 'Challan ID $id';
    _challans.removeWhere((c) => c.id == id);
    await _storage.saveChallans(_challans);
    await _removeChallanCashbookEntry(id);

    await logAction(
      action: AuditAction.permanentDelete,
      entityType: AuditEntityType.challan,
      entityId: id,
      entityTitle: title,
      performedBy: performedBy,
      userRole: userRole,
      description: 'Permanently purged challan record ($title) from database',
    );

    notifyListeners();
  }

  Future<void> _syncChallanCashbookEntry(ChallanEntry entry) async {
    if (!_autoSyncCashToCashbook) return;
    final linkedId = 'challan_cash_${entry.id}';
    final shouldExist = !entry.isDeleted &&
        entry.paymentOption == PaymentOption.cash &&
        entry.paidAmount > 0;
    final existingIdx = _cashBookEntries.indexWhere((e) => e.id == linkedId);
    if (!shouldExist) {
      if (existingIdx != -1) {
        _cashBookEntries.removeAt(existingIdx);
        await _storage.saveCashBookEntries(_cashBookEntries);
      }
      return;
    }

    final synced = CashBookEntry(
      id: linkedId,
      type: CashBookType.cashIn,
      date: entry.date,
      description: 'Challan #${entry.challanNo} • ${entry.partyName}',
      amount: entry.paidAmount,
      notes: 'Auto-synced from Cash Challan',
      createdAt: entry.createdAt,
    );
    if (existingIdx != -1) {
      _cashBookEntries[existingIdx] = synced;
    } else {
      _cashBookEntries.insert(0, synced);
    }
    _cashBookEntries.sort((a, b) => b.date.compareTo(a.date));
    await _storage.saveCashBookEntries(_cashBookEntries);
  }

  Future<void> _removeChallanCashbookEntry(String challanId) async {
    final linkedId = 'challan_cash_$challanId';
    final before = _cashBookEntries.length;
    _cashBookEntries.removeWhere((e) => e.id == linkedId);
    if (_cashBookEntries.length != before) {
      await _storage.saveCashBookEntries(_cashBookEntries);
    }
  }

  /// Backward compatibility: Deleting a challan moves it to the Recycle Bin
  Future<void> deleteChallan(String id) => moveToBinChallan(id);

  // --- EMPTY RECYCLE BIN ---
  Future<void> emptyRecycleBin({String performedBy = 'OM MAVTAR', String userRole = 'MASTER'}) async {
    final deletedIncomeExpenseCount = _incomeExpenseEntries.where((e) => e.isDeleted).length;
    final count = deletedChallans.length + deletedParties.length + deletedIncomeExpenseCount;
    _challans.removeWhere((c) => c.isDeleted);
    _parties.removeWhere((p) => p.isDeleted);
    _incomeExpenseEntries.removeWhere((e) => e.isDeleted);
    await _storage.saveChallans(_challans);
    await _storage.saveParties(_parties);
    await _storage.saveIncomeExpenseEntries(_incomeExpenseEntries);

    await logAction(
      action: AuditAction.permanentDelete,
      entityType: AuditEntityType.settings,
      entityId: 'recycle_bin',
      entityTitle: 'Recycle Bin',
      performedBy: performedBy,
      userRole: userRole,
      description: 'Emptied Recycle Bin: permanently purged $count soft-deleted records',
    );

    notifyListeners();
  }

  // --- THEME & COLOR CUSTOMIZATION ---
  Future<void> toggleTheme() async {
    _isDarkMode = !_isDarkMode;
    await _storage.setDarkMode(_isDarkMode);
    notifyListeners();
  }

  Future<void> setThemePreset(String name, Color primary) async {
    _themePreset = name;
    _primaryColor = primary;
    AppColors.primary = primary;
    await _storage.setThemePresetName(name);
    await _storage.setThemePrimaryColorValue(primary.toARGB32());
    notifyListeners();
  }

  Future<void> setPrimaryColor(Color color) async {
    _primaryColor = color;
    AppColors.primary = color;
    _themePreset = 'Custom';
    await _storage.setThemePresetName('Custom');
    await _storage.setThemePrimaryColorValue(color.toARGB32());
    notifyListeners();
  }

  Future<void> setSuccessColor(Color color) async {
    _successColor = color;
    await _storage.setStatusSuccessColorValue(color.toARGB32());
    notifyListeners();
  }

  Future<void> setWarningColor(Color color) async {
    _warningColor = color;
    await _storage.setStatusWarningColorValue(color.toARGB32());
    notifyListeners();
  }

  Future<void> setPartialColor(Color color) async {
    _partialColor = color;
    await _storage.setStatusPartialColorValue(color.toARGB32());
    notifyListeners();
  }

  Future<void> setHighContrast(bool value) async {
    _isHighContrast = value;
    await _storage.setHighContrast(value);
    notifyListeners();
  }

  // --- BACKUP & RESTORE ---
  static bool isSameChallanContent(ChallanEntry a, ChallanEntry b) {
    final sameDate = a.date.year == b.date.year &&
        a.date.month == b.date.month &&
        a.date.day == b.date.day;
    if (!sameDate) return false;

    if (a.challanNo.trim().toUpperCase() != b.challanNo.trim().toUpperCase()) {
      return false;
    }

    if (a.partyName.trim().toUpperCase() != b.partyName.trim().toUpperCase()) {
      return false;
    }

    if (a.designNo.trim().toUpperCase() != b.designNo.trim().toUpperCase()) {
      return false;
    }

    if ((a.finalAmount - b.finalAmount).abs() > 0.01) return false;
    if ((a.challanAmount - b.challanAmount).abs() > 0.01) return false;
    if ((a.discountAmount - b.discountAmount).abs() > 0.01) return false;

    if (a.gstBillNo.trim().toUpperCase() != b.gstBillNo.trim().toUpperCase()) {
      return false;
    }
    if ((a.gstAmount - b.gstAmount).abs() > 0.01) return false;

    if (a.paymentOption != b.paymentOption) return false;
    if (a.isCashPaid != b.isCashPaid) return false;

    if (a.items.length != b.items.length) return false;
    for (int i = 0; i < a.items.length; i++) {
      final ia = a.items[i];
      final ib = b.items[i];
      if (ia.designNo.trim().toUpperCase() != ib.designNo.trim().toUpperCase()) {
        return false;
      }
      if (ia.description.trim().toUpperCase() != ib.description.trim().toUpperCase()) {
        return false;
      }
      if ((ia.qty - ib.qty).abs() > 0.01) return false;
      if ((ia.rate - ib.rate).abs() > 0.01) return false;
      if ((ia.amount - ib.amount).abs() > 0.01) return false;
    }

    return true;
  }

  static bool isSamePartyContent(Party a, Party b) {
    return a.name.trim().toUpperCase() == b.name.trim().toUpperCase() &&
        a.phone.trim() == b.phone.trim() &&
        a.address.trim().toUpperCase() == b.address.trim().toUpperCase() &&
        a.gstNumber.trim().toUpperCase() == b.gstNumber.trim().toUpperCase();
  }

  // --- REAL REGISTERED PARTIES (FROM NOTEBOOK REGISTER) ---
  static const List<String> initialPartyNames = [
    'Manav Fab',
    'Swastik Creation',
    'Kamdar Silk Mills',
    'Heera Enterprise',
    'Radhe Mohan Silk Mills',
    'Chirag Creation',
    'Omkar Parag',
    'Guru Dharmesh Bhai',
    'Maya Silk Mills',
    'Paree Pratik',
    'Moti Mohan',
    'Shree Om Creation',
    'Pratham Trading',
    'Rakesh Corporation',
    'Varnika',
    'MRT Creation',
  ];

  Future<void> _seedRealParties() async {
    final now = DateTime.now();
    _parties = [];
    for (int i = 0; i < initialPartyNames.length; i++) {
      _parties.add(
        Party(
          id: _uuid.v4(),
          name: initialPartyNames[i],
          phone: '',
          address: '',
          gstNumber: '',
          createdAt: now.subtract(Duration(minutes: (initialPartyNames.length - i) * 5)),
        ),
      );
    }
    await _storage.saveParties(_parties);

    // Ledger starts completely clean with 0 dummy records
    _challans = [];
    await _storage.saveChallans(_challans);

    _viewMode = LedgerViewMode.table;
    await _storage.setLedgerViewMode(LedgerViewMode.table.name);
  }

  Future<void> _cleanAndSeedRealParties() async {
    // 1. Remove old dummy parties
    const dummyNames = {
      'ramesh patel & sons',
      'shreeji traders',
      'krishna textile mills',
    };
    _parties.removeWhere((p) => dummyNames.contains(p.name.trim().toLowerCase()));

    // 2. Remove old dummy challans
    const dummyChallans = {
      'ch-2026-101',
      'ch-2026-098',
      'ch-2026-092',
      'ch-2026-085',
    };
    _challans.removeWhere((c) => dummyChallans.contains(c.challanNo.trim().toLowerCase()));

    // 3. Ensure all 16 notebook parties exist in _parties
    final existingNames = _parties.map((p) => p.name.trim().toLowerCase()).toSet();
    final now = DateTime.now();
    final toAdd = <Party>[];
    for (int i = 0; i < initialPartyNames.length; i++) {
      final name = initialPartyNames[i];
      if (!existingNames.contains(name.toLowerCase())) {
        toAdd.add(
          Party(
            id: _uuid.v4(),
            name: name,
            phone: '',
            address: '',
            gstNumber: '',
            createdAt: now.subtract(Duration(minutes: (initialPartyNames.length - i) * 5)),
          ),
        );
      }
    }
    _parties.addAll(toAdd);

    // 4. Save clean data
    await _storage.saveParties(_parties);
    await _storage.saveChallans(_challans);

    // 5. Default view mode to table
    _viewMode = LedgerViewMode.table;
    await _storage.setLedgerViewMode(LedgerViewMode.table.name);
  }
}
