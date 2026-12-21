# Automated Upgrade & Code Health Report — OM Mavtar Group Khata Book

> **Auto-generated** by [`tool/audit_upgrades.dart`](../tool/audit_upgrades.dart) on `2026-12-21T17:24:29`.
> Re-run anytime with `dart run tool/audit_upgrades.dart`.

## Summary Snapshot

| Category | Metric | Count | Status |
| :--- | :--- | ---: | :--- |
| Codebase | Dart files scanned in `lib/` | 91 | Info |
| Codebase | Total lines in `lib/` | 42738 | Info |
| UI Upgrade | Hardcoded `Color(0x...)` outside core theme | 58 | Needs Tokenization |
| UI Upgrade | Hardcoded `fontSize:` overrides | 638 | Needs Tokenization |
| UI Upgrade | `shrinkWrap: true` lists | 16 | Perf Risk |
| Architecture | Oversized files (`> 1,000` lines) | 8 | Split Target |
| Logic / Validation | `TextFormField` missing `validator:` | 26 | Needs Guard |
| Logic / Validation | `onChanged:` calling `setState(` directly | 16 | Typing Rebuild Risk |
| Logic / Validation | Silent `catch (...) {}` blocks | 0 | Clean |

## 1. Oversized / Broad `context.watch` Files

| File | Lines | `context.watch` | Recommended Action |
| :--- | ---: | ---: | :--- |
| [lib/widgets/add_edit_challan_dialog.dart](../lib/widgets/add_edit_challan_dialog.dart) | 3255 | 1 | Split into focused modules |
| [lib/providers/challan_provider.dart](../lib/providers/challan_provider.dart) | 2957 | 0 | Split into focused modules |
| [lib/services/export_service.dart](../lib/services/export_service.dart) | 1546 | 0 | Split into focused modules |
| [lib/services/storage_service.dart](../lib/services/storage_service.dart) | 1418 | 0 | Split into focused modules |
| [lib/views/net_profit_loss_view.dart](../lib/views/net_profit_loss_view.dart) | 1098 | 1 | Split into focused modules |
| [lib/widgets/view_challan_dialog.dart](../lib/widgets/view_challan_dialog.dart) | 1085 | 2 | Split into focused modules; Narrow `context.watch` (L80, L81) |
| [lib/views/main_layout.dart](../lib/views/main_layout.dart) | 1051 | 2 | Split into focused modules; Narrow `context.watch` (L213, L214) |
| [lib/widgets/profit_loss/profit_loss_entry_dialog.dart](../lib/widgets/profit_loss/profit_loss_entry_dialog.dart) | 1047 | 1 | Split into focused modules |
| [lib/views/banks_view.dart](../lib/views/banks_view.dart) | 973 | 2 | Narrow `context.watch` (L228, L633) |
| [lib/views/challan_list_view.dart](../lib/views/challan_list_view.dart) | 952 | 2 | Narrow `context.watch` (L189, L190) |
| [lib/views/party_ledger_detail_view.dart](../lib/views/party_ledger_detail_view.dart) | 837 | 2 | Narrow `context.watch` (L262, L263) |
| [lib/widgets/branding_dialogs.dart](../lib/widgets/branding_dialogs.dart) | 685 | 2 | Narrow `context.watch` (L521, L624) |
| [lib/views/parties_view.dart](../lib/views/parties_view.dart) | 565 | 2 | Narrow `context.watch` (L136, L137) |
| [lib/widgets/challan/challan_card_item.dart](../lib/widgets/challan/challan_card_item.dart) | 527 | 2 | Narrow `context.watch` (L32, L33) |
| [lib/views/settings/settings_security_tab.dart](../lib/views/settings/settings_security_tab.dart) | 501 | 2 | Narrow `context.watch` (L16, L17) |
| [lib/views/recycle_bin_view.dart](../lib/views/recycle_bin_view.dart) | 477 | 2 | Narrow `context.watch` (L134, L135) |
| [lib/views/summary_reports_view.dart](../lib/views/summary_reports_view.dart) | 470 | 2 | Narrow `context.watch` (L82, L83) |
| [lib/views/audit_log_view.dart](../lib/views/audit_log_view.dart) | 452 | 2 | Narrow `context.watch` (L181, L182) |
| [lib/widgets/parties/party_card_item.dart](../lib/widgets/parties/party_card_item.dart) | 374 | 4 | Narrow `context.watch` (L31, L32, L305, L306) |
| [lib/widgets/challan/challan_compact_item.dart](../lib/widgets/challan/challan_compact_item.dart) | 292 | 2 | Narrow `context.watch` (L32, L33) |

## 2. UI Tokenization Targets

| File | `Color(0x...)` | `fontSize:` | `shrinkWrap` | Sample Lines |
| :--- | ---: | ---: | ---: | :--- |
| [lib/services/export_service.dart](../lib/services/export_service.dart) | 0 | 64 | 0 | fontSize: L450, L459, L469, L474, L505 (+59 more) |
| [lib/views/net_profit_loss_view.dart](../lib/views/net_profit_loss_view.dart) | 0 | 31 | 1 | fontSize: L100, L138, L206, L209, L235 (+26 more) • shrinkWrap: L124 |
| [lib/views/party_ledger_detail_view.dart](../lib/views/party_ledger_detail_view.dart) | 0 | 10 | 3 | fontSize: L328, L333, L445, L460, L626 (+5 more) • shrinkWrap: L105, L731, L752 |
| [lib/views/settings/settings_theme_tab.dart](../lib/views/settings/settings_theme_tab.dart) | 21 | 19 | 0 | Color: L13, L14, L15, L16, L17 (+16 more) • fontSize: L98, L140, L148, L153, L196 (+14 more) |
| [lib/widgets/import_backup_dialog.dart](../lib/widgets/import_backup_dialog.dart) | 9 | 30 | 0 | Color: L561, L588, L589, L593, L608 (+4 more) • fontSize: L249, L263, L319, L324, L371 (+25 more) |
| [lib/widgets/add_edit_challan_dialog.dart](../lib/widgets/add_edit_challan_dialog.dart) | 0 | 39 | 0 | fontSize: L1247, L1386, L1387, L1388, L1548 (+34 more) |
| [lib/views/banks_view.dart](../lib/views/banks_view.dart) | 0 | 25 | 1 | fontSize: L264, L274, L287, L298, L326 (+20 more) • shrinkWrap: L827 |
| [lib/views/challan_list_view.dart](../lib/views/challan_list_view.dart) | 0 | 14 | 2 | fontSize: L361, L440, L473, L497, L549 (+9 more) • shrinkWrap: L634, L651 |
| [lib/widgets/profit_loss/profit_loss_ledger_card.dart](../lib/widgets/profit_loss/profit_loss_ledger_card.dart) | 0 | 21 | 1 | fontSize: L91, L95, L108, L120, L123 (+16 more) • shrinkWrap: L177 |
| [lib/widgets/profit_loss/profit_loss_entry_dialog.dart](../lib/widgets/profit_loss/profit_loss_entry_dialog.dart) | 0 | 17 | 1 | fontSize: L305, L340, L354, L436, L440 (+12 more) • shrinkWrap: L709 |
| [lib/services/whatsapp_share_service.dart](../lib/services/whatsapp_share_service.dart) | 14 | 12 | 0 | Color: L70, L147, L156, L159, L204 (+9 more) • fontSize: L166, L168, L191, L211, L213 (+7 more) |
| [lib/widgets/challan_form/challan_payment_section.dart](../lib/widgets/challan_form/challan_payment_section.dart) | 0 | 16 | 1 | fontSize: L75, L165, L221, L294, L304 (+11 more) • shrinkWrap: L609 |
| [lib/views/parties_view.dart](../lib/views/parties_view.dart) | 0 | 5 | 2 | fontSize: L248, L312, L464, L483, L516 • shrinkWrap: L360, L387 |
| [lib/widgets/challan/challan_excel_table.dart](../lib/widgets/challan/challan_excel_table.dart) | 0 | 14 | 1 | fontSize: L205, L214, L222, L234, L265 (+9 more) • shrinkWrap: L169 |
| [lib/widgets/parties/party_excel_table.dart](../lib/widgets/parties/party_excel_table.dart) | 0 | 10 | 1 | fontSize: L117, L127, L137, L149, L161 (+5 more) • shrinkWrap: L87 |
| [lib/widgets/parties/party_card_item.dart](../lib/widgets/parties/party_card_item.dart) | 0 | 19 | 0 | fontSize: L52, L62, L84, L90, L156 (+14 more) |
| [lib/widgets/challan_form/description_multi_size_dialog.dart](../lib/widgets/challan_form/description_multi_size_dialog.dart) | 0 | 19 | 0 | fontSize: L345, L359, L371, L391, L408 (+14 more) |
| [lib/widgets/challan/challan_card_item.dart](../lib/widgets/challan/challan_card_item.dart) | 0 | 18 | 0 | fontSize: L113, L171, L263, L288, L330 (+13 more) |
| [lib/widgets/challan_form/challan_gst_section.dart](../lib/widgets/challan_form/challan_gst_section.dart) | 0 | 7 | 1 | fontSize: L82, L105, L125, L178, L248 (+2 more) • shrinkWrap: L217 |
| [lib/views/pdf_bill_studio_view.dart](../lib/views/pdf_bill_studio_view.dart) | 0 | 16 | 0 | fontSize: L233, L241, L330, L336, L379 (+11 more) |
| [lib/widgets/export_report_dialog.dart](../lib/widgets/export_report_dialog.dart) | 1 | 14 | 0 | Color: L698 • fontSize: L247, L252, L310, L314, L336 (+9 more) |
| [lib/widgets/view_challan_dialog.dart](../lib/widgets/view_challan_dialog.dart) | 1 | 14 | 0 | Color: L171 • fontSize: L108, L116, L199, L242, L439 (+9 more) |
| [lib/views/main_layout.dart](../lib/views/main_layout.dart) | 0 | 13 | 0 | fontSize: L289, L328, L453, L462, L656 (+8 more) |
| [lib/widgets/challan/challan_kpi_grid.dart](../lib/widgets/challan/challan_kpi_grid.dart) | 0 | 3 | 1 | fontSize: L123, L147, L158 • shrinkWrap: L36 |
| [lib/widgets/invoice_preview_dialog.dart](../lib/widgets/invoice_preview_dialog.dart) | 0 | 12 | 0 | fontSize: L82, L204, L216, L227, L287 (+7 more) |
| [lib/views/recycle_bin_view.dart](../lib/views/recycle_bin_view.dart) | 0 | 12 | 0 | fontSize: L150, L155, L243, L254, L265 (+7 more) |
| [lib/views/summary_reports_view.dart](../lib/views/summary_reports_view.dart) | 0 | 12 | 0 | fontSize: L170, L204, L305, L327, L369 (+7 more) |
| [lib/views/settings/settings_security_tab.dart](../lib/views/settings/settings_security_tab.dart) | 0 | 11 | 0 | fontSize: L58, L65, L100, L104, L140 (+6 more) |
| [lib/providers/challan_provider.dart](../lib/providers/challan_provider.dart) | 10 | 0 | 0 | Color: L141, L142, L143, L156, L163 (+5 more) |
| [lib/widgets/billing_progress_chart_card.dart](../lib/widgets/billing_progress_chart_card.dart) | 0 | 8 | 0 | fontSize: L255, L265, L305, L328, L370 (+3 more) |
| [lib/widgets/challan/challan_compact_item.dart](../lib/widgets/challan/challan_compact_item.dart) | 0 | 8 | 0 | fontSize: L85, L92, L105, L119, L141 (+3 more) |
| [lib/widgets/common/app_cards.dart](../lib/widgets/common/app_cards.dart) | 0 | 7 | 0 | fontSize: L106, L119, L132, L267, L274 (+2 more) |
| [lib/views/ledger_categories_view.dart](../lib/views/ledger_categories_view.dart) | 0 | 7 | 0 | fontSize: L202, L217, L283, L296, L381 (+2 more) |
| [lib/views/descriptions_view.dart](../lib/views/descriptions_view.dart) | 0 | 7 | 0 | fontSize: L336, L348, L410, L422, L469 (+2 more) |
| [lib/views/settings/settings_changelog_tab.dart](../lib/views/settings/settings_changelog_tab.dart) | 0 | 7 | 0 | fontSize: L155, L161, L180, L210, L220 (+2 more) |
| [lib/widgets/cash_book/cash_book_column_card.dart](../lib/widgets/cash_book/cash_book_column_card.dart) | 0 | 6 | 0 | fontSize: L57, L65, L89, L102, L111 (+1 more) |
| [lib/views/settings/settings_branding_tab.dart](../lib/views/settings/settings_branding_tab.dart) | 0 | 6 | 0 | fontSize: L244, L518, L613, L618, L660 (+1 more) |
| [lib/views/login_view.dart](../lib/views/login_view.dart) | 0 | 6 | 0 | fontSize: L133, L145, L221, L249, L259 (+1 more) |
| [lib/widgets/profit_loss/profit_loss_summary_cards.dart](../lib/widgets/profit_loss/profit_loss_summary_cards.dart) | 0 | 6 | 0 | fontSize: L79, L92, L101, L156, L168 (+1 more) |
| [lib/widgets/challan_form/challan_party_autocomplete.dart](../lib/widgets/challan_form/challan_party_autocomplete.dart) | 0 | 5 | 0 | fontSize: L134, L149, L201, L203, L204 |

## 3. Logic & Validation Targets

| File | Missing `validator:` | `onChanged -> setState` | Silent `catch` | Lines |
| :--- | ---: | ---: | ---: | :--- |
| [lib/widgets/add_edit_challan_dialog.dart](../lib/widgets/add_edit_challan_dialog.dart) | 18 | 4 | 0 | validator: L1414, L1572, L1627, L1761, L1800 (+13 more) • onChanged: L2032, L2269, L2347, L2680 |
| [lib/views/banks_view.dart](../lib/views/banks_view.dart) | 0 | 2 | 0 | onChanged: L415, L761 |
| [lib/views/net_profit_loss_view.dart](../lib/views/net_profit_loss_view.dart) | 0 | 2 | 0 | onChanged: L787, L839 |
| [lib/views/parties_view.dart](../lib/views/parties_view.dart) | 0 | 2 | 0 | onChanged: L211, L299 |
| [lib/widgets/cash_book/cash_book_entry_dialog.dart](../lib/widgets/cash_book/cash_book_entry_dialog.dart) | 1 | 1 | 0 | validator: L185 • onChanged: L278 |
| [lib/views/audit_log_view.dart](../lib/views/audit_log_view.dart) | 0 | 1 | 0 | onChanged: L299 |
| [lib/views/cash_book_view.dart](../lib/views/cash_book_view.dart) | 0 | 1 | 0 | onChanged: L357 |
| [lib/views/descriptions_view.dart](../lib/views/descriptions_view.dart) | 0 | 1 | 0 | onChanged: L201 |
| [lib/views/ledger_categories_view.dart](../lib/views/ledger_categories_view.dart) | 0 | 1 | 0 | onChanged: L313 |
| [lib/views/party_ledger_detail_view.dart](../lib/views/party_ledger_detail_view.dart) | 0 | 1 | 0 | onChanged: L525 |
| [lib/widgets/challan_form/challan_gst_section.dart](../lib/widgets/challan_form/challan_gst_section.dart) | 2 | 0 | 0 | validator: L270, L300 |
| [lib/widgets/profit_loss/profit_loss_entry_dialog.dart](../lib/widgets/profit_loss/profit_loss_entry_dialog.dart) | 2 | 0 | 0 | validator: L847, L987 |
| [lib/widgets/challan_form/challan_party_autocomplete.dart](../lib/widgets/challan_form/challan_party_autocomplete.dart) | 1 | 0 | 0 | validator: L179 |
| [lib/widgets/challan_form/challan_payment_section.dart](../lib/widgets/challan_form/challan_payment_section.dart) | 1 | 0 | 0 | validator: L646 |
| [lib/widgets/common/app_date_field.dart](../lib/widgets/common/app_date_field.dart) | 1 | 0 | 0 | validator: L165 |
