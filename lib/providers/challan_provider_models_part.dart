part of 'challan_provider.dart';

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
  final List<String> cashBookSections;
  final List<DeletedCashBookSection> deletedCashBookSections;
  final List<PaymentReceiveEntry> paymentReceiveEntries;
  final List<RepeatedDesign> repeatedDesigns;
  final List<FirmAccount> firms;
  final List<AuditLogEntry> auditLogs;
  final List<AppUser> users;
  final List<AppRole> customRoles;
  final Map<String, RolePermissions>? rolePermissions;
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
    this.cashBookSections = const [],
    this.deletedCashBookSections = const [],
    this.paymentReceiveEntries = const [],
    this.repeatedDesigns = const [],
    this.firms = const [],
    this.auditLogs = const [],
    this.users = const [],
    this.customRoles = const [],
    this.rolePermissions,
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

class CashBookSectionSummary {
  final String sectionName;
  final double totalIn;
  final double totalOut;
  final DateTime? firstInDate;
  final DateTime? lastOutDate;
  final CashBookEntry? lastInEntry;
  final CashBookEntry? lastOutEntry;
  final int entryCount;

  const CashBookSectionSummary({
    required this.sectionName,
    required this.totalIn,
    required this.totalOut,
    this.firstInDate,
    this.lastOutDate,
    this.lastInEntry,
    this.lastOutEntry,
    required this.entryCount,
  });

  double get balance => totalIn - totalOut;
}

class _MutableSectionAcc {
  final String name;
  double totalIn = 0.0;
  double totalOut = 0.0;
  DateTime? firstIn;
  DateTime? lastOut;
  CashBookEntry? lastInEntry;
  CashBookEntry? lastOutEntry;
  int count = 0;

  _MutableSectionAcc(this.name);
}

class DeletedCashBookSection {
  final String sectionName;
  final DateTime deletedAt;
  final List<CashBookEntry> entries;

  const DeletedCashBookSection({
    required this.sectionName,
    required this.deletedAt,
    required this.entries,
  });

  Map<String, dynamic> toJson() => {
        'sectionName': sectionName,
        'deletedAt': deletedAt.toIso8601String(),
        'entries': entries.map((e) => e.toJson()).toList(),
      };

  factory DeletedCashBookSection.fromJson(Map<String, dynamic> json) {
    final rawEntries = json['entries'] is List ? json['entries'] as List : [];
    return DeletedCashBookSection(
      sectionName: (json['sectionName'] as String? ?? CashBookEntry.defaultSection).trim(),
      deletedAt: DateTime.tryParse(json['deletedAt'] as String? ?? '') ?? DateTime.now(),
      entries: rawEntries
          .whereType<Map>()
          .map((e) => CashBookEntry.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
    );
  }
}

