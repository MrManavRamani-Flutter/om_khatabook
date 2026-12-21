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

enum BackupImportMode {
  merge, // Combine / Merge with existing data (preserves both, duplicates skipped)
  replace, // Clean overwrite / erase existing data
}

enum ChallanSortField {
  date('Date'),
  challanNo('Challan #');

  final String label;
  const ChallanSortField(this.label);
}

class PartyChallanSummary {
  final String partyName;
  final int challanCount;
  final double finalAmount;
  final double receivedAmount;
  final double pendingAmount;

  const PartyChallanSummary({
    required this.partyName,
    required this.challanCount,
    required this.finalAmount,
    required this.receivedAmount,
    required this.pendingAmount,
  });
}

class ProfitLossCalculation {
  final List<IncomeExpenseEntry> expenses;
  final List<IncomeExpenseEntry> incomes;
  final double totalExpenses;
  final double totalIncome;
  final double netAmount;
  final bool isProfit;
  final double totalChallanReceived;
  final double totalChallanPending;
  final List<PartyChallanSummary> partyWiseSummary;

  ProfitLossCalculation({
    required this.expenses,
    required this.incomes,
    required this.totalExpenses,
    required this.totalIncome,
    required this.netAmount,
    required this.isProfit,
    this.totalChallanReceived = 0.0,
    this.totalChallanPending = 0.0,
    this.partyWiseSummary = const [],
  });
}

class BackupAnalysisResult {
  final bool isValid;
  final String? errorMessage;
  final List<ChallanEntry> challans;
  final List<Party> parties;
  final List<IncomeExpenseEntry> incomeExpenseEntries;
  final List<LedgerCategoryItem> ledgerCategoryItems;
  final List<BankAccount> bankAccounts;
  final List<String> challanDescriptions;
  final List<String> challanSizes;
  final List<CashBookEntry> cashBookEntries;
  final double? cashBookAlertLimit;
  final Map<String, dynamic>? branding;
  final bool isPartialOrLegacy;
  final int totalChallans;
  final int totalParties;

  BackupAnalysisResult({
    required this.isValid,
    this.errorMessage,
    this.challans = const [],
    this.parties = const [],
    this.incomeExpenseEntries = const [],
    this.ledgerCategoryItems = const [],
    this.bankAccounts = const [],
    this.challanDescriptions = const [],
    this.challanSizes = const [],
    this.cashBookEntries = const [],
    this.cashBookAlertLimit,
    this.branding,
    this.isPartialOrLegacy = false,
    this.totalChallans = 0,
    this.totalParties = 0,
  });
}

class BackupImportSummary {
  final bool success;
  final BackupImportMode mode;
  final int challansAdded;
  final int challansDuplicateSkipped;
  final int partiesAdded;
  final int partiesDuplicateSkipped;
  final int totalActiveChallans;
  final int totalActiveParties;
  final String message;

  BackupImportSummary({
    required this.success,
    required this.mode,
    this.challansAdded = 0,
    this.challansDuplicateSkipped = 0,
    this.partiesAdded = 0,
    this.partiesDuplicateSkipped = 0,
    this.totalActiveChallans = 0,
    this.totalActiveParties = 0,
    required this.message,
  });
}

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

  // --- PROFIT & LOSS / INCOME & EXPENSES ---
  List<IncomeExpenseEntry> get incomeExpenseEntries =>
      _incomeExpenseEntries.where((e) => !e.isDeleted).toList();

  List<IncomeExpenseEntry> get allExpenses =>
      incomeExpenseEntries.where((e) => e.isExpense).toList();

  List<IncomeExpenseEntry> get allCustomIncomes =>
      incomeExpenseEntries.where((e) => e.isIncome).toList();

  Future<void> addIncomeExpenseEntry(IncomeExpenseEntry entry) async {
    _incomeExpenseEntries.insert(0, entry);
    await _storage.saveIncomeExpenseEntries(_incomeExpenseEntries);
    await logAction(
      action: AuditAction.create,
      entityType: AuditEntityType.challan,
      entityId: entry.id,
      entityTitle: '${entry.type.name.toUpperCase()}: ${entry.particular}',
      performedBy: 'OM MAVTAR',
      userRole: 'MASTER',
      description: 'Added ${entry.type.name} entry: ${entry.particular} (${Formatters.currency(entry.amount)})',
    );
    notifyListeners();
  }

  Future<void> updateIncomeExpenseEntry(IncomeExpenseEntry updated) async {
    final idx = _incomeExpenseEntries.indexWhere((e) => e.id == updated.id);
    if (idx != -1) {
      _incomeExpenseEntries[idx] = updated;
      await _storage.saveIncomeExpenseEntries(_incomeExpenseEntries);
      await logAction(
        action: AuditAction.update,
        entityType: AuditEntityType.challan,
        entityId: updated.id,
        entityTitle: '${updated.type.name.toUpperCase()}: ${updated.particular}',
        performedBy: 'OM MAVTAR',
        userRole: 'MASTER',
        description: 'Updated ${updated.type.name} entry: ${updated.particular} (${Formatters.currency(updated.amount)})',
      );
      notifyListeners();
    }
  }

  Future<void> deleteIncomeExpenseEntry(String id) async {
    final idx = _incomeExpenseEntries.indexWhere((e) => e.id == id);
    if (idx != -1) {
      final removed = _incomeExpenseEntries[idx];
      _incomeExpenseEntries.removeAt(idx);
      await _storage.saveIncomeExpenseEntries(_incomeExpenseEntries);
      await logAction(
        action: AuditAction.permanentDelete,
        entityType: AuditEntityType.challan,
        entityId: removed.id,
        entityTitle: '${removed.type.name.toUpperCase()}: ${removed.particular}',
        performedBy: 'OM MAVTAR',
        userRole: 'MASTER',
        description: 'Deleted ${removed.type.name} entry: ${removed.particular}',
      );
      notifyListeners();
    }
  }

  // --- LEDGER CATEGORY ITEMS (EXPENSES & INCOME PRESETS) ---
  List<LedgerCategoryItem> get ledgerCategoryItems =>
      List.unmodifiable(_ledgerCategoryItems);

  List<LedgerCategoryItem> get expenseCategoryItems =>
      _ledgerCategoryItems.where((i) => i.isExpense).toList();

  List<LedgerCategoryItem> get incomeCategoryItems =>
      _ledgerCategoryItems.where((i) => i.isIncome).toList();

  // --- CASH BOOK (GREEN-RED LEDGER) ---
  List<CashBookEntry> get cashBookEntries => List.unmodifiable(_cashBookEntries);
  List<CashBookEntry> get cashBookInEntries =>
      _cashBookEntries.where((e) => e.isCashIn).toList();
  List<CashBookEntry> get cashBookOutEntries =>
      _cashBookEntries.where((e) => e.isCashOut).toList();
  double get cashBookTotalIn =>
      _cashBookEntries.where((e) => e.isCashIn).fold(0.0, (s, e) => s + e.amount);
  double get cashBookTotalOut =>
      _cashBookEntries.where((e) => e.isCashOut).fold(0.0, (s, e) => s + e.amount);
  double get cashBookBalance => cashBookTotalIn - cashBookTotalOut;
  double get cashBookAlertLimit => _cashBookAlertLimit;
  bool get isCashBookLowBalance =>
      (_cashBookAlertLimit > 0 && cashBookBalance <= _cashBookAlertLimit) ||
      cashBookBalance < 0;

  Future<void> addCashBookEntry(CashBookEntry entry) async {
    _cashBookEntries.insert(0, entry);
    _cashBookEntries.sort((a, b) => b.date.compareTo(a.date));
    await _storage.saveCashBookEntries(_cashBookEntries);
    await logAction(
      action: AuditAction.create,
      entityType: AuditEntityType.challan,
      entityId: entry.id,
      entityTitle: 'CASH BOOK (${entry.isCashIn ? "IN" : "OUT"}): ${entry.description}',
      performedBy: 'OM MAVTAR',
      userRole: 'MASTER',
      description: 'Added Cash Book ${entry.isCashIn ? "Cash In (Green)" : "Cash Out (Red)"}: ${entry.description} (${Formatters.currency(entry.amount)})',
    );
    notifyListeners();
  }

  Future<void> updateCashBookEntry(CashBookEntry updated) async {
    final idx = _cashBookEntries.indexWhere((e) => e.id == updated.id);
    if (idx != -1) {
      _cashBookEntries[idx] = updated;
      _cashBookEntries.sort((a, b) => b.date.compareTo(a.date));
      await _storage.saveCashBookEntries(_cashBookEntries);
      await logAction(
        action: AuditAction.update,
        entityType: AuditEntityType.challan,
        entityId: updated.id,
        entityTitle: 'CASH BOOK (${updated.isCashIn ? "IN" : "OUT"}): ${updated.description}',
        performedBy: 'OM MAVTAR',
        userRole: 'MASTER',
        description: 'Updated Cash Book entry: ${updated.description} (${Formatters.currency(updated.amount)})',
      );
      notifyListeners();
    }
  }

  Future<void> deleteCashBookEntry(String id) async {
    final idx = _cashBookEntries.indexWhere((e) => e.id == id);
    if (idx != -1) {
      final removed = _cashBookEntries.removeAt(idx);
      await _storage.saveCashBookEntries(_cashBookEntries);
      await logAction(
        action: AuditAction.permanentDelete,
        entityType: AuditEntityType.challan,
        entityId: removed.id,
        entityTitle: 'CASH BOOK (${removed.isCashIn ? "IN" : "OUT"}): ${removed.description}',
        performedBy: 'OM MAVTAR',
        userRole: 'MASTER',
        description: 'Deleted Cash Book entry: ${removed.description} (${Formatters.currency(removed.amount)})',
      );
      notifyListeners();
    }
  }

  Future<void> setCashBookAlertLimit(double limit) async {
    _cashBookAlertLimit = limit < 0 ? 0.0 : limit;
    await _storage.setCashBookAlertLimit(_cashBookAlertLimit);
    await logAction(
      action: AuditAction.settingsChange,
      entityType: AuditEntityType.settings,
      entityId: 'cash_book_limit',
      entityTitle: 'Cash Book Alert Limit',
      performedBy: 'OM MAVTAR',
      userRole: 'MASTER',
      description: 'Updated Cash Book Low Balance Alert Limit to ${Formatters.currency(_cashBookAlertLimit)}',
    );
    notifyListeners();
  }

  Future<void> addLedgerCategoryItem(LedgerCategoryItem item) async {
    _ledgerCategoryItems.insert(0, item);
    await _storage.saveLedgerCategoryItems(_ledgerCategoryItems);
    await logAction(
      action: AuditAction.create,
      entityType: AuditEntityType.challan,
      entityId: item.id,
      entityTitle: '${item.type.name.toUpperCase()} ITEM: ${item.name}',
      performedBy: 'OM MAVTAR',
      userRole: 'MASTER',
      description: 'Added ${item.type.name} category item: ${item.name} (${item.category})',
    );
    notifyListeners();
  }

  Future<void> updateLedgerCategoryItem(LedgerCategoryItem updated) async {
    final idx = _ledgerCategoryItems.indexWhere((i) => i.id == updated.id);
    if (idx != -1) {
      _ledgerCategoryItems[idx] = updated;
      await _storage.saveLedgerCategoryItems(_ledgerCategoryItems);
      await logAction(
        action: AuditAction.update,
        entityType: AuditEntityType.challan,
        entityId: updated.id,
        entityTitle: '${updated.type.name.toUpperCase()} ITEM: ${updated.name}',
        performedBy: 'OM MAVTAR',
        userRole: 'MASTER',
        description: 'Updated ${updated.type.name} category item: ${updated.name}',
      );
      notifyListeners();
    }
  }

  Future<void> deleteLedgerCategoryItem(String id) async {
    final idx = _ledgerCategoryItems.indexWhere((i) => i.id == id);
    if (idx != -1) {
      final removed = _ledgerCategoryItems[idx];
      _ledgerCategoryItems.removeAt(idx);
      await _storage.saveLedgerCategoryItems(_ledgerCategoryItems);
      await logAction(
        action: AuditAction.permanentDelete,
        entityType: AuditEntityType.challan,
        entityId: removed.id,
        entityTitle: '${removed.type.name.toUpperCase()} ITEM: ${removed.name}',
        performedBy: 'OM MAVTAR',
        userRole: 'MASTER',
        description: 'Deleted ${removed.type.name} category item: ${removed.name}',
      );
      notifyListeners();
    }
  }

  Future<void> resetDefaultLedgerCategoryItems() async {
    _ledgerCategoryItems = LedgerCategoryItem.defaultItems();
    await _storage.saveLedgerCategoryItems(_ledgerCategoryItems);
    notifyListeners();
  }

  // --- CHALLAN DESCRIPTIONS & SIZES ---
  List<String> get challanDescriptions => List.unmodifiable(_challanDescriptions);
  List<String> get challanSizes => List.unmodifiable(_challanSizes);

  /// Combined searchable presets: every `Desc - Size`, plus standalone `Desc` and `Size`.
  List<String> get combinedDescriptionSizeOptions {
    final results = <String>[];
    final seen = <String>{};
    for (final desc in _challanDescriptions) {
      for (final size in _challanSizes) {
        final combo = '$desc - $size';
        if (seen.add(combo.toUpperCase())) results.add(combo);
      }
      if (seen.add(desc.toUpperCase())) results.add(desc);
    }
    for (final size in _challanSizes) {
      if (seen.add(size.toUpperCase())) results.add(size);
    }
    return results;
  }

  Future<void> addChallanDescription(String value) async {
    final clean = formatCasedText(value.trim());
    if (clean.isEmpty) return;
    if (_challanDescriptions.any((d) => d.toLowerCase() == clean.toLowerCase())) {
      return;
    }
    _challanDescriptions.insert(0, clean);
    await _storage.saveChallanDescriptions(_challanDescriptions);
    notifyListeners();
  }

  Future<void> updateChallanDescription(int index, String newValue) async {
    if (index < 0 || index >= _challanDescriptions.length) return;
    final clean = formatCasedText(newValue.trim());
    if (clean.isEmpty) return;
    _challanDescriptions[index] = clean;
    await _storage.saveChallanDescriptions(_challanDescriptions);
    notifyListeners();
  }

  Future<void> deleteChallanDescription(int index) async {
    if (index < 0 || index >= _challanDescriptions.length) return;
    _challanDescriptions.removeAt(index);
    await _storage.saveChallanDescriptions(_challanDescriptions);
    notifyListeners();
  }

  Future<void> addChallanSize(String value) async {
    final clean = formatCasedText(value.trim());
    if (clean.isEmpty) return;
    if (_challanSizes.any((s) => s.toLowerCase() == clean.toLowerCase())) {
      return;
    }
    _challanSizes.insert(0, clean);
    await _storage.saveChallanSizes(_challanSizes);
    notifyListeners();
  }

  Future<void> updateChallanSize(int index, String newValue) async {
    if (index < 0 || index >= _challanSizes.length) return;
    final clean = formatCasedText(newValue.trim());
    if (clean.isEmpty) return;
    _challanSizes[index] = clean;
    await _storage.saveChallanSizes(_challanSizes);
    notifyListeners();
  }

  Future<void> deleteChallanSize(int index) async {
    if (index < 0 || index >= _challanSizes.length) return;
    _challanSizes.removeAt(index);
    await _storage.saveChallanSizes(_challanSizes);
    notifyListeners();
  }

  Future<void> resetDefaultDescriptionsAndSizes() async {
    _challanDescriptions =
        List<String>.from(StorageService.defaultChallanDescriptions);
    _challanSizes = List<String>.from(StorageService.defaultChallanSizes);
    await _storage.saveChallanDescriptions(_challanDescriptions);
    await _storage.saveChallanSizes(_challanSizes);
    notifyListeners();
  }

  // --- BANK ACCOUNTS (CHEQUE DEPOSIT MASTER) ---
  List<BankAccount> get bankAccounts => List.unmodifiable(_bankAccounts);

  Future<bool> addBankAccount({
    required String bankName,
    required String accountName,
    required String accountNumber,
    String ifscCode = '',
  }) async {
    final cleanBank = formatCasedText(bankName.trim());
    final cleanAccName = formatCasedText(accountName.trim());
    final cleanAccNo = accountNumber.trim().toUpperCase();
    final cleanIfsc = ifscCode.trim().toUpperCase();
    if (cleanBank.isEmpty) return false;

    final isDuplicate = _bankAccounts.any(
      (b) =>
          b.bankName.trim().toLowerCase() == cleanBank.toLowerCase() &&
          b.accountNumber.trim().toUpperCase() == cleanAccNo,
    );
    if (isDuplicate) return false;

    final account = BankAccount(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      bankName: cleanBank,
      accountName: cleanAccName,
      accountNumber: cleanAccNo,
      ifscCode: cleanIfsc,
      createdAt: DateTime.now(),
    );
    _bankAccounts.insert(0, account);
    await _storage.saveBankAccounts(_bankAccounts);
    notifyListeners();
    return true;
  }

  Future<void> updateBankAccount(BankAccount updated) async {
    final idx = _bankAccounts.indexWhere((b) => b.id == updated.id);
    if (idx == -1) return;
    _bankAccounts[idx] = updated.copyWith(
      bankName: formatCasedText(updated.bankName.trim()),
      accountName: formatCasedText(updated.accountName.trim()),
      accountNumber: updated.accountNumber.trim().toUpperCase(),
      ifscCode: updated.ifscCode.trim().toUpperCase(),
    );
    await _storage.saveBankAccounts(_bankAccounts);
    notifyListeners();
  }

  Future<void> deleteBankAccount(String id) async {
    _bankAccounts.removeWhere((b) => b.id == id);
    await _storage.saveBankAccounts(_bankAccounts);
    notifyListeners();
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
  Future<String> exportBackup() async {
    return await _storage.saveBackupToDocuments();
  }

  Future<List<File>> getRecentBackupFiles() async {
    return await _storage.getRecentBackupFiles();
  }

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

  BackupAnalysisResult analyzeBackupJson(String jsonString) {
    try {
      final trimmed = jsonString.trim();
      if (trimmed.isEmpty) {
        return BackupAnalysisResult(
          isValid: false,
          errorMessage: 'Backup content is empty.',
        );
      }
      final decoded = jsonDecode(trimmed);
      List<dynamic> rawChallans = [];
      List<dynamic> rawParties = [];
      List<dynamic> rawEntries = [];
      List<dynamic> rawCategoryItems = [];
      Map<String, dynamic>? brandingMap;
      bool isPartial = false;

      if (decoded is List) {
        isPartial = true;
        for (var item in decoded) {
          if (item is Map) {
            final m = Map<String, dynamic>.from(item);
            if (m.containsKey('challanNo') ||
                m.containsKey('challanAmount') ||
                m.containsKey('partyName')) {
              rawChallans.add(m);
            } else if (m.containsKey('name') || m.containsKey('gstNumber')) {
              rawParties.add(m);
            } else {
              rawChallans.add(m);
            }
          }
        }
      } else if (decoded is Map) {
        final map = Map<String, dynamic>.from(decoded);

        if (map['challans'] is List) {
          rawChallans = map['challans'] as List;
        } else if (map['transactions'] is List) {
          final txList = map['transactions'] as List;
          rawChallans = txList.map((tx) {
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
                'paymentOption': 'cash',
                'paymentStatus': 'paid',
                'notes': m['description'] ?? m['notes'] ?? m['remarks'] ?? '',
                'createdAt': m['createdAt'] ?? DateTime.now().toIso8601String(),
                'createdBy': 'OM MAVTAR',
              };
            }
            return tx;
          }).toList();
          isPartial = true;
        } else if (map['entries'] is List) {
          rawChallans = map['entries'] as List;
          isPartial = true;
        } else if (map['records'] is List) {
          rawChallans = map['records'] as List;
          isPartial = true;
        } else if (map['data'] is List) {
          rawChallans = map['data'] as List;
          isPartial = true;
        }

        if (map['parties'] is List) {
          rawParties = map['parties'] as List;
        } else if (map['customers'] is List) {
          rawParties = map['customers'] as List;
          isPartial = true;
        } else if (map['clients'] is List) {
          rawParties = map['clients'] as List;
          isPartial = true;
        }

        if (map['branding'] is Map) {
          brandingMap = Map<String, dynamic>.from(map['branding'] as Map);
        } else if (map['settings'] is Map) {
          brandingMap = Map<String, dynamic>.from(map['settings'] as Map);
        } else if (map['profile'] is Map) {
          final p = Map<String, dynamic>.from(map['profile'] as Map);
          brandingMap = {
            'companyName': p['groupName'] ?? 'OM Mavtar Group',
            'adminName': p['ownerName'] ?? 'OM Mavtar Admin',
          };
        }

        if (map['incomeExpenseEntries'] is List) {
          rawEntries = map['incomeExpenseEntries'] as List;
        } else if (map['dayEntries'] is List) {
          final deList = map['dayEntries'] as List;
          rawEntries = deList.map((de) {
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
        }

        if (map['ledgerCategoryItems'] is List) {
          rawCategoryItems = map['ledgerCategoryItems'] as List;
        }
      } else {
        return BackupAnalysisResult(
          isValid: false,
          errorMessage: 'Unrecognized JSON data format. Expected JSON Object or Array.',
        );
      }

      final parsedChallans = <ChallanEntry>[];
      for (var item in rawChallans) {
        if (item is Map) {
          try {
            final c = ChallanEntry.fromJson(Map<String, dynamic>.from(item));
            parsedChallans.add(c);
          } catch (e) {
            debugPrint('Skipping malformed challan entry: $e');
          }
        }
      }

      final parsedParties = <Party>[];
      for (var item in rawParties) {
        if (item is Map) {
          try {
            final p = Party.fromJson(Map<String, dynamic>.from(item));
            parsedParties.add(p);
          } catch (e) {
            debugPrint('Skipping malformed party entry: $e');
          }
        }
      }

      if (parsedParties.isEmpty && parsedChallans.isNotEmpty) {
        final Set<String> seenNames = {};
        for (var c in parsedChallans) {
          final cleanName = c.partyName.trim();
          if (cleanName.isNotEmpty && !seenNames.contains(cleanName.toUpperCase())) {
            seenNames.add(cleanName.toUpperCase());
            final partyId = c.partyId.isNotEmpty ? c.partyId : 'party_${_uuid.v4()}';
            parsedParties.add(Party(
              id: partyId,
              name: cleanName,
              createdAt: DateTime.now(),
            ));
          }
        }
      }

      final parsedEntries = <IncomeExpenseEntry>[];
      for (var item in rawEntries) {
        if (item is Map) {
          try {
            parsedEntries.add(IncomeExpenseEntry.fromJson(Map<String, dynamic>.from(item)));
          } catch (e) {
            debugPrint('Backup skipped invalid IncomeExpenseEntry: $e');
          }
        }
      }

      final parsedCategoryItems = <LedgerCategoryItem>[];
      for (var item in rawCategoryItems) {
        if (item is Map) {
          try {
            parsedCategoryItems.add(LedgerCategoryItem.fromJson(Map<String, dynamic>.from(item)));
          } catch (e) {
            debugPrint('Backup skipped invalid LedgerCategoryItem: $e');
          }
        }
      }

      final parsedBanks = <BankAccount>[];
      final parsedDescs = <String>[];
      final parsedSizes = <String>[];
      final parsedCashBook = <CashBookEntry>[];
      double? parsedCashLimit;

      if (decoded is Map) {
        final rawBanks = decoded['bankAccounts'];
        if (rawBanks is List) {
          for (final item in rawBanks) {
            if (item is Map) {
              try {
                final b = BankAccount.fromJson(Map<String, dynamic>.from(item));
                if (b.bankName.trim().isNotEmpty) parsedBanks.add(b);
              } catch (e) {
                debugPrint('Backup skipped invalid BankAccount: $e');
              }
            }
          }
        }
        final rawDescs = decoded['challanDescriptions'];
        if (rawDescs is List) {
          for (final d in rawDescs) {
            final s = d.toString().trim();
            if (s.isNotEmpty) parsedDescs.add(s);
          }
        }
        final rawSizes = decoded['challanSizes'];
        if (rawSizes is List) {
          for (final sz in rawSizes) {
            final s = sz.toString().trim();
            if (s.isNotEmpty) parsedSizes.add(s);
          }
        }
        final rawCash = decoded['cashBookEntries'];
        if (rawCash is List) {
          for (final item in rawCash) {
            if (item is Map) {
              try {
                parsedCashBook.add(CashBookEntry.fromJson(Map<String, dynamic>.from(item)));
              } catch (e) {
                debugPrint('Backup skipped invalid CashBookEntry: $e');
              }
            }
          }
        }
        if (decoded['cashBookAlertLimit'] is num) {
          parsedCashLimit = (decoded['cashBookAlertLimit'] as num).toDouble();
        }
      }

      if (parsedChallans.isEmpty &&
          parsedParties.isEmpty &&
          parsedEntries.isEmpty &&
          parsedCategoryItems.isEmpty &&
          parsedBanks.isEmpty &&
          parsedCashBook.isEmpty &&
          brandingMap == null) {
        return BackupAnalysisResult(
          isValid: false,
          errorMessage: 'No challan records or parties could be identified in the provided file.',
        );
      }

      return BackupAnalysisResult(
        isValid: true,
        challans: parsedChallans,
        parties: parsedParties,
        incomeExpenseEntries: parsedEntries,
        ledgerCategoryItems: parsedCategoryItems,
        bankAccounts: parsedBanks,
        challanDescriptions: parsedDescs,
        challanSizes: parsedSizes,
        cashBookEntries: parsedCashBook,
        cashBookAlertLimit: parsedCashLimit,
        branding: brandingMap,
        isPartialOrLegacy: isPartial,
        totalChallans: parsedChallans.length,
        totalParties: parsedParties.length,
      );
    } catch (e) {
      return BackupAnalysisResult(
        isValid: false,
        errorMessage: 'JSON parse error: $e',
      );
    }
  }

  Future<BackupImportSummary> importBackupWithStrategy({
    required String jsonString,
    required BackupImportMode mode,
    bool importBranding = true,
    String performedBy = 'OM MAVTAR',
  }) async {
    final analysis = analyzeBackupJson(jsonString);
    if (!analysis.isValid) {
      return BackupImportSummary(
        success: false,
        mode: mode,
        message: analysis.errorMessage ?? 'Invalid backup JSON data.',
      );
    }

    if (mode == BackupImportMode.replace) {
      // 1. CLEAN REPLACE (Overwrites database with backup data)
      final newParties = List<Party>.from(analysis.parties);
      final newChallans = <ChallanEntry>[];

      final partyMap = {for (var p in newParties) p.name.trim().toUpperCase(): p};
      for (var c in analysis.challans) {
        var resolvedPartyId = c.partyId;
        if (resolvedPartyId.isEmpty || !newParties.any((p) => p.id == resolvedPartyId)) {
          final existingP = partyMap[c.partyName.trim().toUpperCase()];
          if (existingP != null) {
            resolvedPartyId = existingP.id;
          } else if (c.partyName.trim().isNotEmpty) {
            final np = Party(
              id: 'party_${_uuid.v4()}',
              name: c.partyName.trim(),
              createdAt: DateTime.now(),
            );
            newParties.add(np);
            partyMap[np.name.trim().toUpperCase()] = np;
            resolvedPartyId = np.id;
          }
        }
        newChallans.add(c.copyWith(partyId: resolvedPartyId));
      }

      // Sort DESCENDING by date (newest/current date first)
      newChallans.sort((a, b) => b.date.compareTo(a.date));

      _parties = newParties;
      _challans = newChallans;
      _sortAscending = false;

      await _storage.saveParties(_parties);
      await _storage.saveChallans(_challans);
      _incomeExpenseEntries = List.from(analysis.incomeExpenseEntries);
      await _storage.saveIncomeExpenseEntries(_incomeExpenseEntries);

      if (analysis.ledgerCategoryItems.isNotEmpty) {
        _ledgerCategoryItems = List.from(analysis.ledgerCategoryItems);
        await _storage.saveLedgerCategoryItems(_ledgerCategoryItems);
      } else if (_ledgerCategoryItems.isEmpty) {
        _ledgerCategoryItems = LedgerCategoryItem.defaultItems();
        await _storage.saveLedgerCategoryItems(_ledgerCategoryItems);
      }

      if (analysis.bankAccounts.isNotEmpty) {
        _bankAccounts = List.from(analysis.bankAccounts);
        await _storage.saveBankAccounts(_bankAccounts);
      }
      if (analysis.challanDescriptions.isNotEmpty) {
        _challanDescriptions = List.from(analysis.challanDescriptions);
        await _storage.saveChallanDescriptions(_challanDescriptions);
      }
      if (analysis.challanSizes.isNotEmpty) {
        const legacySizes = ['S', 'M', 'L', 'XL', 'XXL', '3XL', 'FREE SIZE', '3.5', '4.0'];
        final isUntouchedLegacy = analysis.challanSizes.length == legacySizes.length &&
            List.generate(legacySizes.length, (i) => analysis.challanSizes[i] == legacySizes[i])
                .every((m) => m);
        _challanSizes = isUntouchedLegacy
            ? List<String>.from(StorageService.defaultChallanSizes)
            : List.from(analysis.challanSizes);
        await _storage.saveChallanSizes(_challanSizes);
      }
      // Auto-seed bankAccounts from legacy Cheque entries if backup predates Banks feature
      if (analysis.bankAccounts.isEmpty && _challans.isNotEmpty) {
        final existingNames = _bankAccounts.map((b) => b.bankName.toLowerCase()).toSet();
        bool addedAny = false;
        for (final c in _challans) {
          final bName = c.chequeDetails?.bankName.trim() ?? '';
          if (bName.isNotEmpty && !existingNames.contains(bName.toLowerCase())) {
            existingNames.add(bName.toLowerCase());
            _bankAccounts.add(BankAccount(
              id: 'bank_${_uuid.v4()}',
              bankName: bName,
              accountName: '',
              accountNumber: '',
              createdAt: c.createdAt,
            ));
            addedAny = true;
          }
        }
        if (addedAny) await _storage.saveBankAccounts(_bankAccounts);
      }
      if (analysis.cashBookEntries.isNotEmpty) {
        _cashBookEntries = List.from(analysis.cashBookEntries);
        _cashBookEntries.sort((a, b) => b.date.compareTo(a.date));
        await _storage.saveCashBookEntries(_cashBookEntries);
      }
      if (analysis.cashBookAlertLimit != null) {
        _cashBookAlertLimit = analysis.cashBookAlertLimit!;
        await _storage.setCashBookAlertLimit(_cashBookAlertLimit);
      }
      if (_challans.isNotEmpty) {
        final latest = _challans.reduce(
          (a, b) => a.createdAt.isAfter(b.createdAt) ? a : b,
        );
        _lastUsedChallanDate = latest.date;
        _lastAddedChallanNo = latest.challanNo;
        await _storage.saveLastUsedChallanDate(latest.date);
      }

      if (importBranding && analysis.branding != null) {
        await _applyBranding(analysis.branding!);
      }

      await addAuditLog(AuditLogEntry(
        id: _uuid.v4(),
        timestamp: DateTime.now(),
        action: AuditAction.settingsChange,
        entityType: AuditEntityType.settings,
        entityId: 'backup_restore_replace',
        entityTitle: 'Backup Restored (Clean Replace)',
        performedBy: performedBy,
        userRole: 'MASTER',
        description: 'Clean overwrite with backup: ${_challans.length} challans, ${_parties.length} parties loaded.',
      ));

      notifyListeners();

      return BackupImportSummary(
        success: true,
        mode: mode,
        challansAdded: _challans.length,
        partiesAdded: _parties.length,
        totalActiveChallans: _challans.length,
        totalActiveParties: _parties.length,
        message: 'Database replaced successfully with ${_challans.length} challans and ${_parties.length} parties.',
      );
    } else {
      // 2. COMBINE & MERGE WITH DEDUPLICATION AND COLLISION RESOLUTION
      int challansAdded = 0;
      int challansDuplicateSkipped = 0;
      int partiesAdded = 0;
      int partiesDuplicateSkipped = 0;

      final existingPartyById = {for (var p in _parties) p.id: p};
      final existingPartyByName = {for (var p in _parties) p.name.trim().toUpperCase(): p};
      final Map<String, String> partyIdRemap = {};

      for (var party in analysis.parties) {
        if (existingPartyById.containsKey(party.id)) {
          final existing = existingPartyById[party.id]!;
          if (isSamePartyContent(existing, party)) {
            partyIdRemap[party.id] = existing.id;
            partiesDuplicateSkipped++;
          } else {
            // ID matches but data is different -> Assign new primary ID to preserve both
            final newId = 'party_${_uuid.v4()}';
            final newParty = party.copyWith(id: newId);
            _parties.add(newParty);
            partyIdRemap[party.id] = newId;
            existingPartyById[newId] = newParty;
            existingPartyByName[newParty.name.trim().toUpperCase()] = newParty;
            partiesAdded++;
          }
        } else if (existingPartyByName.containsKey(party.name.trim().toUpperCase())) {
          final existing = existingPartyByName[party.name.trim().toUpperCase()]!;
          if (isSamePartyContent(existing, party)) {
            partyIdRemap[party.id] = existing.id;
            partiesDuplicateSkipped++;
          } else {
            final newId = 'party_${_uuid.v4()}';
            final newParty = party.copyWith(id: newId);
            _parties.add(newParty);
            partyIdRemap[party.id] = newId;
            existingPartyById[newId] = newParty;
            partiesAdded++;
          }
        } else {
          _parties.add(party);
          partyIdRemap[party.id] = party.id;
          existingPartyById[party.id] = party;
          existingPartyByName[party.name.trim().toUpperCase()] = party;
          partiesAdded++;
        }
      }

      // Merge Challans
      final existingChallanById = {for (var c in _challans) c.id: c};

      for (var c in analysis.challans) {
        var resolvedPartyId = partyIdRemap[c.partyId] ?? c.partyId;
        if (resolvedPartyId.isEmpty || !_parties.any((p) => p.id == resolvedPartyId)) {
          Party? p;
          final cleanPartyName = c.partyName.trim().toUpperCase();
          for (var item in _parties) {
            if (item.name.trim().toUpperCase() == cleanPartyName) {
              p = item;
              break;
            }
          }
          if (p != null) {
            resolvedPartyId = p.id;
          } else if (c.partyName.trim().isNotEmpty) {
            final newP = Party(
              id: 'party_${_uuid.v4()}',
              name: c.partyName.trim(),
              createdAt: DateTime.now(),
            );
            _parties.add(newP);
            resolvedPartyId = newP.id;
            partiesAdded++;
          }
        }
        c = c.copyWith(partyId: resolvedPartyId);

        // Deduplication & Collision checks
        if (existingChallanById.containsKey(c.id)) {
          final existing = existingChallanById[c.id]!;
          if (isSameChallanContent(existing, c)) {
            // Same ID and same data -> Duplicate! Do NOT duplicate!
            challansDuplicateSkipped++;
          } else {
            // Same ID but different data -> Generate NEW primary ID so old data is NOT removed!
            final newId = _uuid.v4();
            final newChallan = c.copyWith(id: newId);
            _challans.add(newChallan);
            existingChallanById[newId] = newChallan;
            challansAdded++;
          }
        } else {
          // Check if any existing challan already has the exact same content
          final duplicateExists = _challans.any((existing) => isSameChallanContent(existing, c));
          if (duplicateExists) {
            challansDuplicateSkipped++;
          } else {
            _challans.add(c);
            existingChallanById[c.id] = c;
            challansAdded++;
          }
        }
      }

      // Sort DESCENDING by date (newest/current date first)
      _challans.sort((a, b) => b.date.compareTo(a.date));
      _sortAscending = false;

      await _storage.saveParties(_parties);
      await _storage.saveChallans(_challans);
      // Merge income/expense entries without duplicates
      for (var entry in analysis.incomeExpenseEntries) {
        if (!_incomeExpenseEntries.any((e) => e.id == entry.id)) {
          _incomeExpenseEntries.add(entry);
        }
      }
      await _storage.saveIncomeExpenseEntries(_incomeExpenseEntries);

      if (analysis.ledgerCategoryItems.isNotEmpty) {
        for (var item in analysis.ledgerCategoryItems) {
          if (!_ledgerCategoryItems.any((i) =>
              i.id == item.id ||
              (i.name.trim().toLowerCase() == item.name.trim().toLowerCase() && i.type == item.type))) {
            _ledgerCategoryItems.add(item);
          }
        }
        await _storage.saveLedgerCategoryItems(_ledgerCategoryItems);
      } else if (_ledgerCategoryItems.isEmpty) {
        _ledgerCategoryItems = LedgerCategoryItem.defaultItems();
        await _storage.saveLedgerCategoryItems(_ledgerCategoryItems);
      }

      if (analysis.bankAccounts.isNotEmpty) {
        for (final bank in analysis.bankAccounts) {
          final exists = _bankAccounts.any(
            (b) =>
                b.id == bank.id ||
                (b.bankName.trim().toLowerCase() == bank.bankName.trim().toLowerCase() &&
                    b.accountNumber.trim().toUpperCase() == bank.accountNumber.trim().toUpperCase()),
          );
          if (!exists) _bankAccounts.add(bank);
        }
        await _storage.saveBankAccounts(_bankAccounts);
      }
      if (analysis.challanDescriptions.isNotEmpty) {
        for (final d in analysis.challanDescriptions) {
          if (!_challanDescriptions.any((x) => x.toLowerCase() == d.toLowerCase())) {
            _challanDescriptions.add(d);
          }
        }
        await _storage.saveChallanDescriptions(_challanDescriptions);
      }
      if (analysis.challanSizes.isNotEmpty) {
        const legacySizes = ['S', 'M', 'L', 'XL', 'XXL', '3XL', 'FREE SIZE', '3.5', '4.0'];
        final isUntouchedLegacy = analysis.challanSizes.length == legacySizes.length &&
            List.generate(legacySizes.length, (i) => analysis.challanSizes[i] == legacySizes[i])
                .every((m) => m);
        if (!isUntouchedLegacy) {
          for (final s in analysis.challanSizes) {
            if (!_challanSizes.any((x) => x.toLowerCase() == s.toLowerCase())) {
              _challanSizes.add(s);
            }
          }
          await _storage.saveChallanSizes(_challanSizes);
        }
      }
      if (analysis.cashBookEntries.isNotEmpty) {
        for (final entry in analysis.cashBookEntries) {
          if (!_cashBookEntries.any((e) => e.id == entry.id)) {
            _cashBookEntries.add(entry);
          }
        }
        _cashBookEntries.sort((a, b) => b.date.compareTo(a.date));
        await _storage.saveCashBookEntries(_cashBookEntries);
      }

      if (importBranding && analysis.branding != null) {
        await _applyBranding(analysis.branding!);
      }

      await addAuditLog(AuditLogEntry(
        id: _uuid.v4(),
        timestamp: DateTime.now(),
        action: AuditAction.settingsChange,
        entityType: AuditEntityType.settings,
        entityId: 'backup_restore_merge',
        entityTitle: 'Backup Merged (Combine)',
        performedBy: performedBy,
        userRole: 'MASTER',
        description: 'Merged backup: $challansAdded challans added, $challansDuplicateSkipped duplicates skipped. Total active: ${_challans.length}.',
      ));

      notifyListeners();

      return BackupImportSummary(
        success: true,
        mode: mode,
        challansAdded: challansAdded,
        challansDuplicateSkipped: challansDuplicateSkipped,
        partiesAdded: partiesAdded,
        partiesDuplicateSkipped: partiesDuplicateSkipped,
        totalActiveChallans: _challans.length,
        totalActiveParties: _parties.length,
        message: 'Merge complete: $challansAdded new challans added, $challansDuplicateSkipped duplicates skipped.',
      );
    }
  }

  Future<void> _applyBranding(Map<String, dynamic> b) async {
    if (b['companyName'] is String) {
      _companyName = b['companyName'] as String;
      await _storage.setCompanyName(_companyName);
    }
    if (b['companyTagline'] is String) {
      _companyTagline = b['companyTagline'] as String;
      await _storage.setCompanyTagline(_companyTagline);
    }
    if (b['companyAddress'] is String) {
      _companyAddress = b['companyAddress'] as String;
      await _storage.setCompanyAddress(_companyAddress);
    }
    if (b['companyGstin'] is String) {
      _companyGstin = b['companyGstin'] as String;
      await _storage.setCompanyGstin(_companyGstin);
    }
    if (b['companyPhone'] is String) {
      _companyPhone = b['companyPhone'] as String;
      await _storage.setCompanyPhone(_companyPhone);
    }
    if (b['companyEmail'] is String) {
      _companyEmail = b['companyEmail'] as String;
      await _storage.setCompanyEmail(_companyEmail);
    }
    if (b['bankName'] is String) {
      _bankName = b['bankName'] as String;
      await _storage.setBankName(_bankName);
    }
    if (b['bankAccountNo'] is String) {
      _bankAccountNo = b['bankAccountNo'] as String;
      await _storage.setBankAccountNo(_bankAccountNo);
    }
    if (b['bankIfsc'] is String) {
      _bankIfsc = b['bankIfsc'] as String;
      await _storage.setBankIfsc(_bankIfsc);
    }
    if (b['bankBranch'] is String) {
      _bankBranch = b['bankBranch'] as String;
      await _storage.setBankBranch(_bankBranch);
    }
    if (b['adminName'] is String) {
      _adminName = b['adminName'] as String;
      await _storage.setAdminName(_adminName);
    }
    if (b['adminRole'] is String) {
      _adminRole = b['adminRole'] as String;
      await _storage.setAdminRole(_adminRole);
    }
    if (b['appLogoBase64'] is String) {
      _appLogoBase64 = b['appLogoBase64'] as String;
      await _storage.setAppLogoBase64(_appLogoBase64);
    }
    if (b['selectedLogoPreset'] is String) {
      _selectedLogoPreset = b['selectedLogoPreset'] as String;
      await _storage.setSelectedLogoPreset(_selectedLogoPreset);
    }
    if (b['profileLogoBase64'] is String) {
      _profileLogoBase64 = b['profileLogoBase64'] as String;
      await _storage.setProfileLogoBase64(_profileLogoBase64);
    }
    if (b['pdfBillTitle'] is String) {
      _pdfBillTitle = b['pdfBillTitle'] as String;
      await _storage.setPdfBillTitle(_pdfBillTitle);
    }
    if (b['pdfPageFormat'] is String) {
      _pdfPageFormat = b['pdfPageFormat'] as String;
      await _storage.setPdfPageFormat(_pdfPageFormat);
    }
    if (b['pdfShowLogo'] is bool) {
      _pdfShowLogo = b['pdfShowLogo'] as bool;
      await _storage.setPdfShowLogo(_pdfShowLogo);
    }
    if (b['pdfShowBankDetails'] is bool) {
      _pdfShowBankDetails = b['pdfShowBankDetails'] as bool;
      await _storage.setPdfShowBankDetails(_pdfShowBankDetails);
    }
    if (b['pdfShowQrCode'] is bool) {
      _pdfShowQrCode = b['pdfShowQrCode'] as bool;
      await _storage.setPdfShowQrCode(_pdfShowQrCode);
    }
    if (b['pdfShowTerms'] is bool) {
      _pdfShowTerms = b['pdfShowTerms'] as bool;
      await _storage.setPdfShowTerms(_pdfShowTerms);
    }
    if (b['pdfTermsText'] is String) {
      _pdfTermsText = b['pdfTermsText'] as String;
      await _storage.setPdfTermsText(_pdfTermsText);
    }
    if (b['autoSyncCashToCashbook'] is bool) {
      _autoSyncCashToCashbook = b['autoSyncCashToCashbook'] as bool;
      await _storage.setAutoSyncCashToCashbook(_autoSyncCashToCashbook);
    }
    if (b['textCasingStyle'] is String) {
      final savedCasing = b['textCasingStyle'] as String;
      _textCasingStyle = TextCasingStyle.values.firstWhere(
        (e) => e.name == savedCasing,
        orElse: () => TextCasingStyle.uppercase,
      );
      await _storage.setTextCasingStyle(savedCasing);
    }
    if (b['ledgerViewMode'] is String) {
      final savedMode = b['ledgerViewMode'] as String;
      _viewMode = LedgerViewMode.values.firstWhere(
        (e) => e.name == savedMode,
        orElse: () => LedgerViewMode.table,
      );
      await _storage.setLedgerViewMode(savedMode);
    }
    if (b['partyViewMode'] is String) {
      final savedMode = b['partyViewMode'] as String;
      _partyViewMode = LedgerViewMode.values.firstWhere(
        (e) => e.name == savedMode,
        orElse: () => LedgerViewMode.table,
      );
      await _storage.setPartyViewMode(savedMode);
    }
  }

  Future<bool> importBackup(String jsonString) async {
    final summary = await importBackupWithStrategy(
      jsonString: jsonString,
      mode: BackupImportMode.replace,
    );
    return summary.success;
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
