import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import '../models/audit_log_entry.dart';
import '../models/bank_account.dart';
import '../models/firm_account.dart';
import '../models/cash_book_entry.dart';
import '../models/challan_entry.dart';
import '../models/income_expense_entry.dart';
import '../models/ledger_category_item.dart';
import '../models/party.dart';
import '../models/payment_receive_entry.dart';
import '../services/app_icon_service.dart';
import '../services/storage_service.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
part 'challan_provider_crud_part.dart';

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
  bool _autoSyncCashToCashbook = false;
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
  List<String> _cashBookSections = [CashBookEntry.defaultSection];
  List<DeletedCashBookSection> _deletedCashBookSections = [];
  List<PaymentReceiveEntry> _paymentReceiveEntries = [];
  List<FirmAccount> _firms = FirmAccount.defaultFirms();
  double _cashBookAlertLimit = 0.0;
  ({
    String label,
    List<FirmAccount> firms,
    List<BankAccount> banks,
    List<PaymentReceiveEntry> paymentReceives,
    List<ChallanEntry> challans,
  })? _lastMergeUndoSnapshot;

  bool get canUndoMerge => _lastMergeUndoSnapshot != null;
  String? get lastMergeUndoLabel => _lastMergeUndoSnapshot?.label;

  List<DeletedCashBookSection> get deletedCashBookSections =>
      List.unmodifiable(_deletedCashBookSections);
  List<PaymentReceiveEntry> get paymentReceiveEntries =>
      List.unmodifiable(_paymentReceiveEntries);

  ChallanProvider(this._storage);

  List<Party>? _cachedActiveParties;
  List<ChallanEntry>? _cachedActiveChallans;
  List<ChallanEntry>? _cachedFilteredChallans;
  String? _cachedFilterDayKey;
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

  Future<void> setSelectedLogoPreset(
    String assetPath, {
    bool restartApp = false,
  }) async {
    _selectedLogoPreset = assetPath;
    _appLogoBase64 = '';
    await _storage.setSelectedLogoPreset(assetPath);
    await _storage.setAppLogoBase64('');
    notifyListeners();
    await AppIconService.applyAppIconPreset(
      assetPath,
      restartApp: restartApp,
    );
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
    bool challansRecalculated = false;
    for (int i = 0; i < _challans.length; i++) {
      final c = _challans[i];
      if (c.discountAmount > 0 || c.discountPercent > 0 || c.gstAmount > 0) {
        final itemsSum = c.items.fold<double>(0.0, (s, item) => s + item.amount);
        final baseAmt = itemsSum > 0
            ? itemsSum
            : (c.challanAmount > 0 ? c.challanAmount : c.finalAmount);
        final wasFullyPaid = c.isFullyPaid;
        _challans[i] = c.copyWith(
          challanAmount: baseAmt,
          discountAmount: 0.0,
          discountPercent: 0.0,
          gstAmount: 0.0,
          finalAmount: baseAmt,
          paidAmount: wasFullyPaid
              ? baseAmt
              : c.paidAmount.clamp(0.0, baseAmt),
        );
        challansRecalculated = true;
      }
    }
    if (challansRecalculated) {
      await _storage.saveChallans(_challans);
    }
    _challans.sort((a, b) => b.date.compareTo(a.date));
    _auditLogs = loaded[2] as List<AuditLogEntry>;
    _incomeExpenseEntries = loaded[3] as List<IncomeExpenseEntry>;
    _ledgerCategoryItems = loaded[4] as List<LedgerCategoryItem>;
    _challanDescriptions = loaded[5] as List<String>;
    _challanSizes = loaded[6] as List<String>;
    _bankAccounts = loaded[7] as List<BankAccount>;
    _lastUsedChallanDate = _storage.loadLastUsedChallanDate();
    _cashBookEntries = loaded[8] as List<CashBookEntry>;
    bool cashBookCleaned = false;
    if (!_autoSyncCashToCashbook) {
      final beforeCount = _cashBookEntries.length;
      _cashBookEntries.removeWhere(isAutoSyncedChallanCashEntry);
      if (_cashBookEntries.length != beforeCount) {
        cashBookCleaned = true;
      }
    }
    final dedupedCashBook = <CashBookEntry>[];
    for (final e in _cashBookEntries) {
      final dup = dedupedCashBook.any(
        (x) => x.id == e.id || isSameCashBookContent(x, e),
      );
      if (!dup) {
        dedupedCashBook.add(e);
      } else {
        cashBookCleaned = true;
      }
    }
    _cashBookEntries = dedupedCashBook;
    _cashBookEntries.sort((a, b) => b.date.compareTo(a.date));
    if (cashBookCleaned) {
      await _storage.saveCashBookEntries(_cashBookEntries);
    }
    _cashBookSections = _storage.loadCashBookSections();
    _deletedCashBookSections = _storage
        .loadDeletedCashBookSectionsRaw()
        .map(DeletedCashBookSection.fromJson)
        .toList();
    bool cashSecUpdated = false;
    for (final e in _cashBookEntries) {
      if (!_cashBookSections.any((s) => s.toLowerCase() == e.effectiveSection.toLowerCase())) {
        _cashBookSections.add(e.effectiveSection);
        cashSecUpdated = true;
      }
    }
    if (cashSecUpdated) {
      await _storage.saveCashBookSections(_cashBookSections);
    }
    _cashBookAlertLimit = _storage.cashBookAlertLimit;
    _paymentReceiveEntries = (await _storage.loadPaymentReceiveEntries())
      ..sort((a, b) => b.aavelDate.compareTo(a.aavelDate));
    _firms = _storage.loadFirms();
    _lastMergeUndoSnapshot = _storage.loadLastMergeUndoSnapshot();

    if (!_storage.isCleanDataMigrated) {
      await _cleanAndSeedRealParties();
      await _storage.markCleanDataMigrated();
      await _storage.markFirstRunComplete();
    } else if (_storage.isFirstRun && _parties.isEmpty) {
      await _seedRealParties();
      await _storage.markFirstRunComplete();
    }

    await cleanupAndUpgradeDatabase();

    _isLoading = false;
    notifyListeners();

    if (!Platform.environment.containsKey('FLUTTER_TEST')) {
      AppIconService.applyAppIconPreset(_selectedLogoPreset);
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

  static bool isSameChallanIdentity(ChallanEntry a, ChallanEntry b) {
    final noA = a.challanNo.trim().toUpperCase();
    final noB = b.challanNo.trim().toUpperCase();
    if (noA.isEmpty || noB.isEmpty) {
      return a.date.year == b.date.year &&
          a.date.month == b.date.month &&
          a.date.day == b.date.day &&
          a.partyName.trim().toUpperCase() == b.partyName.trim().toUpperCase() &&
          (a.finalAmount - b.finalAmount).abs() < 0.01;
    }
    return a.date.year == b.date.year &&
        a.date.month == b.date.month &&
        a.date.day == b.date.day &&
        a.partyName.trim().toUpperCase() == b.partyName.trim().toUpperCase() &&
        noA == noB;
  }

  List<ChallanEntry> findChallanDateAmountMatches(
    DateTime date,
    double amount, {
    String? excludeId,
  }) {
    if (amount <= 0) return const [];
    return _challans.where((c) {
      if (c.isDeleted) return false;
      if (excludeId != null && c.id == excludeId) return false;
      return c.date.year == date.year &&
          c.date.month == date.month &&
          c.date.day == date.day &&
          (c.finalAmount - amount).abs() < 0.01;
    }).toList();
  }

  List<CashBookEntry> findCashBookDateAmountMatches(
    DateTime date,
    double amount, {
    String? excludeId,
  }) {
    if (amount <= 0) return const [];
    return _cashBookEntries.where((e) {
      if (excludeId != null && e.id == excludeId) return false;
      return e.date.year == date.year &&
          e.date.month == date.month &&
          e.date.day == date.day &&
          (e.amount - amount).abs() < 0.01;
    }).toList();
  }

  List<IncomeExpenseEntry> findIncomeExpenseDateAmountMatches(
    DateTime date,
    double amount, {
    String? excludeId,
  }) {
    if (amount <= 0) return const [];
    return _incomeExpenseEntries.where((e) {
      if (excludeId != null && e.id == excludeId) return false;
      return e.date.year == date.year &&
          e.date.month == date.month &&
          e.date.day == date.day &&
          (e.amount - amount).abs() < 0.01;
    }).toList();
  }

  static bool isSamePaymentReceiveContent(
    PaymentReceiveEntry a,
    PaymentReceiveEntry b,
  ) {
    return a.paymentMode == b.paymentMode &&
        a.aavelDate.year == b.aavelDate.year &&
        a.aavelDate.month == b.aavelDate.month &&
        a.aavelDate.day == b.aavelDate.day &&
        _normText(a.partyName) == _normText(b.partyName) &&
        _normText(a.gstBillNo) == _normText(b.gstBillNo) &&
        _normText(a.aavelChqNo) == _normText(b.aavelChqNo) &&
        (a.billAmount - b.billAmount).abs() < 0.01;
  }

  List<PaymentReceiveEntry> findPaymentReceiveDateAmountMatches(
    DateTime date,
    double amount, {
    String? excludeId,
  }) {
    if (amount <= 0) return const [];
    return _paymentReceiveEntries.where((e) {
      if (excludeId != null && e.id == excludeId) return false;
      return e.aavelDate.year == date.year &&
          e.aavelDate.month == date.month &&
          e.aavelDate.day == date.day &&
          ((e.billAmount - amount).abs() < 0.01 ||
              (e.gstTotalAmount - amount).abs() < 0.01);
    }).toList();
  }

  static bool isAutoSyncedChallanCashEntry(CashBookEntry e) {
    return e.id.startsWith('challan_cash_') ||
        e.id.startsWith('cb_challan_') ||
        e.notes.trim().toLowerCase() == 'auto-synced from cash challan';
  }

  static String _normText(String s) =>
      s.replaceAll(RegExp(r'\s+'), ' ').trim().toLowerCase();

  static bool isSameCashBookContent(CashBookEntry a, CashBookEntry b) {
    final sameCore = a.type == b.type &&
        a.date.year == b.date.year &&
        a.date.month == b.date.month &&
        a.date.day == b.date.day &&
        (a.amount - b.amount).abs() < 0.01 &&
        a.effectiveSection.toLowerCase() == b.effectiveSection.toLowerCase();
    if (!sameCore) return false;
    if (_normText(a.description) == _normText(b.description)) return true;
    // Also treat demo_cb_* entries with same type + date + amount as duplicates of real entries
    if (a.id.startsWith('demo_cb_') != b.id.startsWith('demo_cb_')) {
      return true;
    }
    return false;
  }

  static bool isSameIncomeExpenseContent(
    IncomeExpenseEntry a,
    IncomeExpenseEntry b,
  ) {
    return a.type == b.type &&
        a.date.year == b.date.year &&
        a.date.month == b.date.month &&
        a.date.day == b.date.day &&
        _normText(a.particular) == _normText(b.particular) &&
        (a.amount - b.amount).abs() < 0.01;
  }

  static ChallanEntry _preferBetterChallan(ChallanEntry a, ChallanEntry b) {
    int score(ChallanEntry c) {
      var s = 0;
      if (!c.isDeleted) s += 100;
      if (c.finalAmount > 0) s += 20;
      if (c.gstAmount > 0 || c.gstBillNo.trim().isNotEmpty) s += 10;
      if (c.paidAmount > 0) s += 5;
      if (c.notes.trim().isNotEmpty) s += 3;
      if (c.items.isNotEmpty) s += 2;
      return s;
    }

    final sa = score(a);
    final sb = score(b);
    if (sb > sa) return b;
    if (sa > sb) return a;
    return b.createdAt.isAfter(a.createdAt) ? b : a;
  }

  /// Cleans up and upgrades existing local database records on startup or demand:
  /// deduplicates Parties (remapping Challan partyIds), Challans, P&L entries,
  /// Bank Accounts, and Cash Book entries without touching clean records.
  Future<
      ({
        int partiesRemoved,
        int challansRemoved,
        int incomeExpenseRemoved,
        int banksRemoved,
        int cashBookRemoved,
      })> cleanupAndUpgradeDatabase() async {
    int partiesRemoved = 0;
    int challansRemoved = 0;
    int incomeExpenseRemoved = 0;
    int banksRemoved = 0;
    int cashBookRemoved = 0;

    // 1. Deduplicate Parties by ID & normalized name
    final dedupParties = <Party>[];
    final partyIdRemap = <String, String>{};
    bool partiesChanged = false;
    for (final p in _parties) {
      final normName = p.name.trim().toUpperCase();
      final idx = dedupParties.indexWhere(
        (x) => x.id == p.id || x.name.trim().toUpperCase() == normName,
      );
      if (idx == -1) {
        dedupParties.add(p);
        partyIdRemap[p.id] = p.id;
      } else {
        final kept = dedupParties[idx];
        partyIdRemap[p.id] = kept.id;
        if ((kept.phone.isEmpty && p.phone.isNotEmpty) ||
            (kept.address.isEmpty && p.address.isNotEmpty) ||
            (kept.gstNumber.isEmpty && p.gstNumber.isNotEmpty)) {
          dedupParties[idx] = kept.copyWith(
            phone: kept.phone.isEmpty ? p.phone : kept.phone,
            address: kept.address.isEmpty ? p.address : kept.address,
            gstNumber: kept.gstNumber.isEmpty ? p.gstNumber : kept.gstNumber,
          );
        }
        partiesRemoved++;
        partiesChanged = true;
      }
    }
    if (partiesChanged) {
      _parties = dedupParties;
      await _storage.saveParties(_parties);
    }

    // 2. Deduplicate Challans & remap partyIds
    final dedupChallans = <ChallanEntry>[];
    bool challansChanged = false;
    for (final rawC in _challans) {
      final mappedPid = partyIdRemap[rawC.partyId] ?? rawC.partyId;
      final c =
          mappedPid != rawC.partyId ? rawC.copyWith(partyId: mappedPid) : rawC;
      if (mappedPid != rawC.partyId) challansChanged = true;

      final idx = dedupChallans.indexWhere(
        (x) =>
            x.id == c.id ||
            isSameChallanContent(x, c) ||
            isSameChallanIdentity(x, c),
      );
      if (idx == -1) {
        dedupChallans.add(c);
      } else {
        dedupChallans[idx] = _preferBetterChallan(dedupChallans[idx], c);
        challansRemoved++;
        challansChanged = true;
      }
    }
    if (challansChanged) {
      dedupChallans.sort((a, b) => b.date.compareTo(a.date));
      _challans = dedupChallans;
      await _storage.saveChallans(_challans);
    }

    // 3. Deduplicate Income / Expense entries
    final dedupIe = <IncomeExpenseEntry>[];
    bool ieChanged = false;
    for (final e in _incomeExpenseEntries) {
      final dup = dedupIe.any(
        (x) => x.id == e.id || isSameIncomeExpenseContent(x, e),
      );
      if (!dup) {
        dedupIe.add(e);
      } else {
        incomeExpenseRemoved++;
        ieChanged = true;
      }
    }
    if (ieChanged) {
      _incomeExpenseEntries = dedupIe;
      await _storage.saveIncomeExpenseEntries(_incomeExpenseEntries);
    }

    // 4. Deduplicate Bank Accounts
    final dedupBanks = <BankAccount>[];
    bool banksChanged = false;
    for (final b in _bankAccounts) {
      final dup = dedupBanks.any(
        (x) =>
            x.id == b.id ||
            (x.bankName.trim().toLowerCase() ==
                    b.bankName.trim().toLowerCase() &&
                x.accountNumber.trim().toUpperCase() ==
                    b.accountNumber.trim().toUpperCase()),
      );
      if (!dup) {
        dedupBanks.add(b);
      } else {
        banksRemoved++;
        banksChanged = true;
      }
    }
    if (banksChanged) {
      _bankAccounts = dedupBanks;
      await _storage.saveBankAccounts(_bankAccounts);
    }

    // 5. Deduplicate Cash Book entries & clean auto-synced challans
    final dedupCb = <CashBookEntry>[];
    bool cbChanged = false;
    for (final e in _cashBookEntries) {
      if (!_autoSyncCashToCashbook && isAutoSyncedChallanCashEntry(e)) {
        cashBookRemoved++;
        cbChanged = true;
        continue;
      }
      final dupIdx = dedupCb.indexWhere(
        (x) => x.id == e.id || isSameCashBookContent(x, e),
      );
      if (dupIdx == -1) {
        dedupCb.add(e);
      } else {
        // Prefer real entry over demo_cb_* entry
        if (dedupCb[dupIdx].id.startsWith('demo_cb_') &&
            !e.id.startsWith('demo_cb_')) {
          dedupCb[dupIdx] = e;
        }
        cashBookRemoved++;
        cbChanged = true;
      }
    }
    if (cbChanged) {
      dedupCb.sort((a, b) => b.date.compareTo(a.date));
      _cashBookEntries = dedupCb;
      await _storage.saveCashBookEntries(_cashBookEntries);
    }

    return (
      partiesRemoved: partiesRemoved,
      challansRemoved: challansRemoved,
      incomeExpenseRemoved: incomeExpenseRemoved,
      banksRemoved: banksRemoved,
      cashBookRemoved: cashBookRemoved,
    );
  }

}
