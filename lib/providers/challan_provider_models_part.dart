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

