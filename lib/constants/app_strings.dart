/// Centralized UI Strings for OM Mavtar Group Khata Book.
/// Every screen, sidebar label, button, table header, filter chip, and dialog
/// reads strings from [AppStrings] for single-point control.
class AppStrings {
  AppStrings._();

  // Brand & Defaults
  static const String appTitle = 'OM Mavtar Group Khata Book';
  static const String loadingApp = 'Loading OM Mavtar Group Khata Book...';
  static const String defaultCompanyName = 'OM Mavtar Group';
  static const String defaultCompanyNameUpper = 'OM MAVTAR GROUP';
  static const String defaultTagline = 'Khata Book Desktop & Mobile System';
  static const String defaultAdminName = 'OM Mavtar Admin';
  static const String defaultMasterOperator = 'OM MAVTAR [MASTER]';

  // Sidebar Single-Word Navigation Labels
  static const String navChallans = 'Challans';
  static const String navParties = 'Parties';
  static const String navCategories = 'Categories';
  static const String navDescriptions = 'Descriptions';
  static const String navBanks = 'Banks';
  static const String navProfitLoss = 'P&L';
  static const String navReports = 'Reports';
  static const String navPdf = 'PDF';
  static const String navCashbook = 'Cashbook';
  static const String navPaymentReceive = 'Payments';
  static const String navTrash = 'Trash';
  static const String navSettings = 'Settings';
  static const String appVersion = 'v2.5.0';

  // Mobile Bottom Bar Labels
  static const String mobileTabChallans = 'Challans';
  static const String mobileTabParties = 'Parties';
  static const String mobileTabProfitLoss = 'P & L';
  static const String mobileTabReports = 'Reports';

  // Primary Action & Tooltips
  static const String newChallanEntry = 'New Challan Entry';
  static const String addEntry = 'Add Entry';
  static const String addChallanEntry = 'Add Challan Entry';
  static const String addNewParty = 'Add New Party';
  static const String addPreset = 'Add Preset';
  static const String addCashIn = 'Cash In';
  static const String addCashOut = 'Cash Out';
  static const String addExpense = 'Add Expense';
  static const String addIncome = 'Add Income';
  static const String collapseSidebar = 'Collapse Sidebar';
  static const String expandSidebar = 'Expand Sidebar';
  static const String customizeLogoTooltip = 'Click to customize Profile & Logo';
  static const String settingsAndProfile = 'Settings & Profile';
  static const String shortcutsTooltip = 'Keyboard Shortcuts (F1 / Ctrl+/)';

  // Screen Titles & Subtitles
  static const String challanLedgerTitle = 'Challan & Billing Ledger';
  static const String challanLedgerSubtitle = 'Track challans, GST billing & payments';
  static const String partiesDirectoryTitle = 'Parties Directory';
  static const String partiesDirectorySubtitle = 'Manage registered parties, contact & GST info';
  static const String partyLedgerPrefix = 'Party Ledger';
  static const String categoriesTitle = 'Expense & Income Categories';
  static const String categoriesSubtitle = 'Manage quick presets for expenses and incomes';
  static const String profitLossTitle = 'Net Profit & Loss Ledger';
  static const String profitLossSubtitle = 'Track business income, expenses, and net profit';
  static const String reportsTitle = 'Financial Reports';
  static const String reportsSubtitle = 'Visual performance summary & custom PDF / Excel generator';
  static const String cashBookTitle = 'Cash Book';
  static const String cashBookSubtitle = 'Side-by-side Cash In (Green) & Cash Out (Red) ledger';
  static const String recycleBinTitle = 'Recycle Bin';
  static const String recycleBinSubtitle = 'Recover or permanently purge items';
  static const String settingsTitle = 'Settings';
  static const String settingsSubtitle = 'Theme, company branding, preferences, backups & audit logs';
  static const String auditLogTitle = 'Audit Trail & History Log';
  static const String auditLogSubtitle =
      'Operator: OM MAVTAR [MASTER] • Showing commercial transactions & system activities';

  // Common Buttons & Actions
  static const String save = 'Save';
  static const String saveChanges = 'Save Changes';
  static const String saveAndAddNext = 'Save & Add Next';
  static const String cancel = 'Cancel';
  static const String close = 'Close';
  static const String ok = 'OK';
  static const String delete = 'Delete';
  static const String edit = 'Edit';
  static const String editEntry = 'Edit Entry';
  static const String restore = 'Restore';
  static const String apply = 'Apply';
  static const String applyFilter = 'Apply Filter';
  static const String resetFilters = 'Reset Filters';
  static const String resetAllFilters = 'Reset All Filters';
  static const String export = 'Export';
  static const String exportPdfExcel = 'Export PDF/Excel';
  static const String exportExcel = 'Export Excel (.xlsx)';
  static const String sharePdf = 'Share PDF';
  static const String printInvoice = 'Print Tax Invoice (A4/A5)';
  static const String viewFullDetails = 'View Full Details';
  static const String moveToBin = 'Move to Bin';
  static const String moveToRecycleBin = 'Move to Recycle Bin';
  static const String clearLogs = 'Clear Logs';
  static const String shortcutsTitle = 'Keyboard Shortcuts';
  static const String shortcutsSubtitle = 'Works on both Windows (Ctrl) & macOS (⌘)';
  static const String keyboardShortcutsBtn = 'Shortcuts';

  // View Modes
  static const String viewModeTable = 'Excel Table';
  static const String viewModeCompact = 'Compact';
  static const String viewModeCards = 'Cards';

  // Status & Period Filters
  static const String statusLabel = 'Status: ';
  static const String periodLabel = 'Period: ';
  static const String filterAll = 'All';
  static const String filterPaid = 'Paid';
  static const String filterUnpaidWarning = 'Unpaid Warning';
  static const String filterBounced = 'Bounced';
  static const String filterAllTime = 'All Time';
  static const String filterToday = 'Today';
  static const String filterLast2Days = 'Last 2 Days';
  static const String filterLast7Days = 'Last 7 Days';
  static const String filterLast30Days = 'Last 30 Days';
  static const String filterAllLogs = 'All Logs';
  static const String filterPickMonth = 'Pick Month...';
  static const String filterCustomRange = 'From - To Date...';
  static const String sortDateWise = 'Date Wise';
  static const String sortDateNewest = 'Date: Newest ↓';
  static const String sortDateOldest = 'Date: Oldest ↑';
  static const String sortChallanWise = 'Challan # Wise';
  static const String sortChallanAsc = 'Challan #: 1→9 ↑';
  static const String sortChallanDesc = 'Challan #: 9→1 ↓';

  // Table Headers
  static const String colHash = '#';
  static const String colDate = 'DATE';
  static const String colChallanNo = 'CHALLAN #';
  static const String colPartyName = 'PARTY NAME';
  static const String colNotes = 'NOTES';
  static const String colNotesRemarks = 'NOTES / REMARKS';
  static const String colChallanAmt = 'CHALLAN AMT';
  static const String colGstBillAmt = 'GST BILL & AMT';
  static const String colDesign = 'DESIGN';
  static const String colDiscount = 'DISC.';
  static const String colFinalAmt = 'FINAL AMT';
  static const String colPaidRecvd = 'PAID / RECVD';
  static const String colBalanceDue = 'BALANCE DUE';
  static const String colStatus = 'STATUS';
  static const String colMore = 'MORE';
  static const String colPhone = 'PHONE / CONTACT';
  static const String colCityAddress = 'CITY / ADDRESS';
  static const String colGstNumber = 'GSTIN';
  static const String colTotalBilled = 'TOTAL BILLED';
  static const String colEntriesCount = 'CHALLANS';

  // Status Labels
  static const String statusPaid = 'PAID';
  static const String statusCleared = 'CLEARED';
  static const String statusPartial = 'PARTIAL';
  static const String statusUnpaidCash = 'UNPAID CASH';
  static const String statusPending = 'PENDING';
  static const String statusBounced = 'BOUNCED';
  static const String unpaidCashAlert = 'UNPAID CASH';
  static const String lowBalanceAlert = 'Low Alert';
  static const String rowsLabel = 'Rows: ';
  static const String allLabel = 'All';

  // Audit Log View Strings
  static const String auditTotalEvents = 'Total Events';
  static const String auditCreated = 'Created';
  static const String auditModified = 'Modified';
  static const String auditDeletedPurged = 'Deleted / Purged';
  static const String auditLogins = 'Logins';
  static const String auditSearchHint = 'Search audit records by description, party name, or challan #...';
  static const String auditEntityAllHint = 'Entity: All';
  static const String auditAllEntities = 'All Entities';
  static const String auditAllActions = 'All Actions';
  static const String auditEmptyTitle = 'No audit logs in selected period';
  static const String auditEmptySubtitle = 'Showing last 2 days by default. Switch filter above to view older logs.';
  static const String auditClearDialogTitle = 'Clear All Audit Logs?';
  static const String auditClearDialogBody =
      'Are you sure you want to permanently clear all audit trail records? This action cannot be undone.';
  static const String auditClearConfirmBtn = 'Clear All Forever';
  static const String auditClearedMsg = 'All audit logs cleared successfully.';
  static const String auditNoExportMsg = 'No audit log entries to export.';
  static const String auditLogScopeLast2Days = 'Showing Last 2 Days (Today & Yesterday)';

  // Empty States
  static const String noChallansRecorded = 'No Challan entries recorded yet';
  static const String noChallansMatch = 'No Challan entries match the active filters';
  static const String noChallansHintEmpty = 'Tap "Add Entry" above or below to create your first challan.';
  static const String noChallansHintFiltered = 'Adjust your search, clear filters, or tap "Add Entry".';
  static const String noPartiesFound = 'No parties found';

  // Login Screen
  static const String usernameLabel = 'Username';
  static const String usernameHint = 'Enter username (OMMAVTAR36)';
  static const String passwordLabel = 'Password';
  static const String passwordHint = 'Enter password (OMMAVTAR36)';
  static const String showPasswordTooltip = 'Show Password';
  static const String hidePasswordTooltip = 'Hide Password';
  static const String signInButton = 'Sign In to Dashboard';
  static const String loginMissingCreds = 'Please enter both username and password.';
  static const String loginInvalidCreds = 'Invalid username or password. Please verify your credentials.';
  static const String defaultCredsLabel = 'DEFAULT CREDENTIALS';
  static const String defaultCredsValue = 'OMMAVTAR36  /  OMMAVTAR36';
  static const String autoFillBtn = 'Auto-Fill';

  // Recycle Bin
  static const String shareRecycleBinPdf = 'Share Recycle Bin PDF';
  static const String emptyRecycleBin = 'Empty Recycle Bin';
  static const String deletePermanently = 'Delete Permanently';
  static const String recycleBinEmptyTitle = 'Recycle Bin is Empty';
  static const String recycleBinEmptySubtitle =
      'No deleted challan records found. Deleted entries will appear here.';
  static const String noDeletedPartiesTitle = 'No Deleted Parties';
  static const String noDeletedPartiesSubtitle =
      'All party records are active and present in the Parties Directory.';
  static const String deletedTag = 'Deleted';

  // Expense & Income Categories
  static const String categoriesPresetsSubtitle =
      'Pre-configured items for 1-click Expense and Income ledger entries';
  static const String addExpenseItem = 'Add Expense Item';
  static const String addIncomeItem = 'Add Income Item';
  static const String restoreDefaultPresets = 'Restore Default Presets';
  static const String searchCategoriesHint = 'Search items by title or category group...';
  static const String noCategoryItemsTitle = 'No items registered in this category';
  static const String noCategoryItemsSubtitle =
      'Add preset items to speed up your daily ledger entries.';

  // Financial Reports
  static const String reportsCardSubtitle =
      'Breakdown of billing, cash receipts & cheques';
  static const String quickPdf = 'Quick PDF';
  static const String quickExcel = 'Quick Excel';
  static const String customReportGenerator = 'Custom Report Generator';
  static const String totalGstBilledLabel = 'TOTAL GST BILLED';
  static const String pendingUnpaidDuesLabel = 'PENDING / UNPAID DUES';
  static const String cashTransactionsTitle = 'Cash Transactions';
  static const String chequeTransactionsTitle = 'Cheque Transactions';

  // Settings Tabs & Sections
  static const String settingsTabTheme = 'Theme & Display';
  static const String settingsTabBranding = 'Company & Branding';
  static const String settingsTabSecurity = 'Preferences & Security';
  static const String settingsTabBackup = 'Backup & Data';
  static const String settingsTabLogs = 'Activity Logs';
  static const String settingsTabChangelog = 'Version & Changelog';
  static const String themeModeTitle = 'Display Theme Mode';
  static const String darkModeLabel = 'Dark Mode Theme';
  static const String darkModeSubtitle = 'High-contrast dark mode theme';
  static const String themePaletteCardTitle =
      'Theme Color Combinations & Status Management';
  static const String themePaletteCardSubtitle =
      'Customize full app color theme, high-contrast text, and ledger status badges.';
  static const String displayScaleTitle = 'Font Size & UI Scale';
  static const String displayScaleSubtitle =
      'Scale text, tables, buttons, and dialogs across all screens (85% – 125%)';
  static const String companyBrandingCardTitle =
      'Company Brand Identity & Official Logo';
  static const String adminProfileCardTitle =
      'Business Owner & Operator Profile';
  static const String textCasingCardTitle =
      'Text Casing & Typography (Data Entry)';
  static const String operatorSessionTitle = 'Operator Session & Security';
  static const String databaseOverviewTitle = 'Database Records Overview';
  static const String backupSafekeepingTitle = 'Data Backup & Safekeeping';
  static const String exportBackupJson = 'Export Backup (JSON)';
  static const String restoreData = 'Restore Data';
  static const String resetToSampleData = 'Reset to Sample Data';
  static const String changePassword = 'Change Password';
  static const String signOutLogout = 'Sign Out / Logout';

  // Dynamic Formatters
  static String showingPagination(int start, int end, int total) =>
      'Showing $start–$end of $total entries';

  static String pageIndicator(int current, int total) =>
      'Page $current / $total';

  static String totalEntriesLabel(int count) => 'TOTAL ($count Entries)';

  static String alertCountLabel(int count) => '$count Alert';

  static String dueCountLabel(int count) => '$count Due';
}
