# OM Mavtar Group Khata Book — Solved Issues & Regression Guard

> **Current Version:** `v2.5.0+9`  
> **Purpose:** Central ledger of every solved UI, keyboard, performance, PDF/Excel, and CI issue in `om_khatabook`, with exact root causes, fixes, and automated test guards so none of these issues ever return.

---

## 1. Project Markdown Documentation Index

| File | Purpose |
|---|---|
| [`README.md`](./README.md) | Project overview, setup, and build instructions. |
| [`CHANGELOG.md`](./CHANGELOG.md) | Chronological release notes for each version and build. |
| [`MULTI_BRANCH_OFFLINE_SYNC_ARCHITECTURE_PLAN.md`](./MULTI_BRANCH_OFFLINE_SYNC_ARCHITECTURE_PLAN.md) | Multi-branch offline sync architecture plan. |
| [`ISSUES_AND_REGRESSION_GUARD.md`](./ISSUES_AND_REGRESSION_GUARD.md) | **This file** — solved issues ledger and regression prevention guardrails. |

---

## 2. Solved Issues Ledger (Never Regress Checklist)

### A. Keyboard Navigation, Search & Autocomplete
1. **Table ArrowDown Jumping to Bottom / First Row Not Selected**
   - **Root Cause:** Outer `Focus(autofocus: true)` in `MainLayout` stole focus from `KeyboardTableNavigator`, causing Flutter's default directional focus traversal to jump to the bottom of `SingleChildScrollView`. Also `KeyboardTableNavigator._move` jumped to `itemCount - 1` when `selectedIndex == null`.
   - **Fix:** Removed `autofocus: true` from `MainLayout`'s outer `Focus`, enabled `autofocus: true` on `KeyboardTableNavigator`, initialized `_selectedRowIndex = 0` in `ChallanListView`, `PartiesView`, and `PartyLedgerDetailView`, and ensured `selectedIndex == null` always starts at index `0`.
   - **Files:** `lib/views/main_layout.dart`, `lib/widgets/selectable_table_row.dart`, `lib/views/challan_list_view.dart`, `lib/views/parties_view.dart`, `lib/views/party_ledger_detail_view.dart`.
   - **Test Guard:** `test/regression_guard_test.dart`.

2. **Table Vertical Auto-Scroll Not Scrolling Screen on Up / Down Arrow**
   - **Root Cause:** `Scrollable.ensureVisible(context)` stopped at the inner horizontal `SingleChildScrollView` instead of scrolling the outer vertical page `Scrollable`, and `keepVisibleAtEnd` ignored the top edge.
   - **Fix:** `SelectableTableRowBox` walks ancestors via `visitAncestorElements` to locate the nearest **vertical** `ScrollableState` and animates smoothly with `64px` top/bottom breathing room using `RenderAbstractViewport.getOffsetToReveal`.
   - **Files:** `lib/widgets/selectable_table_row.dart`.
   - **Test Guard:** `test/regression_guard_test.dart`.

3. **Party / GST Autocomplete Enter Selection, Up/Down Highlight & Auto-Scroll**
   - **Root Cause:** `CallbackShortcuts` intercepted `Enter` before `TextFormField.onFieldSubmitted` and returned early without invoking `Autocomplete`'s `onEditingComplete`, while lazy `ListView.builder` prevented `Scrollable.ensureVisible` from scrolling unbuilt options.
   - **Fix:** Captured `_partyOnEditingComplete` / `_gstOnEditingComplete` from `fieldViewBuilder` and invoked them in `_handleEnterKey()`, switched `optionsViewBuilder` to `SingleChildScrollView` + `Column` + `_HighlightedScrollOption` (`alignment: 0.5`), and ensured `onSelected` fills the full formatted party name (never leaving partial typed text) and advances focus.
   - **Files:** `lib/widgets/add_edit_challan_dialog.dart`.

4. **Keyboard-First Global & Table Shortcuts**
   - **Fix:** Added `Cmd/Ctrl + N` (New Challan), `Cmd/Ctrl + 1..7` (Switch tabs), `Cmd/Ctrl + B` (Toggle sidebar), `F1` / `Cmd/Ctrl + /` (Shortcuts Cheat Sheet), `F2`/`E` (Edit row), `P` (Print invoice), `Del`/`Cmd+Backspace` (Delete row), `PageUp`/`PageDown`, `Home`/`End`, `Esc` (Clear search / close form), and `Cmd/Ctrl + S` (Save form).
   - **Files:** `lib/views/main_layout.dart`, `lib/widgets/selectable_table_row.dart`, `lib/views/challan_list_view.dart`, `lib/views/parties_view.dart`, `lib/views/party_ledger_detail_view.dart`, `lib/widgets/add_edit_challan_dialog.dart`, `lib/widgets/add_edit_party_dialog.dart`.

### B. UI Layout, Full-Screen Dialogs, Single-Line Amounts & Settings
5. **Amounts Wrapping to 2–3 Lines & TOTAL Footer Overlap**
   - **Fix:** Wrapped table row & footer amount cells in `FittedBox(fit: BoxFit.scaleDown)` with `maxLines: 1, softWrap: false`, gave `DISC.` `flex: 2`, and set table horizontal scroll threshold to `1050px`.
   - **Files:** `lib/views/challan_list_view.dart`, `lib/views/party_ledger_detail_view.dart`, `lib/views/parties_view.dart`, `lib/views/net_profit_loss_view.dart`.

6. **Theme-Aware Icons & Global Font Size / UI Scale (`85% – 125%`)**
   - **Fix:** Set explicit contrast colors in `AppTheme.buildTheme` `iconTheme` / `primaryIconTheme`, persisted `uiScale` in `StorageService` (clamped `0.85..1.25`), and applied via `MediaQuery.textScaler` in `OmKhataBookApp`.
   - **Files:** `lib/theme/app_theme.dart`, `lib/services/storage_service.dart`, `lib/providers/challan_provider.dart`, `lib/main.dart`.

7. **Cramped Dialogs & Settings Double Sidebar**
   - **Fix:** Converted `AddEditChallanDialog`, `AddEditPartyDialog`, `AddEditLedgerItemDialog`, `ExportReportDialog`, `InvoicePreviewDialog`, `ReportPdfPreviewDialog`, and P&L Entry dialog to `Dialog.fullscreen` + `Scaffold` with Excel-style horizontal row-wise entry. Removed Settings' inner vertical sidebar in favor of unified horizontal pill tabs (`Theme & Display`, `Company & Branding`, `Preferences & Security`, `Backup & Data`, `Activity Logs`, `Version & Changelog`).
   - **Files:** `lib/views/settings_view.dart`, `lib/widgets/*.dart`, `lib/views/net_profit_loss_view.dart`.

### C. macOS PDF Export & GitHub Actions CI
8. **macOS PDF Hanging on `Printing.layoutPdf` / `Printing.sharePdf`**
   - **Fix:** Replaced direct `Printing.layoutPdf` / `Printing.sharePdf` calls in Financial Reports, Net Profit & Loss, and generic table PDFs with `ReportPdfPreviewDialog` (`FutureBuilder` error handling + `Save & Open PDF` via `Process.run('open', [path])` on macOS).
   - **Files:** `lib/widgets/report_pdf_preview_dialog.dart`, `lib/views/summary_reports_view.dart`, `lib/widgets/export_report_dialog.dart`, `lib/services/whatsapp_share_service.dart`, `lib/services/export_service.dart`.

9. **GitHub Actions Windows `unzip: command not found` (Exit Code 127)**
   - **Fix:** Added `Ensure unzip is available for Flutter setup` (`choco install unzip -y --no-progress`) before `subosito/flutter-action@v2` in `build-windows`.
   - **Files:** `.github/workflows/build_all_platforms.yml`.

### D. GST Calculation, Data Entry, Export & Storage Integrity (v2.5.0+9)
10. **GST Auto-Addition to Final Amount & Tax Invoice Double-GST Prevention**
    - **Root Cause:** Adding GST into `Final Amount` caused `ExportService.generateSingleInvoicePdfData` and edit-mode GST % reverse-calculation to treat GST-inclusive `finalAmount` as pre-tax, double-adding GST and understating GST %.
    - **Fix:** Detected whether `finalAmount > challanAmount - discountAmount` so both legacy pre-GST entries and new GST-inclusive entries render accurate taxable value, GST %, and total invoice amount. Synced `Cheque Amount` on GST/discount changes and preserved decimals in edit mode.
    - **Files:** `lib/widgets/add_edit_challan_dialog.dart`, `lib/services/export_service.dart`, `lib/widgets/invoice_preview_dialog.dart`.

11. **Storage Single-Record Resilience & Old Version Backup Compatibility**
    - **Root Cause:** A single malformed JSON item in `SharedPreferences` caused `loadParties`/`loadChallans`/`loadUsers`/`loadAuditLogs`/`loadIncomeExpenseEntries` to catch and return `[]`; `importBackupJson` threw on `List`-root legacy backups and unsafe `as String` casts.
    - **Fix:** Added `_safeDecodeList` per-record fault tolerance and safe `List`-root/dynamic-map backup import while preserving full backward compatibility with all v1/v2 backup schemas.
    - **Files:** `lib/services/storage_service.dart`, `lib/providers/challan_provider.dart`.

12. **Export Prefix, Date Boundary, Controller Leaks & Row Shift**
    - **Fix:** Removed duplicate `Rs. Rs.` / `Rs. ₹` in P&L PDF, Parties PDF, and WhatsApp share; normalized `ExportReportDialog` custom date ranges to `00:00:00..23:59:59`; moved `TextEditingController` out of `build()` in `ChallanListView` and `PartyLedgerDetailView`; kept constant `1.8px` border in `SelectableTableRowBox`.
    - **Files:** `lib/services/export_service.dart`, `lib/services/whatsapp_share_service.dart`, `lib/widgets/export_report_dialog.dart`, `lib/views/challan_list_view.dart`, `lib/views/party_ledger_detail_view.dart`, `lib/widgets/selectable_table_row.dart`.

---

## 3. Mandatory Pre-Release Verification Gate

Before any commit or Desktop `.app` release:
```bash
flutter test
```
All tests (including `test/regression_guard_test.dart`) must pass with **0 failures**.

