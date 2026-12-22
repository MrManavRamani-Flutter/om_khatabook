# Automated Upgrade & Code Health Report — OM Mavtar Group Khata Book

> **Auto-generated** by [`tool/audit_upgrades.dart`](../tool/audit_upgrades.dart) on `2026-12-22T10:00:21`.
> Re-run anytime with `dart run tool/audit_upgrades.dart`.

## Summary Snapshot

| Category | Metric | Count | Status |
| :--- | :--- | ---: | :--- |
| Codebase | Dart files scanned in `lib/` | 103 | Info |
| Codebase | Total lines in `lib/` | 41639 | Info |
| UI Upgrade | Hardcoded `Color(0x...)` outside core theme | 35 | Needs Tokenization |
| UI Upgrade | Hardcoded `fontSize:` overrides | 613 | Needs Tokenization |
| UI Upgrade | `shrinkWrap: true` lists | 0 | Clean |
| Architecture | Oversized files (`> 1,000` lines) | 0 | Clean |
| Logic / Validation | `TextFormField` missing `validator:` | 6 | Needs Guard |
| Logic / Validation | `onChanged:` calling `setState(` directly | 11 | Typing Rebuild Risk |
| Logic / Validation | Silent `catch (...) {}` blocks | 0 | Clean |

## 1. Oversized / Broad `context.watch` Files

| File | Lines | `context.watch` | Recommended Action |
| :--- | ---: | ---: | :--- |
| [lib/views/banks_view.dart](../lib/views/banks_view.dart) | 976 | 2 | Narrow `context.watch` (L229, L634) |
| [lib/views/challan_list_view.dart](../lib/views/challan_list_view.dart) | 948 | 2 | Narrow `context.watch` (L189, L190) |
| [lib/views/party_ledger_detail_view.dart](../lib/views/party_ledger_detail_view.dart) | 836 | 2 | Narrow `context.watch` (L265, L266) |
| [lib/views/main_layout.dart](../lib/views/main_layout.dart) | 820 | 2 | Narrow `context.watch` (L214, L215) |
| [lib/widgets/view_challan_dialog.dart](../lib/widgets/view_challan_dialog.dart) | 691 | 2 | Narrow `context.watch` (L82, L83) |
| [lib/widgets/branding_dialogs.dart](../lib/widgets/branding_dialogs.dart) | 686 | 2 | Narrow `context.watch` (L522, L625) |
| [lib/views/parties_view.dart](../lib/views/parties_view.dart) | 562 | 2 | Narrow `context.watch` (L136, L137) |
| [lib/views/summary_reports_view.dart](../lib/views/summary_reports_view.dart) | 542 | 2 | Narrow `context.watch` (L84, L85) |
| [lib/widgets/challan/challan_card_item.dart](../lib/widgets/challan/challan_card_item.dart) | 527 | 2 | Narrow `context.watch` (L32, L33) |
| [lib/views/settings/settings_security_tab.dart](../lib/views/settings/settings_security_tab.dart) | 502 | 2 | Narrow `context.watch` (L17, L18) |
| [lib/views/recycle_bin_view.dart](../lib/views/recycle_bin_view.dart) | 478 | 2 | Narrow `context.watch` (L135, L136) |
| [lib/views/audit_log_view.dart](../lib/views/audit_log_view.dart) | 453 | 2 | Narrow `context.watch` (L182, L183) |
| [lib/widgets/parties/party_card_item.dart](../lib/widgets/parties/party_card_item.dart) | 374 | 4 | Narrow `context.watch` (L31, L32, L305, L306) |
| [lib/widgets/challan/challan_compact_item.dart](../lib/widgets/challan/challan_compact_item.dart) | 292 | 2 | Narrow `context.watch` (L32, L33) |

## 2. UI Tokenization Targets

| File | `Color(0x...)` | `fontSize:` | `shrinkWrap` | Sample Lines |
| :--- | ---: | ---: | ---: | :--- |
| [lib/services/export_service.dart](../lib/services/export_service.dart) | 0 | 52 | 0 | fontSize: L380, L382, L384, L390, L392 (+47 more) |
| [lib/views/settings/settings_theme_tab.dart](../lib/views/settings/settings_theme_tab.dart) | 21 | 19 | 0 | Color: L13, L14, L15, L16, L17 (+16 more) • fontSize: L98, L140, L148, L153, L196 (+14 more) |
| [lib/widgets/import_backup_dialog.dart](../lib/widgets/import_backup_dialog.dart) | 0 | 30 | 0 | fontSize: L249, L263, L319, L324, L371 (+25 more) |
| [lib/views/banks_view.dart](../lib/views/banks_view.dart) | 0 | 25 | 0 | fontSize: L265, L275, L288, L299, L327 (+20 more) |
| [lib/widgets/profit_loss/profit_loss_ledger_card.dart](../lib/widgets/profit_loss/profit_loss_ledger_card.dart) | 0 | 21 | 0 | fontSize: L91, L95, L108, L120, L123 (+16 more) |
| [lib/widgets/parties/party_card_item.dart](../lib/widgets/parties/party_card_item.dart) | 0 | 19 | 0 | fontSize: L52, L62, L84, L90, L156 (+14 more) |
| [lib/views/net_profit_loss_summary_part.dart](../lib/views/net_profit_loss_summary_part.dart) | 0 | 18 | 0 | fontSize: L27, L33, L87, L104, L108 (+13 more) |
| [lib/widgets/add_edit_challan_controls_part.dart](../lib/widgets/add_edit_challan_controls_part.dart) | 0 | 18 | 0 | fontSize: L12, L13, L38, L69, L123 (+13 more) |
| [lib/widgets/challan/challan_card_item.dart](../lib/widgets/challan/challan_card_item.dart) | 0 | 18 | 0 | fontSize: L113, L171, L263, L288, L330 (+13 more) |
| [lib/views/pdf_bill_studio_view.dart](../lib/views/pdf_bill_studio_view.dart) | 0 | 16 | 0 | fontSize: L234, L242, L331, L337, L380 (+11 more) |
| [lib/widgets/challan_form/challan_payment_section.dart](../lib/widgets/challan_form/challan_payment_section.dart) | 0 | 16 | 0 | fontSize: L75, L165, L221, L294, L304 (+11 more) |
| [lib/views/challan_list_view.dart](../lib/views/challan_list_view.dart) | 0 | 14 | 0 | fontSize: L361, L440, L473, L497, L549 (+9 more) |
| [lib/widgets/export_report_dialog.dart](../lib/widgets/export_report_dialog.dart) | 0 | 14 | 0 | fontSize: L248, L253, L311, L315, L337 (+9 more) |
| [lib/widgets/challan/challan_excel_table.dart](../lib/widgets/challan/challan_excel_table.dart) | 0 | 14 | 0 | fontSize: L200, L209, L217, L229, L260 (+9 more) |
| [lib/views/net_profit_loss_view.dart](../lib/views/net_profit_loss_view.dart) | 0 | 13 | 0 | fontSize: L103, L140, L208, L211, L237 (+8 more) |
| [lib/services/export_excel_part.dart](../lib/services/export_excel_part.dart) | 0 | 12 | 0 | fontSize: L171, L180, L190, L195, L226 (+7 more) |
| [lib/services/whatsapp_share_service.dart](../lib/services/whatsapp_share_service.dart) | 0 | 12 | 0 | fontSize: L168, L170, L193, L213, L215 (+7 more) |
| [lib/views/recycle_bin_view.dart](../lib/views/recycle_bin_view.dart) | 0 | 12 | 0 | fontSize: L151, L156, L244, L255, L266 (+7 more) |
| [lib/widgets/invoice_preview_dialog.dart](../lib/widgets/invoice_preview_dialog.dart) | 0 | 12 | 0 | fontSize: L83, L205, L217, L228, L288 (+7 more) |
| [lib/views/summary_reports_view.dart](../lib/views/summary_reports_view.dart) | 0 | 12 | 0 | fontSize: L172, L206, L307, L365, L407 (+7 more) |
| [lib/widgets/add_edit_challan_items_part.dart](../lib/widgets/add_edit_challan_items_part.dart) | 0 | 12 | 0 | fontSize: L16, L17, L58, L155, L167 (+7 more) |
| [lib/widgets/view_challan_dialog.dart](../lib/widgets/view_challan_dialog.dart) | 0 | 11 | 0 | fontSize: L110, L118, L201, L244, L441 (+6 more) |
| [lib/views/settings/settings_security_tab.dart](../lib/views/settings/settings_security_tab.dart) | 0 | 11 | 0 | fontSize: L59, L66, L101, L105, L141 (+6 more) |
| [lib/widgets/profit_loss/profit_loss_entry_filter_part.dart](../lib/widgets/profit_loss/profit_loss_entry_filter_part.dart) | 0 | 10 | 0 | fontSize: L47, L51, L60, L87, L100 (+5 more) |
| [lib/views/main_layout.dart](../lib/views/main_layout.dart) | 0 | 10 | 0 | fontSize: L289, L328, L453, L462, L647 (+5 more) |
| [lib/widgets/parties/party_excel_table.dart](../lib/widgets/parties/party_excel_table.dart) | 0 | 10 | 0 | fontSize: L112, L122, L132, L144, L156 (+5 more) |
| [lib/views/party_ledger_detail_view.dart](../lib/views/party_ledger_detail_view.dart) | 0 | 10 | 0 | fontSize: L331, L336, L448, L463, L629 (+5 more) |
| [lib/providers/challan_provider.dart](../lib/providers/challan_provider.dart) | 10 | 0 | 0 | Color: L33, L34, L35, L48, L55 (+5 more) |
| [lib/widgets/challan/challan_compact_item.dart](../lib/widgets/challan/challan_compact_item.dart) | 0 | 8 | 0 | fontSize: L85, L92, L105, L119, L141 (+3 more) |
| [lib/widgets/billing_progress_chart_card.dart](../lib/widgets/billing_progress_chart_card.dart) | 0 | 8 | 0 | fontSize: L255, L265, L305, L328, L370 (+3 more) |
| [lib/views/settings/settings_changelog_tab.dart](../lib/views/settings/settings_changelog_tab.dart) | 0 | 7 | 0 | fontSize: L155, L161, L180, L210, L220 (+2 more) |
| [lib/widgets/common/app_cards.dart](../lib/widgets/common/app_cards.dart) | 0 | 7 | 0 | fontSize: L106, L119, L132, L267, L274 (+2 more) |
| [lib/views/ledger_categories_view.dart](../lib/views/ledger_categories_view.dart) | 0 | 7 | 0 | fontSize: L203, L218, L284, L297, L382 (+2 more) |
| [lib/widgets/profit_loss/profit_loss_entry_dialog.dart](../lib/widgets/profit_loss/profit_loss_entry_dialog.dart) | 0 | 7 | 0 | fontSize: L308, L343, L357, L465, L473 (+2 more) |
| [lib/widgets/challan_form/challan_gst_section.dart](../lib/widgets/challan_form/challan_gst_section.dart) | 0 | 7 | 0 | fontSize: L82, L105, L125, L178, L252 (+2 more) |
| [lib/widgets/add_edit_challan_form_part.dart](../lib/widgets/add_edit_challan_form_part.dart) | 0 | 7 | 0 | fontSize: L37, L38, L39, L282, L295 (+2 more) |
| [lib/views/login_view.dart](../lib/views/login_view.dart) | 0 | 6 | 0 | fontSize: L133, L145, L221, L249, L259 (+1 more) |
| [lib/widgets/cash_book/cash_book_column_card.dart](../lib/widgets/cash_book/cash_book_column_card.dart) | 0 | 6 | 0 | fontSize: L57, L65, L89, L102, L111 (+1 more) |
| [lib/widgets/profit_loss/profit_loss_summary_cards.dart](../lib/widgets/profit_loss/profit_loss_summary_cards.dart) | 0 | 6 | 0 | fontSize: L79, L92, L101, L156, L168 (+1 more) |
| [lib/views/settings/settings_branding_tab.dart](../lib/views/settings/settings_branding_tab.dart) | 0 | 6 | 0 | fontSize: L245, L519, L614, L619, L661 (+1 more) |

## 3. Logic & Validation Targets

| File | Missing `validator:` | `onChanged -> setState` | Silent `catch` | Lines |
| :--- | ---: | ---: | ---: | :--- |
| [lib/views/banks_view.dart](../lib/views/banks_view.dart) | 0 | 2 | 0 | onChanged: L416, L762 |
| [lib/views/net_profit_loss_view.dart](../lib/views/net_profit_loss_view.dart) | 0 | 2 | 0 | onChanged: L547, L599 |
| [lib/views/parties_view.dart](../lib/views/parties_view.dart) | 0 | 2 | 0 | onChanged: L211, L299 |
| [lib/views/audit_log_view.dart](../lib/views/audit_log_view.dart) | 0 | 1 | 0 | onChanged: L300 |
| [lib/views/cash_book_view.dart](../lib/views/cash_book_view.dart) | 0 | 1 | 0 | onChanged: L357 |
| [lib/views/ledger_categories_view.dart](../lib/views/ledger_categories_view.dart) | 0 | 1 | 0 | onChanged: L314 |
| [lib/views/party_ledger_detail_view.dart](../lib/views/party_ledger_detail_view.dart) | 0 | 1 | 0 | onChanged: L528 |
| [lib/widgets/cash_book/cash_book_entry_dialog.dart](../lib/widgets/cash_book/cash_book_entry_dialog.dart) | 0 | 1 | 0 | onChanged: L280 |
| [lib/widgets/add_edit_challan_form_part.dart](../lib/widgets/add_edit_challan_form_part.dart) | 3 | 0 | 0 | validator: L204, L243, L308 |
| [lib/widgets/challan_form/challan_party_autocomplete.dart](../lib/widgets/challan_form/challan_party_autocomplete.dart) | 1 | 0 | 0 | validator: L179 |
| [lib/widgets/challan_form/challan_payment_section.dart](../lib/widgets/challan_form/challan_payment_section.dart) | 1 | 0 | 0 | validator: L646 |
| [lib/widgets/common/app_date_field.dart](../lib/widgets/common/app_date_field.dart) | 1 | 0 | 0 | validator: L165 |
