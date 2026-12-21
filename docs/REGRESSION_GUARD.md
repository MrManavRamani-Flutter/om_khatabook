# Regression Guard & Solved Issues — OM Mavtar Group Khata Book

This document tracks critical solved bugs, exact edge cases, and their automated test guards so no solved issue ever returns.

1. **Single Source of Truth for Invoice Math (`InvoiceCalculator`)**
   - *Rule:* Discount %, Discount ₹, Taxable Value, GST %, GST ₹, Final Amount, and Remaining Due must always come from `InvoiceCalculator` (`lib/utils/invoice_calculator.dart`), never duplicated across Form, Bill View, PDF Export, or Excel Export.
   - *Edge Cases:* `finalAmount` and `challanAmount` are auto-synced and read-only on Challan Form; GST applies after Discount (`Taxable = Gross - Disc ₹`).
   - *Guard:* `test/party_autocomplete_gst_and_branding_test.dart`, `test/regression_guard_test.dart`, `test/ui_centralization_and_shortcuts_test.dart`.

2. **GST Fixed Prefixes (`JK`, `OM`, `MK`, `KK`) & Non-GST Integrity**
   - *Rule:* GST Challans use fixed prefixes (`JK`, `OM`, `MK`, `KK`) without extra redundant prefix fields, and Non-GST challans preserve `gstEnabled = false` and `gstAmount = 0`.
   - *Guard:* `test/party_autocomplete_gst_and_branding_test.dart`.

3. **Separate Description & Size on Entry/Edit, Combined on Display**
   - *Rule:* `Description` and `Size` remain separate editable fields on Add/Edit Challan and combine cleanly (`TOP (24 TO 36)`, `TOP (20+24+30+40)`) on Bill View, Table, and PDF via `combineDescriptionAndSize` / `splitDescriptionAndSize` (`lib/utils/challan_form_helpers.dart`).
   - *Guard:* `test/ui_centralization_and_shortcuts_test.dart`.

4. **Challan Auto-Fetch in P&L & Locked Auto-Calculated Fields**
   - *Rule:* P&L Income auto-fetches Challan Income/Pending and locks auto-fetched amount/item fields from manual override; Party-Wise P&L table displays Final / Received / Pending accurately.
   - *Guard:* `test/ui_centralization_and_shortcuts_test.dart`.

5. **Cash Challan Auto-Sync to Cashbook (Zero Duplicates on Edit/Delete/Restore)**
   - *Rule:* When `autoSyncCashToCashbook` is enabled, Cash `Paid` / `Partial` Challans sync a linked Cash-In entry (`challanId`) into Cashbook on Add, Update, Soft-Delete (Trash), Restore, and Permanent Delete.
   - *Guard:* `test/ui_centralization_and_shortcuts_test.dart`.

6. **Full Backup & Restore Completeness + Legacy Compatibility**
   - *Rule:* All modules (Challans + multi-item `items`, Parties, Ledger Items, Cashbook, Banks, Descriptions, Categories, Audit Logs, Recycle Bin, Branding, and `autoSyncCashToCashbook`) must export and restore cleanly in both Replace and Merge modes, including legacy v1 backups.
   - *Guard:* `test/database_migration_and_cross_system_upgrade_test.dart`, `test/regression_guard_test.dart`.

7. **Audit Log & Challan Table Default Window (Last 2 Days + 50 Rows)**
   - *Rule:* Challan Table defaults to 50 rows per page and Today + Yesterday default filter on fresh launch; Audit Log defaults to Today + Yesterday.
   - *Guard:* `test/ui_centralization_and_shortcuts_test.dart`.

8. **Universal Excel Data Grid (`AppExcelDataGrid<T>`) & Keyboard Navigation**
   - *Rule:* Standardized Excel tables support `↑/↓` row selection, `Enter` / double-click activation, `E` edit, `Del` PIN-protected delete, and `AppDesignTokens` compact sizing.
   - *Guard:* `test/ui_centralization_and_shortcuts_test.dart`.

