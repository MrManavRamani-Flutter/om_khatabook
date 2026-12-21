# Performance & 1,00,000+ Record Scalability Guardrails

## Key Rules (Never Regress)
1. **Indexed SQLite Queries Over Full JSON Scans:**
   - Never load or re-serialize `1,00,000+` challans as a single `SharedPreferences` JSON string on every add/edit/delete.
   - Maintain SQLite indexes on `date`, `party_id`, `challan_no`, `payment_status`, and `design_no`.
2. **Default Scoped Views & Pagination:**
   - Keep `ChallanListView` defaulted to **Today + Yesterday** and `50` rows/page via `TablePaginationBar`.
   - Never render unbounded `shrinkWrap: true` `ListView`s inside scrollable columns for master or transaction data.
3. **Zero `DateFormat.format()` in Hot Loops:**
   - Compare `year`, `month`, `day` integers directly when filtering or grouping large record lists.
4. **Targeted `Provider` Rebuilds (`context.select` / `ListenableBuilder`):**
   - Prefer `context.select` over broad `context.watch<ChallanProvider>()` in heavy screens.
   - Never trigger `setState(...)` inside `TextField.onChanged` for live typing previews; use `ListenableBuilder` / `ValueListenableBuilder`.
5. **Single-Pass Aggregation & Isolate Workers:**
   - Compute KPI totals, Party Aging, and Owner Conclusions in a single `for` loop.
   - Run heavy JSON backups, Excel exports, and 1L-record migrations off the UI frame / in isolates or chunked batches.

