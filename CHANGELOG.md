# Changelog — OM Mavtar Group Khata Book

All notable changes, UI improvements, performance optimizations, and build updates are documented in this file.

## [2.5.0+9] — Version 2.5.0 (Build 9)
### Added & Fixed
- **Cash Book (Rojmel — Green In | Red Out) Module**: Added a new sidebar tab (`Cash Book (Rojmel)`) with side-by-side **Cash In (Green)** and **Cash Out (Red)** ledger columns, live **Total Balance** calculation (`In - Out`) with green/red status highlight, configurable **Low Balance Alert Limit** (with sidebar & banner alerts), full **Add / Edit / View / Delete** (password-protected edits/deletes), backup export/import support, and **2-Column Side-by-Side Cash Book PDF Export**.
- **GST Auto-Addition & Double-GST Prevention**: Ticking `Apply GST Bill` in `AddEditChallanDialog` now automatically adds GST to `Final Amount` (and reverts cleanly when unticked); updated `ExportService.generateSingleInvoicePdfData` and edit-mode GST % reverse calculation to detect both legacy pre-GST and new GST-inclusive `finalAmount` entries without double-counting GST.
- **Data Entry & Form Hardening**: Added `Save & Add Next` in Challan entry, Cheque amount live sync on GST/discount edits, decimal preservation (`_formatCleanAmount`) in edit mode, Phone/GSTIN/Cheque `> 0` validators, duplicate checks in Party / Ledger Item / Net P&L forms, and unified Excel-row layout + `Esc` / `Cmd+S` shortcuts across all dialogs.
- **Export, PDF, Excel & WhatsApp Fixes**: Forwarded company/bank metadata in `InvoicePreviewDialog` Save/Print and `ExportService` helpers; fixed Excel `TOTAL` row 20th column alignment; removed duplicate `Rs. Rs.` in P&L PDF & Parties PDF and duplicate `Rs. ₹` / `₹₹` in WhatsApp share; fixed `ExportReportDialog` date range time-of-day boundary bug & dynamic year list.
- **Storage, Backup & Provider Integrity**: Added per-record JSON fault tolerance in `StorageService` so one malformed record never wipes the whole list; added full branding/scale/theme fields to backup export with safe `List`-root & legacy backup import; fixed `emptyRecycleBin` to purge deleted P&L entries, case-insensitive `computeProfitLoss` grouping (excluding uncleared cheques), `updateParty` redundant saves, and `AuthProvider` `firstWhere` crashes.
- **UI & Controller Fixes**: Eliminated inline `TextEditingController` recreation inside `build()` in `ChallanListView` and `PartyLedgerDetailView`, fixed `SettingsView` tab index clamping `(0, 5)`, fixed `SelectableTableRowBox` 1.8px selection shift, and narrowed root `MaterialApp` rebuilds via `context.select`.

---

## [2.4.0+8] — Version 2.4.0 (Build 8)
### Added & Fixed
- **Search Up/Down Arrow Navigation & Auto-Fill**: Added `SearchTableArrowWrapper` so pressing Up/Down arrows inside Search fields navigates table rows directly across Challan Ledger, Parties Directory, and Party Ledger Detail; fixed Party/GST `Autocomplete` to scroll highlighted options cleanly, select the highlighted item on `Enter`, and fill the full party name.
- **First-Row Default Selection & Vertical Auto-Scroll**: Defaulted table selection to row `0`, prevented `ArrowDown` from jumping to the bottom of the screen, and updated `SelectableTableRowBox` to locate the outer vertical `ScrollableState` with `64px` breathing room.
- **Keyboard-First Shortcuts**: Added `Cmd/Ctrl + N` (New Challan), `Cmd/Ctrl + 1..7` (Switch tabs), `Cmd/Ctrl + B` (Toggle sidebar), `F1` / `Cmd/Ctrl + /` (Shortcuts Cheat Sheet), `F2`/`E` (Edit), `P` (Print), `Del`/`Cmd+Backspace` (Delete), `PageUp`/`PageDown`, `Home`/`End`, `Esc`, and `Cmd/Ctrl + S`.
- **Excel-Style Row-Wise Forms & Full-Screen Views**: Updated Challan Entry, Party Entry, Ledger Category Item, Expense/Income Entry, Export Report, Invoice Preview, and Report PDF Preview to full-screen (`Dialog.fullscreen`) layouts with Tab/Enter row progression.
- **PDF & Excel Export Updates**: Added `Design #` column and `Due Date` details to Challan PDF reports, and added `Payment Due Date` column to Excel exports.
- **CI Windows Runner Fix & Regression Guard**: Ensured `unzip` is installed in `.github/workflows/build_all_platforms.yml` before `flutter-action`, and added `ISSUES_AND_REGRESSION_GUARD.md` + `test/regression_guard_test.dart`.

---

## [2.3.2+7] — Version 2.3.2 (Build 7)
### Fixed
- **App-Wide macOS PDF Export & Preview**: Fixed **Net Profit & Loss** (`WhatsAppShareService.shareProfitLossStatement`) and generic table PDF exports (**Parties Directory**, **Recycle Bin**, **Expense & Income Categories** via `ExportService.shareGenericTablePdf`) so macOS never hangs on `Printing.layoutPdf` or `Printing.sharePdf` — instead opening `ReportPdfPreviewDialog` or saving to Documents and opening in macOS Preview.app.

---

## [2.3.1+6] — Version 2.3.1 (Build 6)
### Fixed
- **macOS Financial Reports PDF Export**: Replaced direct `Printing.layoutPdf` calls in **Financial Reports → Quick PDF** and **Export Report → Preview/Print PDF** with an interactive `ReportPdfPreviewDialog` (`PdfPreview` + **Save & Open PDF** in macOS Preview + error-handled **Print**), plus empty-record validation.

---

## [2.3.0+5] — Version 2.3.0 (Build 5)
### Improved
- **Single-Line Amounts & Column Proportions**: Wrapped all table amount cells (`Challan Amt`, `Discount`, `Final Amt`, `Paid / Recvd`, `Balance Due`, `Total Billed`) in `FittedBox(fit: BoxFit.scaleDown)` with `maxLines: 1` and shrunk secondary `Notes` column flex so amounts stay on one crisp line.
- **Theme-Aware Icons**: Fixed `AppTheme.buildTheme` `iconTheme` / `primaryIconTheme` and table `More Actions` icons so dark and light mode icons always maintain proper contrast.
- **Redesigned Settings (No Double Sidebar)**: Replaced the redundant inner vertical sidebar with a unified Settings header and horizontal pill tabs separating **Theme & Display**, **Company & Branding**, **Preferences & Security**, **Backup & Data**, **Activity Logs**, and **Version & Changelog**.

---

## [2.2.0+4] — Version 2.2.0 (Build 4)
### Added
- **Global Font Size & UI Scale**: Added `Font Size & UI Scale` (85% – 125% presets + slider with Reset) in **Settings → Appearance & Branding**, persisted in local storage and applied globally across all screens, tables, and dialogs via `MediaQuery.textScaler` and scaled `ThemeData` density/icons/padding.

### Fixed
- **TOTAL Footer Row Layout**: Fixed wrapping and overlapping numbers in the `TOTAL` footer rows across **Challan Ledger**, **Party Ledger Detail**, **Parties Directory**, and **Net Profit & Loss** using `FittedBox(fit: BoxFit.scaleDown)`, single-line formatting, and expanded discount total alignment.

---

## [2.1.0+3] — Version 2.1.0 (Build 3)
### Added
- **Activity & Audit Logs in Settings**: Added a dedicated `Activity & Audit Logs` section inside Settings so all Add, Update, and Delete actions across Challans, Parties, Income/Expense entries, and Ledger Categories can be viewed directly in one place.
- **Version & Changelog Viewer in Settings**: Added `Version & Changelog` in Settings showing the current installed version (`v2.1.0 (Build 3)`) and release notes for each version/build.
- **Backup Metadata**: Added `buildNumber: 3` alongside `version: 2.1.0` in JSON backup exports.

### Changed
- **Full Scrollable Tables**: Changed default pagination from 50 rows to All (`-1`) across Challan Ledger, Party Ledger Detail, Parties Directory, and Net Profit & Loss tables so tables expand naturally with data without truncated inner scrollbars.
- **Smart Password Confirmation**: Removed password confirmation prompts when **adding** new records (Challans, Parties, Income, Expenses). Password confirmation now prompts **only** on **Update** and **Delete** operations.
- **Background Isolate Audit Serialization**: Updated `StorageService.saveAuditLogs` to offload JSON encoding to a background isolate via `compute()` when 200+ audit log entries are present, keeping the UI smooth.

---

## [2.0.0+2] — Version 2.0.0 (Build 2)
### Added
- **Full-Screen Data Entry Views**: Converted Challan and Party entry dialogs into full-screen, theme-matched layouts to avoid cramped modals and unnecessary scrolling.
- **Data Integrity Safeguards**: Added duplicate Challan Number warning, direct quick-add prompt when typing a new Party name, and eliminated discount percentage rounding drift.
- **Keyboard Navigation & Selection**: Added theme-colored outline border highlighting and `Scrollable.ensureVisible` auto-scroll for Up/Down arrow row selection across tables.

### Changed
- **Zero-Hang Table Performance**: Replaced `AnimatedContainer` in table rows, switched `AddEditChallanDialog` from broad `context.watch` to targeted `context.read` / `Selector`, and offloaded large Parties & Challans JSON encoding (`>= 200` items) to `compute()` background isolates.

---

## [1.0.0+1] — Version 1.0.0 (Build 1)
### Added
- Initial desktop release of **OM Mavtar Group Khata Book**.
- Challan & Billing Ledger with GST bill support, Cash/Cheque payment modes, and due-date tracking.
- Parties Directory, Party Ledger Detail, Expense & Income Categories, and Net Profit & Loss.
- Financial Reports with PDF & Excel export, Role-Based Access Control, Recycle Bin, Audit Logs, and JSON Backup & Restore.

