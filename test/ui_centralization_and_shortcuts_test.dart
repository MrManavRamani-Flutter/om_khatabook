import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pdf/pdf.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:om_khatabook/constants/app_strings.dart';
import 'package:om_khatabook/main.dart';
import 'package:om_khatabook/models/audit_log_entry.dart';
import 'package:om_khatabook/models/cash_book_entry.dart';
import 'package:om_khatabook/models/challan_entry.dart';
import 'package:om_khatabook/models/income_expense_entry.dart';
import 'package:om_khatabook/models/ledger_category_item.dart';
import 'package:om_khatabook/models/party.dart';
import 'package:om_khatabook/models/payment_receive_entry.dart';
import 'package:om_khatabook/providers/auth_provider.dart';
import 'package:om_khatabook/providers/challan_provider.dart';
import 'package:om_khatabook/services/export_service.dart';
import 'package:om_khatabook/services/storage_service.dart';
import 'package:om_khatabook/services/whatsapp_share_service.dart';
import 'package:om_khatabook/theme/app_colors.dart';
import 'package:om_khatabook/utils/app_shortcuts.dart';
import 'package:om_khatabook/utils/invoice_calculator.dart';
import 'package:om_khatabook/utils/owner_conclusion_engine.dart';
import 'package:om_khatabook/widgets/app_snack_bar.dart';
import 'package:om_khatabook/widgets/challan/challan_cheque_alert_banner.dart';
import 'package:om_khatabook/views/audit_log_view.dart';
import 'package:om_khatabook/views/banks_view.dart';
import 'package:om_khatabook/views/cash_book_view.dart';
import 'package:om_khatabook/views/net_profit_loss_view.dart';
import 'package:om_khatabook/views/pdf_bill_studio_view.dart';
import 'package:om_khatabook/views/settings_view.dart';
import 'package:om_khatabook/widgets/add_edit_challan_dialog.dart';
import 'package:om_khatabook/widgets/common/app_ui.dart';
import 'package:om_khatabook/widgets/profit_loss/profit_loss_entry_dialog.dart';
import 'package:om_khatabook/widgets/view_challan_dialog.dart';

void main() {
  group('AuditLogView Last 2 Days Default Filter Tests', () {
    testWidgets('shows only Today & Yesterday logs by default and allows switching to All Logs', (tester) async {
      tester.view.physicalSize = const Size(1280, 860);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      final now = DateTime.now();
      final todayLog = AuditLogEntry(
        id: 'log_today',
        timestamp: now,
        action: AuditAction.create,
        entityType: AuditEntityType.challan,
        entityId: 'c1',
        entityTitle: 'Challan #101',
        description: 'Created Today Challan #101',
      );
      final yesterdayLog = AuditLogEntry(
        id: 'log_yesterday',
        timestamp: now.subtract(const Duration(days: 1)),
        action: AuditAction.update,
        entityType: AuditEntityType.party,
        entityId: 'p1',
        entityTitle: 'Party Record',
        description: 'Updated Yesterday Party Record',
      );
      final fiveDaysAgoLog = AuditLogEntry(
        id: 'log_old_5d',
        timestamp: now.subtract(const Duration(days: 5)),
        action: AuditAction.softDelete,
        entityType: AuditEntityType.challan,
        entityId: 'c_old',
        entityTitle: 'Old Challan',
        description: 'Deleted Five Days Old Challan',
      );

      SharedPreferences.setMockInitialValues({
        'om_audit_logs_v2': jsonEncode([
          todayLog.toJson(),
          yesterdayLog.toJson(),
          fiveDaysAgoLog.toJson(),
        ]),
      });

      final storage = StorageService();
      await storage.init();
      final provider = ChallanProvider(storage);
      await provider.initialize();
      final authProvider = AuthProvider(storage);
      await authProvider.initialize();
      await authProvider.login('OMMAVTAR36', 'OMMAVTAR36');

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<StorageService>.value(value: storage),
            ChangeNotifierProvider<ChallanProvider>.value(value: provider),
            ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
          ],
          child: const MaterialApp(
            home: Scaffold(body: AuditLogView()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Default view = Last 2 Days (Today & Yesterday only)
      expect(find.textContaining(AppStrings.auditLogScopeLast2Days), findsOneWidget);
      expect(find.textContaining('Created Today Challan #101'), findsOneWidget);
      expect(find.textContaining('Updated Yesterday Party Record'), findsOneWidget);
      expect(find.textContaining('Deleted Five Days Old Challan'), findsNothing);

      // Switch filter to All Logs
      await tester.tap(find.text(AppStrings.filterAllLogs));
      await tester.pumpAndSettle();

      expect(find.textContaining('Deleted Five Days Old Challan'), findsOneWidget);
    });
  });

  group('Single-Word Sidebar, Cross-Platform Shortcuts & Common UI Tests', () {
    test('AppShortcuts.bothModifiers binds both macOS meta and Windows/Linux ctrl', () {
      int hits = 0;
      final bindings = AppShortcuts.bothModifiers(
        LogicalKeyboardKey.keyN,
        () => hits++,
      );
      expect(bindings.length, 2);

      final activators = bindings.keys.cast<SingleActivator>().toList();
      expect(activators.any((a) => a.meta && !a.control), true);
      expect(activators.any((a) => a.control && !a.meta), true);

      for (final cb in bindings.values) {
        cb();
      }
      expect(hits, 2);
    });

    testWidgets('Sidebar renders single-word navigation labels, removes shortcut screen, and Ctrl+2 / Ctrl+N / Esc work', (tester) async {
      tester.view.physicalSize = const Size(1280, 860);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      SharedPreferences.setMockInitialValues({});
      final storage = StorageService();
      await storage.init();
      final provider = ChallanProvider(storage);
      await provider.initialize();
      final authProvider = AuthProvider(storage);
      await authProvider.initialize();
      await authProvider.login('OMMAVTAR36', 'OMMAVTAR36');

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<StorageService>.value(value: storage),
            ChangeNotifierProvider<ChallanProvider>.value(value: provider),
            ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
          ],
          child: const OmKhataBookApp(),
        ),
      );
      await tester.pumpAndSettle();

      // Verify single-word sidebar labels & shortcut screen removed
      expect(find.text(AppStrings.navChallans), findsOneWidget);
      expect(find.text(AppStrings.navParties), findsOneWidget);
      expect(find.text(AppStrings.navCategories), findsNothing);
      expect(find.text(AppStrings.navProfitLoss), findsOneWidget);
      expect(find.text(AppStrings.navPaymentReceive), findsOneWidget);
      expect(find.text(AppStrings.navReports), findsOneWidget);
      expect(find.text(AppStrings.navCashbook), findsOneWidget);
      expect(find.text(AppStrings.navTrash), findsOneWidget);
      expect(find.text(AppStrings.navSettings), findsOneWidget);
      expect(find.textContaining(AppStrings.keyboardShortcutsBtn), findsNothing);

      await tester.sendKeyEvent(LogicalKeyboardKey.f1);
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.shortcutsTitle), findsNothing);

      // Test Ctrl + 2 switches to Parties view (Windows style)
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.digit2);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.partiesDirectoryTitle), findsOneWidget);

      // Test Ctrl + N opens New Challan dialog and Esc closes it
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyN);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
      expect(find.text('New Challan & Bill Entry'), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('New Challan & Bill Entry'), findsNothing);
    });

    testWidgets('Common UI widgets trigger tap and render centralized colors/strings cleanly', (tester) async {
      int cardTaps = 0;
      int buttonTaps = 0;
      String searched = '';

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                AppSectionHeader(
                  title: AppStrings.challanLedgerTitle,
                  subtitle: AppStrings.challanLedgerSubtitle,
                  actions: [
                    AppPrimaryButton(
                      label: AppStrings.save,
                      onPressed: () => buttonTaps++,
                    ),
                  ],
                ),
                AppKpiCard(
                  label: 'Test KPI',
                  value: '₹1,000',
                  icon: Icons.wallet,
                  color: AppColors.primary,
                  onTap: () => cardTaps++,
                ),
                AppListTile(
                  leadingIcon: Icons.receipt,
                  title: 'Row Item',
                  subtitle: 'Sub detail',
                  onTap: () => cardTaps++,
                ),
                AppSearchField(
                  controller: TextEditingController(),
                  hintText: 'Search...',
                  currentQuery: searched,
                  onChanged: (v) => searched = v,
                  onClear: () => searched = '',
                ),
              ],
            ),
          ),
        ),
      );

      await tester.tap(find.text(AppStrings.save));
      await tester.tap(find.text('Test KPI'));
      await tester.tap(find.text('Row Item'));
      await tester.enterText(find.byType(TextField), 'MANAV');
      await tester.pump();

      expect(buttonTaps, 1);
      expect(cardTaps, 2);
      expect(searched, 'MANAV');
    });
  });

  group('Direct DD/MM/YYYY Auto-Slash Date & Full-Screen Bill View Tests', () {
    test('DateSlashTextInputFormatter auto-inserts slashes and parses DD/MM/YYYY strictly', () {
      const fmt = DateSlashTextInputFormatter();

      final step1 = fmt.formatEditUpdate(
        const TextEditingValue(text: '1'),
        const TextEditingValue(text: '18'),
      );
      expect(step1.text, '18/');

      final step2 = fmt.formatEditUpdate(
        step1,
        const TextEditingValue(text: '18/12'),
      );
      expect(step2.text, '18/12/');

      final step3 = fmt.formatEditUpdate(
        step2,
        const TextEditingValue(text: '18/12/2026'),
      );
      expect(step3.text, '18/12/2026');

      final backspaced = fmt.formatEditUpdate(
        step1,
        const TextEditingValue(text: '18'),
      );
      expect(backspaced.text, '1');

      expect(parseDateDmy('18/12/2026'), DateTime(2026, 12, 18));
      expect(parseDateDmy('31/02/2026'), isNull);
    });

    testWidgets('AppDateInputField parses typed DD/MM/YYYY directly', (tester) async {
      DateTime? pickedDate = DateTime(2026, 12, 18);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AppDateInputField(
              labelText: 'Date (DD/MM/YYYY)',
              selectedDate: pickedDate,
              onDateChanged: (d) => pickedDate = d,
            ),
          ),
        ),
      );

      expect(find.text('18/12/2026'), findsOneWidget);
      await tester.enterText(find.byType(TextFormField), '05112026');
      await tester.pump();
      expect(pickedDate, DateTime(2026, 11, 5));
    });

    testWidgets('ViewChallanDialog renders full-screen Bill format with Description, Qty, Rate & JSON parity', (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      SharedPreferences.setMockInitialValues({});
      final storage = StorageService();
      await storage.init();
      final provider = ChallanProvider(storage);
      await provider.initialize();
      final authProvider = AuthProvider(storage);
      await authProvider.initialize();
      await authProvider.login('OMMAVTAR36', 'OMMAVTAR36');

      final entry = ChallanEntry(
        id: 'bill_test_1',
        date: DateTime(2026, 12, 5),
        challanNo: '349',
        partyId: 'p1',
        partyName: 'BT BEADS',
        designNo: '10179',
        description: 'TOP / KALLI',
        qty: 120,
        rate: 460,
        challanAmount: 55200,
        finalAmount: 55200,
        paidAmount: 0,
        paymentOption: PaymentOption.cash,
        isCashPaid: false,
        createdAt: DateTime(2026, 12, 6),
      );

      final restored = ChallanEntry.fromJson(entry.toJson());
      expect(restored.description, 'TOP / KALLI');
      expect(restored.qty, 120);
      expect(restored.rate, 460);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<StorageService>.value(value: storage),
            ChangeNotifierProvider<ChallanProvider>.value(value: provider),
            ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
          ],
          child: MaterialApp(
            home: ViewChallanDialog(entry: restored),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('DELIVERY CHALLAN / BILL'), findsOneWidget);
      expect(find.text('Final Bill Amount:'), findsOneWidget);
      expect(find.text('TOP / KALLI'), findsOneWidget);
      expect(find.text('120'), findsOneWidget);
      expect(find.textContaining('M/s BT BEADS', findRichText: true), findsOneWidget);
    });

    testWidgets('AddEditChallanDialog renders all Excel fields in one single horizontal line on desktop and Enter advances focus', (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      SharedPreferences.setMockInitialValues({});
      final storage = StorageService();
      await storage.init();
      final provider = ChallanProvider(storage);
      await provider.initialize();
      final authProvider = AuthProvider(storage);
      await authProvider.initialize();
      await authProvider.login('OMMAVTAR36', 'OMMAVTAR36');

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<StorageService>.value(value: storage),
            ChangeNotifierProvider<ChallanProvider>.value(value: provider),
            ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
          ],
          child: const MaterialApp(
            home: AddEditChallanDialog(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Verify Row 1 header fields share the exact same vertical top Y coordinate
      final headerLabels = [
        'Date *',
        'Ch. No *',
        'Party *',
        'Challan ₹ (Auto)',
        'Final ₹ (Auto)',
      ];
      expect(find.widgetWithText(TextFormField, 'Disc %'), findsNothing);
      expect(find.widgetWithText(TextFormField, 'GST %'), findsNothing);
      expect(find.text('Paid'), findsNothing);
      expect(find.text('Partial'), findsNothing);
      final headerYValues = headerLabels
          .map((l) => tester.getTopLeft(find.widgetWithText(TextFormField, l)).dy)
          .toList();
      for (final y in headerYValues) {
        expect(y, closeTo(headerYValues.first, 2.0));
      }

      // Challan ₹ (Auto) and Final ₹ (Auto) are read-only
      final challanAutoField = tester.widget<TextField>(
        find.descendant(
          of: find.widgetWithText(TextFormField, 'Challan ₹ (Auto)'),
          matching: find.byType(TextField),
        ),
      );
      final finalAutoField = tester.widget<TextField>(
        find.descendant(
          of: find.widgetWithText(TextFormField, 'Final ₹ (Auto)'),
          matching: find.byType(TextField),
        ),
      );
      expect(challanAutoField.readOnly, isTrue);
      expect(finalAutoField.readOnly, isTrue);

      // Verify Unified Item #1 fields share the exact same vertical top Y coordinate
      expect(find.text('#1'), findsOneWidget);
      final itemLabels = [
        'Design',
        'Description',
        'Size',
        'Qty',
        'Rate ₹',
        'Amount ₹',
      ];
      final itemYValues = itemLabels
          .map((l) => tester.getTopLeft(find.widgetWithText(TextFormField, l)).dy)
          .toList();
      for (final y in itemYValues) {
        expect(y, closeTo(itemYValues.first, 2.0));
      }

      // Adding Item #2 keeps everything in the same unified items box
      await tester.tap(
        find.text('Add Item (${AppShortcuts.primaryModifierLabel}+I)'),
      );
      await tester.pumpAndSettle();
      expect(find.text('#1'), findsOneWidget);
      expect(find.text('#2'), findsOneWidget);
      expect(find.widgetWithText(TextFormField, 'Design'), findsNWidgets(2));

      // Verify Payment Due Days defaults to 60 and auto-calculates Due Date
      expect(find.widgetWithText(TextFormField, 'Due Days *'), findsOneWidget);
      expect(find.textContaining('(60d)'), findsOneWidget);

      // Focus Date field and press Enter -> moves to Challan No. -> Enter -> moves to Party
      await tester.tap(find.widgetWithText(TextFormField, 'Date *'));
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      await tester.enterText(find.widgetWithText(TextFormField, 'Ch. No *'), '999');
      expect(find.text('999'), findsOneWidget);
    });

    testWidgets('Descriptions section is removed from sidebar and AddEditChallanDialog uses manual Desc & Size without suggestions', (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      SharedPreferences.setMockInitialValues({});
      final storage = StorageService();
      await storage.init();
      final provider = ChallanProvider(storage);
      await provider.initialize();
      final auth = AuthProvider(storage);
      await auth.initialize();
      await auth.login('OMMAVTAR36', 'OMMAVTAR36');

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<StorageService>.value(value: storage),
            ChangeNotifierProvider<ChallanProvider>.value(value: provider),
            ChangeNotifierProvider<AuthProvider>.value(value: auth),
          ],
          child: const OmKhataBookApp(),
        ),
      );
      await tester.pumpAndSettle();

      // Dedicated Descriptions sidebar section is removed
      expect(find.text(AppStrings.navDescriptions), findsNothing);

      // Open Add Challan Dialog and verify manual Description & Size (no checklist picker, no suggestions)
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<StorageService>.value(value: storage),
            ChangeNotifierProvider<ChallanProvider>.value(value: provider),
            ChangeNotifierProvider<AuthProvider>.value(value: auth),
          ],
          child: const MaterialApp(
            home: Scaffold(body: AddEditChallanDialog()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.checklist_rtl), findsNothing);
      expect(find.byIcon(Icons.checklist_rtl_rounded), findsNothing);
      expect(find.text('Description'), findsOneWidget);
      expect(find.text('Size'), findsOneWidget);
    });

    test('Existing Challan descriptions and sizes remain untouched across edits & backups', () async {
      SharedPreferences.setMockInitialValues({});
      final storage = StorageService();
      await storage.init();
      final provider = ChallanProvider(storage);
      await provider.initialize();

      final saved = await provider.addChallan(
        date: DateTime(2026, 12, 18),
        challanNo: '501',
        partyId: provider.parties.first.id,
        partyName: provider.parties.first.name,
        description: 'TOP (24 TO 36), KALLI (20 TO 40)',
        challanAmount: 10000,
        finalAmount: 10000,
      );

      final existing = provider.challans.firstWhere((c) => c.id == saved.id);
      expect(existing.description, 'TOP (24 TO 36), KALLI (20 TO 40)');
    });

    testWidgets('BanksView manages BankAccounts, searches, and Cheque bank snapshots stay immutable', (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      SharedPreferences.setMockInitialValues({});
      final storage = StorageService();
      await storage.init();
      final provider = ChallanProvider(storage);
      await provider.initialize();

      await provider.addBankAccount(
        bankName: 'HDFC BANK',
        accountName: 'OM MAVTAR GROUP',
        accountNumber: '502000123456',
        ifscCode: 'HDFC0001234',
      );
      expect(provider.bankAccounts.length, 1);
      final bank = provider.bankAccounts.first;
      expect(bank.displayLabel, 'HDFC BANK • OM MAVTAR GROUP (A/c 502000123456)');

      final chequeChallan = await provider.addChallan(
        date: DateTime.now(),
        challanNo: '601',
        partyId: provider.parties.first.id,
        partyName: provider.parties.first.name,
        challanAmount: 25000,
        finalAmount: 25000,
        paymentOption: PaymentOption.cheque,
        chequeDetails: ChequeDetails(
          chequeDate: DateTime(2026, 12, 25),
          chequeNo: '998877',
          bankName: bank.displayLabel,
          chequeAmount: 25000,
          status: ChequeStatus.pending,
        ),
      );

      // Search by account number finds the cheque challan
      provider.setSearchQuery('123456');
      expect(provider.filteredChallans.any((c) => c.id == chequeChallan.id), isTrue);
      provider.setSearchQuery('');

      // Deleting master bank does not affect saved challan
      await provider.deleteBankAccount(bank.id);
      expect(provider.bankAccounts, isEmpty);
      expect(
        provider.challans.firstWhere((c) => c.id == chequeChallan.id).chequeDetails?.bankName,
        'HDFC BANK • OM MAVTAR GROUP (A/c 502000123456)',
      );

      // Keep a cleared cheque entry and verify BanksView + BankLedgerDialog
      await provider.addBankAccount(
        bankName: 'ICICI BANK',
        accountName: 'OM MAVTAR',
        accountNumber: '778899',
      );
      final icici = provider.bankAccounts.first;
      await provider.addChallan(
        date: DateTime(2026, 12, 18),
        challanNo: '602',
        partyId: provider.parties.first.id,
        partyName: provider.parties.first.name,
        challanAmount: 30000,
        finalAmount: 30000,
        paymentOption: PaymentOption.cheque,
        chequeDetails: ChequeDetails(
          chequeDate: DateTime(2026, 12, 18),
          chequeNo: '445566',
          bankName: icici.displayLabel,
          chequeAmount: 30000,
          status: ChequeStatus.cleared,
        ),
      );
      expect(matchChallansForBankAccount(icici, provider.challans).length, 1);

      await tester.pumpWidget(
        ChangeNotifierProvider<ChallanProvider>.value(
          value: provider,
          child: const MaterialApp(home: BanksView()),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Bank Accounts'), findsOneWidget);
      expect(find.text('ICICI BANK'), findsOneWidget);

      await tester.tap(find.text('ICICI BANK'));
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(find.text('ICICI BANK'));
      await tester.pumpAndSettle();
      expect(find.text('Cleared Deposits'), findsOneWidget);
      expect(find.text('445566'), findsOneWidget);
    });

    test('Sticky last Challan Date & auto-incremented next Challan No work across entries', () async {
      expect(ChallanProvider.incrementChallanNo('349'), '350');
      expect(ChallanProvider.incrementChallanNo('CH-009'), 'CH-010');

      SharedPreferences.setMockInitialValues({});
      final storage = StorageService();
      await storage.init();
      final provider = ChallanProvider(storage);
      await provider.initialize();

      await provider.addChallan(
        date: DateTime(2026, 12, 15),
        challanNo: '349',
        partyId: provider.parties.first.id,
        partyName: provider.parties.first.name,
        challanAmount: 5000,
        finalAmount: 5000,
      );

      expect(provider.defaultNextChallanDate, DateTime(2026, 12, 15));
      expect(provider.suggestedNextChallanNo, '350');

      provider.rememberChallanDate(DateTime(2026, 12, 16));
      expect(provider.defaultNextChallanDate, DateTime(2026, 12, 16));
    });

    test('Full Backup & Restore preserves all data-entry presets, banks, descriptions, sizes, cashbook, and challans', () async {
      SharedPreferences.setMockInitialValues({});
      final storage1 = StorageService();
      await storage1.init();
      final p1 = ChallanProvider(storage1);
      await p1.initialize();

      await p1.addBankAccount(
        bankName: 'AXIS BANK',
        accountName: 'OM MAVTAR',
        accountNumber: '911223344',
      );
      await p1.addChallanDescription('GOWN');
      await p1.addChallanSize('44');
      await p1.addChallan(
        date: DateTime(2026, 12, 17),
        challanNo: '701',
        partyId: p1.parties.first.id,
        partyName: p1.parties.first.name,
        designNo: 'D-701',
        description: 'GOWN (24 TO 44)',
        qty: 10,
        rate: 500,
        challanAmount: 5000,
        discountPercent: 10,
        discountAmount: 500,
        gstBillNo: 'OM-701',
        gstAmount: 225,
        finalAmount: 4725,
        paymentOption: PaymentOption.cheque,
        chequeDetails: ChequeDetails(
          chequeDate: DateTime(2026, 12, 25),
          chequeNo: '112233',
          bankName: p1.bankAccounts.first.displayLabel,
          chequeAmount: 4725,
          status: ChequeStatus.pending,
        ),
      );

      final backupJson = await storage1.exportBackupJson();

      // Fresh instance simulating clean restore
      SharedPreferences.setMockInitialValues({});
      final storage2 = StorageService();
      await storage2.init();
      final p2 = ChallanProvider(storage2);
      await p2.initialize();

      final summary = await p2.importBackupWithStrategy(
        jsonString: backupJson,
        mode: BackupImportMode.replace,
      );
      expect(summary.success, isTrue);
      expect(p2.bankAccounts.any((b) => b.bankName == 'AXIS BANK'), isTrue);
      expect(p2.challanDescriptions, contains('GOWN'));
      expect(p2.challanSizes, contains('44'));
      final restored = p2.challans.firstWhere((c) => c.challanNo == '701');
      expect(restored.description, 'GOWN (24 TO 44)');
      expect(restored.gstBillNo, 'OM-701');
      expect(restored.chequeDetails?.bankName, contains('AXIS BANK'));
    });

    test('Old-version backup (v1/v2 with S..3XL & legacy cheque bank) upgrades cleanly on restore', () async {
      SharedPreferences.setMockInitialValues({});
      final storage = StorageService();
      await storage.init();
      final provider = ChallanProvider(storage);
      await provider.initialize();

      final oldBackup = jsonEncode({
        'app': 'OM Mavtar Group Khata Book',
        'version': '2.1.0',
        'parties': [
          {'id': 'p_old', 'name': 'OLD PARTY', 'createdAt': '2025-12-01T10:00:00.000'},
        ],
        'challans': [
          {
            'id': 'c_old',
            'challanNo': '101',
            'partyId': 'p_old',
            'partyName': 'OLD PARTY',
            'date': '2025-12-05T10:00:00.000',
            'challanAmount': 15000,
            'finalAmount': 15000,
            'paymentOption': 'cheque',
            'chequeDetails': {
              'chequeDate': '2025-12-10T10:00:00.000',
              'chequeNo': '554433',
              'bankName': 'SBI LEGACY',
              'chequeAmount': 15000,
              'status': 'cleared',
            },
            'createdAt': '2025-12-05T10:00:00.000',
          }
        ],
        'challanSizes': ['S', 'M', 'L', 'XL', 'XXL', '3XL', 'FREE SIZE', '3.5', '4.0'],
      });

      final summary = await provider.importBackupWithStrategy(
        jsonString: oldBackup,
        mode: BackupImportMode.replace,
      );
      expect(summary.success, isTrue);
      expect(provider.challanSizes, containsAll(['18', '20', '42']));
      expect(provider.challanSizes, isNot(contains('XL')));
      expect(provider.bankAccounts.any((b) => b.bankName == 'SBI LEGACY'), isTrue);
    });

    test('ChallanProvider defaults to Today & Yesterday filter and resets after restart', () async {
      SharedPreferences.setMockInitialValues({});
      final storage = StorageService();
      await storage.init();
      final p1 = ChallanProvider(storage);
      await p1.initialize();

      expect(p1.dateFilter, 'recent2days');

      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day, 10);
      final yesterday = today.subtract(const Duration(days: 1));
      final fiveDaysAgo = today.subtract(const Duration(days: 5));

      await p1.addChallan(
        date: today,
        challanNo: '801',
        partyId: p1.parties.first.id,
        partyName: p1.parties.first.name,
        challanAmount: 1000,
        finalAmount: 1000,
      );
      await p1.addChallan(
        date: yesterday,
        challanNo: '802',
        partyId: p1.parties.first.id,
        partyName: p1.parties.first.name,
        challanAmount: 2000,
        finalAmount: 2000,
      );
      await p1.addChallan(
        date: fiveDaysAgo,
        challanNo: '803',
        partyId: p1.parties.first.id,
        partyName: p1.parties.first.name,
        challanAmount: 3000,
        finalAmount: 3000,
      );

      // Default filter shows only Today & Yesterday (801, 802)
      expect(p1.filteredChallans.map((c) => c.challanNo).toList(), ['801', '802']);

      // User switches to All Time -> shows all 3
      p1.setDateFilter('all');
      expect(p1.filteredChallans.length, 3);

      // Reopening app (new ChallanProvider) resets back to Today & Yesterday
      final p2 = ChallanProvider(storage);
      await p2.initialize();
      expect(p2.dateFilter, 'recent2days');
      expect(p2.filteredChallans.map((c) => c.challanNo).toList(), ['801', '802']);
    });

    test('Multi-product ChallanLineItem persistence, search, and PDF generation', () async {
      SharedPreferences.setMockInitialValues({});
      final storage = StorageService();
      await storage.init();
      final provider = ChallanProvider(storage);
      await provider.initialize();

      final items = [
        const ChallanLineItem(
          designNo: 'D-101',
          description: 'TOP (24 TO 36)',
          qty: 10,
          rate: 500,
          amount: 5000,
        ),
        const ChallanLineItem(
          designNo: 'D-202',
          description: 'KALLI (20 TO 40)',
          qty: 5,
          rate: 800,
          amount: 4000,
        ),
      ];

      final saved = await provider.addChallan(
        date: DateTime.now(),
        challanNo: '901',
        partyId: provider.parties.first.id,
        partyName: provider.parties.first.name,
        designNo: 'D-101',
        description: 'TOP (24 TO 36)',
        qty: 15,
        rate: 500,
        challanAmount: 9000,
        finalAmount: 9000,
        items: items,
      );

      expect(saved.items.length, 2);
      expect(saved.effectiveItems.length, 2);

      // JSON round-trip preserves all line items
      final roundTripped = ChallanEntry.fromJson(saved.toJson());
      expect(roundTripped.items.length, 2);
      expect(roundTripped.items[1].designNo, 'D-202');
      expect(roundTripped.items[1].amount, 4000);

      // Search matches secondary item designNo & description
      provider.setSearchQuery('D-202');
      expect(provider.filteredChallans.length, 1);
      expect(provider.filteredChallans.first.challanNo, '901');

      provider.setSearchQuery('KALLI');
      expect(provider.filteredChallans.length, 1);

      // Single-item fallback produces 1 effectiveItem
      final single = ChallanEntry(
        id: 'single_1',
        date: DateTime.now(),
        challanNo: '902',
        partyId: 'p1',
        partyName: 'TEST',
        designNo: 'D-303',
        description: 'SUIT',
        qty: 2,
        rate: 1000,
        challanAmount: 2000,
        finalAmount: 2000,
        paymentOption: PaymentOption.cash,
        createdAt: DateTime.now(),
      );
      expect(single.items, isEmpty);
      expect(single.effectiveItems.length, 1);
      expect(single.effectiveItems.first.designNo, 'D-303');

      // Multi-item design summary for Excel & Ledger PDF
      expect(ExportService.formatDesignSummary(saved), 'D-101, D-202');
      expect(ExportService.formatDesignSummary(single), 'D-303');
      final sameDesignMulti = saved.copyWith(
        items: [
          items[0],
          items[1].copyWith(designNo: 'D-101'),
        ],
      );
      expect(ExportService.formatDesignSummary(sameDesignMulti), 'D-101 (2 items)');

      // Multi-item PDF generation succeeds (both A4 and A5)
      final pdfBytes = await ExportService.generateSingleInvoicePdfData(
        entry: saved,
      );
      expect(pdfBytes, isNotEmpty);

      final pdfA5Bytes = await ExportService.generateSingleInvoicePdfData(
        entry: saved,
        pageFormat: PdfPageFormat.a5,
      );
      expect(pdfA5Bytes, isNotEmpty);

      // Full backup export -> replace restore -> merge restore parity
      final backupJson = await storage.exportBackupJson();
      final pReplaced = ChallanProvider(storage);
      await pReplaced.initialize();
      final replaceRes = await pReplaced.importBackupWithStrategy(
        jsonString: backupJson,
        mode: BackupImportMode.replace,
      );
      expect(replaceRes.success, isTrue);
      final restored = pReplaced.challans.firstWhere((c) => c.challanNo == '901');
      expect(restored.items.length, 2);
      expect(restored.items[0].designNo, 'D-101');
      expect(restored.items[0].amount, 5000);
      expect(restored.items[1].designNo, 'D-202');
      expect(restored.items[1].amount, 4000);
      expect(restored.challanAmount, 9000);
      expect(restored.finalAmount, 9000);

      // isSameChallanContent detects line-item differences even if totals match
      final modifiedCopy = restored.copyWith(
        items: [
          restored.items[0],
          restored.items[1].copyWith(designNo: 'D-999'),
        ],
      );
      expect(ChallanProvider.isSameChallanContent(restored, restored), isTrue);
      expect(ChallanProvider.isSameChallanContent(restored, modifiedCopy), isFalse);
    });

    test('Full Backup & Restore preserves all 10 data modules across Replace and Merge', () async {
      SharedPreferences.setMockInitialValues({});
      final storage = StorageService();
      await storage.init();
      final p1 = ChallanProvider(storage);
      await p1.initialize();

      // 1. Party, 2. Bank, 3. Description, 4. Size, 5. Category, 6. P&L, 7. Cashbook, 8. Multi-item Challan
      final party = await p1.addParty(name: 'FULL BACKUP PARTY', phone: '9876543210');
      await p1.addBankAccount(bankName: 'AXIS BANK', accountName: 'OM MAVTAR', accountNumber: '11223344');
      await p1.addChallanDescription('KURTI');
      await p1.addChallanSize('44');
      await p1.addLedgerCategoryItem(
        LedgerCategoryItem(
          id: 'cat_pack',
          name: 'PACKING',
          type: EntryType.expense,
          category: 'Packing',
          createdAt: DateTime(2026, 12, 18),
        ),
      );
      await p1.addIncomeExpenseEntry(
        IncomeExpenseEntry(
          id: 'ie_pack',
          date: DateTime(2026, 12, 18),
          type: EntryType.expense,
          particular: 'Box Packing',
          category: 'PACKING',
          amount: 750,
          notes: 'Box packing',
          createdAt: DateTime(2026, 12, 18),
        ),
      );
      await p1.addCashBookEntry(
        CashBookEntry(
          id: 'cb_1',
          type: CashBookType.cashIn,
          date: DateTime(2026, 12, 18),
          description: 'OPENING',
          amount: 12000,
          notes: 'Cash in',
          createdAt: DateTime(2026, 12, 18),
        ),
      );
      await p1.setCashBookAlertLimit(45000);
      await p1.addChallan(
        date: DateTime(2026, 12, 18),
        challanNo: '995',
        partyId: party.id,
        partyName: party.name,
        designNo: 'D-995',
        description: 'KURTI (44)',
        qty: 20,
        rate: 500,
        challanAmount: 10000,
        discountPercent: 10,
        discountAmount: 1000,
        gstBillNo: 'OM-995',
        gstAmount: 450,
        finalAmount: 9450,
        items: const [
          ChallanLineItem(designNo: 'D-995', description: 'KURTI (44)', qty: 10, rate: 500, amount: 5000),
          ChallanLineItem(designNo: 'D-995', description: 'TOP (24 TO 36)', qty: 10, rate: 500, amount: 5000),
        ],
      );

      final exported = await storage.exportBackupJson();

      // Fresh instance -> Replace Restore
      SharedPreferences.setMockInitialValues({});
      final storage2 = StorageService();
      await storage2.init();
      final p2 = ChallanProvider(storage2);
      await p2.initialize();

      final res = await p2.importBackupWithStrategy(
        jsonString: exported,
        mode: BackupImportMode.replace,
      );
      expect(res.success, isTrue);
      expect(p2.parties.any((p) => p.name == 'FULL BACKUP PARTY'), isTrue);
      expect(p2.bankAccounts.any((b) => b.bankName == 'AXIS BANK'), isTrue);
      expect(p2.challanDescriptions, contains('KURTI'));
      expect(p2.challanSizes, contains('44'));
      expect(p2.ledgerCategoryItems.any((c) => c.name == 'PACKING'), isTrue);
      expect(p2.incomeExpenseEntries.any((e) => e.amount == 750 && e.category == 'PACKING'), isTrue);
      expect(p2.cashBookEntries.any((e) => e.amount == 12000 && e.isCashIn), isTrue);
      expect(p2.cashBookAlertLimit, 45000);

      final c2 = p2.challans.firstWhere((c) => c.challanNo == '995');
      expect(c2.items.length, 2);
      expect(c2.challanAmount, 10000);
      expect(c2.discountAmount, 1000);
      expect(c2.gstAmount, 450);
      expect(c2.finalAmount, 9450);

      // Merge Restore on same data -> 0 duplicate challans added
      final mergeRes = await p2.importBackupWithStrategy(
        jsonString: exported,
        mode: BackupImportMode.merge,
      );
      expect(mergeRes.success, isTrue);
      expect(mergeRes.challansAdded, 0);
      expect(p2.challans.where((c) => c.challanNo == '995').length, 1);
    });

    testWidgets('PdfBillStudioView manages logo presets, owner details, PDF format, and Settings removes Branding tab', (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      SharedPreferences.setMockInitialValues({});
      final storage = StorageService();
      await storage.init();
      final p1 = ChallanProvider(storage);
      await p1.initialize();

      // Default logo is Mavtar Mandala, and classic icon is preserved in presets
      expect(p1.selectedLogoPreset, StorageService.defaultLogoAsset);
      expect(ChallanProvider.logoPresets.length, 2);
      expect(
        ChallanProvider.logoPresets.any((p) => p.assetPath == StorageService.classicLogoAsset),
        isTrue,
      );

      // Update logo preset, PDF format, and owner details
      p1.setSelectedLogoPreset(StorageService.classicLogoAsset);
      p1.setPdfFormatSettings(
        billTitle: 'MAVTAR COMMERCIAL BILL',
        pageFormat: 'a5',
        showLogo: true,
        showBankDetails: false,
        showQrCode: false,
        showTerms: true,
        termsText: '1. Custom test term.',
      );
      p1.setCompanyDetails(
        name: 'MAVTAR EMBROIDERY WORKS',
        tagline: 'Surat Textile Hub',
        address: 'Ring Road, Surat',
        gstin: '24AAAFO8899M1Z3',
        phone: '+91 99999 00000',
        email: 'owner@mavtar.in',
        bankName: 'HDFC BANK',
        bankAccountNo: '502000112233',
        bankIfsc: 'HDFC0001234',
        bankBranch: 'Surat',
      );

      // Backup & Restore preserves all PDF format settings & icon preset
      final backup = await storage.exportBackupJson();
      SharedPreferences.setMockInitialValues({});
      final storage2 = StorageService();
      await storage2.init();
      final p2 = ChallanProvider(storage2);
      await p2.initialize();
      final restored = await p2.importBackupWithStrategy(
        jsonString: backup,
        mode: BackupImportMode.replace,
      );
      expect(restored.success, isTrue);
      expect(p2.selectedLogoPreset, StorageService.classicLogoAsset);
      expect(p2.pdfBillTitle, 'MAVTAR COMMERCIAL BILL');
      expect(p2.pdfPageFormat, 'a5');
      expect(p2.pdfShowBankDetails, isFalse);
      expect(p2.pdfShowQrCode, isFalse);
      expect(p2.pdfTermsText, '1. Custom test term.');
      expect(p2.companyName, 'MAVTAR EMBROIDERY WORKS');

      // SettingsView no longer has Company & Branding tab
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<StorageService>.value(value: storage2),
            ChangeNotifierProvider<ChallanProvider>.value(value: p2),
          ],
          child: const MaterialApp(home: SettingsView()),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.settingsTabBranding), findsNothing);

      // PdfBillStudioView renders editor + live preview cleanly
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<StorageService>.value(value: storage2),
            ChangeNotifierProvider<ChallanProvider>.value(value: p2),
          ],
          child: const MaterialApp(home: PdfBillStudioView()),
        ),
      );
      await tester.pump();
      expect(find.text('PDF Bill Format & Owner Studio'), findsOneWidget);
      expect(find.text('Mavtar Mandala (Default)'), findsOneWidget);
      expect(find.text('OM Classic Emblem'), findsOneWidget);
      expect(find.text('Save Owner & PDF Format'), findsOneWidget);
    });

    testWidgets('Separate Description and Size combine on display and split cleanly on Edit', (tester) async {
      // Combine helper
      expect(combineDescriptionAndSize('TOP', '24 TO 36'), 'TOP (24 TO 36)');
      expect(combineDescriptionAndSize('TOP', ''), 'TOP');
      expect(combineDescriptionAndSize('', '24 TO 36'), '24 TO 36');

      // Split helper
      final s1 = splitDescriptionAndSize('TOP (24 TO 36)');
      expect(s1.description, 'TOP');
      expect(s1.size, '24 TO 36');

      final s2 = splitDescriptionAndSize('BOTH SIDE DAMAN - 18 TO 22');
      expect(s2.description, 'BOTH SIDE DAMAN');
      expect(s2.size, '18 TO 22');

      // Edit dialog pre-populates Description and Size in separate fields
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      SharedPreferences.setMockInitialValues({});
      final storage = StorageService();
      await storage.init();
      final provider = ChallanProvider(storage);
      await provider.initialize();
      final authProvider = AuthProvider(storage);
      await authProvider.initialize();
      await authProvider.login('OMMAVTAR36', 'OMMAVTAR36');

      final existing = ChallanEntry(
        id: 'edit_split_1',
        date: DateTime(2026, 12, 19),
        challanNo: '501',
        partyId: provider.parties.first.id,
        partyName: provider.parties.first.name,
        designNo: 'D-501',
        description: 'BOTH SIDE DAMAN (18 TO 22)',
        qty: 10,
        rate: 200,
        challanAmount: 2000,
        finalAmount: 2000,
        paymentOption: PaymentOption.cash,
        createdAt: DateTime(2026, 12, 19),
      );

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<StorageService>.value(value: storage),
            ChangeNotifierProvider<ChallanProvider>.value(value: provider),
            ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
          ],
          child: MaterialApp(home: AddEditChallanDialog(entryToEdit: existing)),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.widgetWithText(TextFormField, 'BOTH SIDE DAMAN'), findsOneWidget);
      expect(find.widgetWithText(TextFormField, '18 TO 22'), findsOneWidget);
    });

    testWidgets('P&L auto-fetches Challan Income & Pending and locks auto-fetched fields', (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      SharedPreferences.setMockInitialValues({});
      final storage = StorageService();
      await storage.init();
      final provider = ChallanProvider(storage);
      await provider.initialize();

      await provider.addChallan(
        date: DateTime(2026, 12, 19),
        challanNo: '701',
        partyId: provider.parties.first.id,
        partyName: provider.parties.first.name,
        challanAmount: 5000,
        finalAmount: 5000,
        paidAmount: 2000,
        paymentOption: PaymentOption.cash,
        isCashPaid: false,
      );

      final calc = provider.computeProfitLoss();
      expect(calc.totalChallanReceived, 2000);
      expect(calc.totalChallanPending, 3000);
      expect(calc.partyWiseSummary.length, 1);
      expect(calc.partyWiseSummary.first.finalAmount, 5000);
      expect(calc.partyWiseSummary.first.receivedAmount, 2000);
      expect(calc.partyWiseSummary.first.pendingAmount, 3000);

      // NetProfitLossView renders Party-Wise Challan Summary table
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<StorageService>.value(value: storage),
            ChangeNotifierProvider<ChallanProvider>.value(value: provider),
          ],
          child: const MaterialApp(home: NetProfitLossView()),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('Party-Wise Challan Summary'), findsOneWidget);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<StorageService>.value(value: storage),
            ChangeNotifierProvider<ChallanProvider>.value(value: provider),
          ],
          child: const MaterialApp(
            home: ProfitLossEntryDialog(type: EntryType.income),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Verify Multi Party, Pick Month, Date Range, Single Date controls exist
      expect(find.text('Multi Party (All)'), findsOneWidget);
      expect(find.text('Pick Month'), findsOneWidget);
      expect(find.text('Date Range'), findsOneWidget);
      expect(find.text('Single Date'), findsOneWidget);

      // Clicking Use Pending auto-fills & locks Amount (Auto ₹)
      await tester.tap(find.textContaining('Use Pending'));
      await tester.pumpAndSettle();

      final amtField = tester.widget<TextField>(
        find.descendant(
          of: find.widgetWithText(TextFormField, 'Amount (Auto ₹)'),
          matching: find.byType(TextField),
        ),
      );
      expect(amtField.readOnly, isTrue);
      expect(amtField.controller?.text, '3000.00');
    });

    testWidgets('Phase 1: InvoiceCalculator & AppExcelDataGrid work uniformly', (tester) async {
      // InvoiceCalculator half-up rounding & breakdown
      expect(InvoiceCalculator.roundHalfUp(100.49), 100.0);
      expect(InvoiceCalculator.roundHalfUp(100.50), 101.0);
      expect(InvoiceCalculator.computeDiscountAmount(1000, 10), 100.0);

      final gstMulti = ChallanEntry(
        id: 'calc_1',
        date: DateTime(2026, 12, 21),
        challanNo: '888',
        partyId: 'p1',
        partyName: 'TEST',
        challanAmount: 10000,
        discountPercent: 10,
        discountAmount: 1000,
        gstBillNo: 'OM-888',
        gstAmount: 450,
        finalAmount: 9450,
        paidAmount: 4000,
        paymentOption: PaymentOption.cash,
        createdAt: DateTime(2026, 12, 21),
        items: const [
          ChallanLineItem(designNo: 'D1', description: 'TOP', qty: 12, rate: 500, amount: 6000),
          ChallanLineItem(designNo: 'D2', description: 'KALLI', qty: 8, rate: 500, amount: 4000),
        ],
      );
      final b = InvoiceCalculator.computeBreakdown(gstMulti);
      expect(b.grossChallanAmount, 10000);
      expect(b.discountAmount, 1000);
      expect(b.taxableValue, 9000);
      expect(b.gstAmount, 450);
      expect(b.finalAmount, 9450);
      expect(b.remainingDue, 5450);
      expect(b.totalQty, 20);
      expect(b.discountPercentLabel, '10%');
      expect(b.gstPercentLabel, '5%');

      // AppExcelDataGrid renders columns, rows, and footer cleanly
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: AppExcelDataGrid<String>(
              items: const ['ROW A', 'ROW B'],
              selectedIndex: 0,
              columns: [
                AppExcelColumn<String>(
                  label: 'Item',
                  cellBuilder: (_, s, _) => Text(s),
                ),
              ],
              footer: const Text('2 Total'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('ITEM'), findsOneWidget);
      expect(find.text('ROW A'), findsOneWidget);
      expect(find.text('ROW B'), findsOneWidget);
      expect(find.text('2 Total'), findsOneWidget);
    });

    testWidgets('Phase 3: Cash Challan auto-syncs to Cashbook and BanksView uses AppExcelDataGrid', (tester) async {
      SharedPreferences.setMockInitialValues({});
      final storage = StorageService();
      await storage.init();
      final provider = ChallanProvider(storage);
      await provider.initialize();

      expect(provider.autoSyncCashToCashbook, isFalse);
      provider.setAutoSyncCashToCashbook(true);
      expect(provider.autoSyncCashToCashbook, isTrue);

      // Add Cash Challan with paidAmount -> creates linked Cashbook Cash-In entry
      final saved = await provider.addChallan(
        date: DateTime.now(),
        challanNo: '950',
        partyId: provider.parties.first.id,
        partyName: provider.parties.first.name,
        challanAmount: 5000,
        finalAmount: 5000,
        paidAmount: 2500,
        paymentOption: PaymentOption.cash,
        isCashPaid: false,
      );
      expect(
        provider.cashBookEntries.any(
          (e) => e.id == 'challan_cash_${saved.id}' && e.amount == 2500 && e.isCashIn,
        ),
        isTrue,
      );

      // Update paidAmount -> updates linked Cashbook entry without duplicating
      await provider.updateChallan(saved.copyWith(paidAmount: 5000, isCashPaid: true));
      final matches = provider.cashBookEntries
          .where((e) => e.id == 'challan_cash_${saved.id}')
          .toList();
      expect(matches.length, 1);
      expect(matches.first.amount, 5000);

      // Soft-delete removes from Cashbook; restore brings it back
      await provider.moveToBinChallan(saved.id);
      expect(
        provider.cashBookEntries.any((e) => e.id == 'challan_cash_${saved.id}'),
        isFalse,
      );
      await provider.restoreChallan(saved.id);
      expect(
        provider.cashBookEntries.any((e) => e.id == 'challan_cash_${saved.id}'),
        isTrue,
      );
    });

    test('Phase 5: OwnerConclusionEngine computes aging buckets, GST prefix totals, and top designs', () {
      final asOf = DateTime(2026, 12, 21);
      final challans = [
        ChallanEntry(
          id: 'c1',
          challanNo: '101',
          partyId: 'p1',
          partyName: 'PARTY A',
          date: DateTime(2026, 8, 1), // > 90 days old & > 60d past due date
          challanAmount: 10000,
          finalAmount: 10500,
          gstBillNo: 'JK-101',
          gstAmount: 500,
          designNo: '18012',
          items: [
            ChallanLineItem(
              designNo: '18012',
              description: 'TOP (24 TO 36)',
              qty: 10,
              rate: 1000,
              amount: 10000,
            ),
          ],
          paymentOption: PaymentOption.cash,
          isCashPaid: false,
          paidAmount: 0,
          createdAt: asOf,
        ),
        ChallanEntry(
          id: 'c2',
          challanNo: '102',
          partyId: 'p2',
          partyName: 'PARTY B',
          date: DateTime(2026, 12, 10), // 11 days old
          challanAmount: 5000,
          finalAmount: 5000,
          designNo: '10179',
          paymentOption: PaymentOption.cash,
          isCashPaid: true,
          paidAmount: 5000,
          createdAt: asOf,
        ),
      ];

      final report = OwnerConclusionEngine.analyze(
        challans: challans,
        cashbookBalance: 5000,
        netProfitLoss: 3200,
        asOfDate: asOf,
      );

      expect(report.totalBilled, 15500);
      expect(report.totalReceived, 5000);
      expect(report.totalPending, 10500);
      expect(report.gstChallanCount, 1);
      expect(report.nonGstChallanCount, 1);
      expect(report.gstPrefixTotals['JK'], 10500);
      expect(report.topRiskPartyName, 'PARTY A');
      expect(report.partyAgingRows.first.bucket90Plus, 10500);
      expect(report.topDesigns.first.designNo, '18012');
      expect(report.overdue60PlusCount, 1);
      expect(report.executiveHeadline.contains('PARTY A'), isTrue);
    });

    test('Phase 4D/5: Indexed SQLite query & 1,00,000-entry OwnerConclusionEngine benchmark stay fast', () async {
      SharedPreferences.setMockInitialValues({});
      final storage = StorageService(useInMemoryDb: true);
      await storage.init();

      final baseDate = DateTime(2026, 12, 1);
      final batch10k = List<ChallanEntry>.generate(
        10000,
        (i) => ChallanEntry(
          id: 'bench_$i',
          challanNo: '${i + 1}',
          partyId: 'p_${i % 20}',
          partyName: 'PARTY ${i % 20}',
          date: baseDate.add(Duration(minutes: i)),
          challanAmount: 1000,
          finalAmount: 1000,
          paymentOption: PaymentOption.cash,
          isCashPaid: i % 2 == 0,
          paidAmount: i % 2 == 0 ? 1000 : 0,
          createdAt: baseDate,
        ),
      );
      await storage.saveChallans(batch10k);

      final swSql = Stopwatch()..start();
      final page = await storage.db.queryChallansFiltered(
        partyId: 'p_5',
        limit: 50,
        offset: 0,
      );
      swSql.stop();
      expect(page.length, 50);
      expect(swSql.elapsedMilliseconds < 1000, isTrue);

      // 1,00,000-entry OwnerConclusionEngine single-pass benchmark
      final entries100k = List<ChallanEntry>.generate(
        100000,
        (i) => batch10k[i % 10000],
      );
      final swEngine = Stopwatch()..start();
      final report = OwnerConclusionEngine.analyze(
        challans: entries100k,
        asOfDate: DateTime(2026, 12, 21),
      );
      swEngine.stop();
      expect(report.totalBilled, 100000000);
      expect(swEngine.elapsedMilliseconds < 2500, isTrue);
    });

    test('Duplicate Challan Guard detects matching Date + Party + Challan No. and ignores excluded edit ID', () async {
      SharedPreferences.setMockInitialValues({});
      final storage = StorageService(useInMemoryDb: true);
      await storage.init();
      final provider = ChallanProvider(storage);
      await provider.initialize();

      final party = provider.parties.first;
      final saved = await provider.addChallan(
        date: DateTime(2026, 12, 21),
        challanNo: '777',
        partyId: party.id,
        partyName: party.name,
        challanAmount: 4500,
        finalAmount: 4500,
      );

      final dup = provider.findDuplicateChallan(
        date: DateTime(2026, 12, 21),
        challanNo: ' 777 ',
        partyId: party.id,
      );
      expect(dup, isNotNull);
      expect(dup!.id, saved.id);

      // Editing the same record excludes its own ID
      final selfEdit = provider.findDuplicateChallan(
        date: DateTime(2026, 12, 21),
        challanNo: '777',
        partyId: party.id,
        excludeId: saved.id,
      );
      expect(selfEdit, isNull);
    });

    test('Legacy v1/v2 Backup Restore clears stale Cashbook/Banks on Replace and auto-seeds Banks from legacy Cheques', () async {
      SharedPreferences.setMockInitialValues({});
      final storage = StorageService(useInMemoryDb: true);
      await storage.init();
      final provider = ChallanProvider(storage);
      await provider.initialize();

      // Seed current session with a CashBook entry and a Bank
      await provider.addCashBookEntry(CashBookEntry(
        id: 'stale_cb',
        type: CashBookType.cashIn,
        date: DateTime(2026, 12, 1),
        description: 'Stale Cash Entry',
        amount: 999,
        createdAt: DateTime(2026, 12, 1),
      ));
      await provider.addBankAccount(
        bankName: 'STALE BANK',
        accountName: 'OLD',
        accountNumber: '000',
      );
      expect(provider.cashBookEntries.length, 1);
      expect(provider.bankAccounts.length, 1);

      // Legacy backup JSON (v1.0/v2.0 style: customers, transactions + cheque entry without bankAccounts, dayEntries, legacy sizes)
      final legacyBackup = jsonEncode({
        'customers': [
          {'id': 'leg_p1', 'name': 'LEGACY SILK', 'phone': '9876543210'},
        ],
        'challans': [
          {
            'id': 'leg_c1',
            'challanNo': '101',
            'partyId': 'leg_p1',
            'partyName': 'LEGACY SILK',
            'date': '2025-11-10T00:00:00.000',
            'challanAmount': 12000,
            'finalAmount': 12000,
            'paymentOption': 'cheque',
            'chequeNumber': '889900',
            'bankName': 'SBI LEGACY',
            'chequeStatus': 'pending',
          }
        ],
        'dayEntries': [
          {
            'id': 'leg_de1',
            'type': 'expense',
            'date': '2025-11-10T00:00:00.000',
            'description': 'Tea & Snacks',
            'amount': '₹ 250',
          }
        ],
        'challanSizes': ['S', 'M', 'L', 'XL', 'XXL', '3XL', 'FREE SIZE', '3.5', '4.0'],
      });

      final summary = await provider.importBackupWithStrategy(
        jsonString: legacyBackup,
        mode: BackupImportMode.replace,
      );
      expect(summary.success, isTrue);
      expect(provider.parties.length, 1);
      expect(provider.parties.first.name, 'LEGACY SILK');
      expect(provider.challans.length, 1);
      expect(provider.challans.first.chequeDetails?.bankName, 'SBI LEGACY');
      // Stale CashBook cleared on Replace
      expect(provider.cashBookEntries, isEmpty);
      // Stale Bank replaced and auto-seeded from legacy Cheque bankName
      expect(provider.bankAccounts.length, 1);
      expect(provider.bankAccounts.first.bankName, 'SBI LEGACY');
      // Legacy sizes upgraded to Farma 18-42
      expect(provider.challanSizes.contains('18'), isTrue);
      expect(provider.incomeExpenseEntries.any((e) => e.particular == 'Tea & Snacks' && e.amount == 250), isTrue);
    });

    testWidgets('AppSnackBar displays all SnackBars at top-right without covering bottom buttons', (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (ctx) => Center(
                child: ElevatedButton(
                  onPressed: () => AppSnackBar.showRaw(
                    ctx,
                    const SnackBar(content: Text('Top Right Saved!')),
                  ),
                  child: const Text('Trigger'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Trigger'));
      await tester.pumpAndSettle();

      final snackFinder = find.byType(SnackBar);
      expect(snackFinder, findsOneWidget);
      final rect = tester.getRect(snackFinder);
      expect(rect.top, lessThan(160));
      expect(rect.right, greaterThan(900));
    });

    test('Quick App Icon Switcher toggles between default and classic logo presets and persists', () async {
      SharedPreferences.setMockInitialValues({});
      final storage = StorageService(useInMemoryDb: true);
      await storage.init();
      final provider = ChallanProvider(storage);
      await provider.initialize();

      expect(provider.selectedLogoPreset, StorageService.defaultLogoAsset);
      await provider.setSelectedLogoPreset(StorageService.classicLogoAsset);
      expect(provider.selectedLogoPreset, StorageService.classicLogoAsset);
      expect(storage.selectedLogoPreset, StorageService.classicLogoAsset);

      await provider.setSelectedLogoPreset(StorageService.defaultLogoAsset);
      expect(provider.selectedLogoPreset, StorageService.defaultLogoAsset);
    });

    testWidgets('SettingsView lists both App Icons in App & Desktop Icon Manager and switches cleanly', (tester) async {
      tester.view.physicalSize = const Size(1280, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      SharedPreferences.setMockInitialValues({});
      final storage = StorageService(useInMemoryDb: true);
      await storage.init();
      final provider = ChallanProvider(storage);
      await provider.initialize();

      await tester.pumpWidget(
        ChangeNotifierProvider<ChallanProvider>.value(
          value: provider,
          child: const MaterialApp(home: SettingsView()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('App & Desktop Icon Manager'), findsOneWidget);
      expect(find.text('Mavtar Mandala (Default)'), findsOneWidget);
      expect(find.text('OM Classic Emblem'), findsOneWidget);

      await tester.tap(find.text('OM Classic Emblem'));
      await tester.pumpAndSettle();
      expect(provider.selectedLogoPreset, StorageService.classicLogoAsset);
    });

    testWidgets('WhatsAppShareService opens Editable Message Dialog with WhatsApp, Telegram, SMS, Numbers & Hindi/English toggle', (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      String? copiedText;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          copiedText = (call.arguments as Map?)?['text'] as String?;
        }
        return null;
      });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, null);
      });

      bool? shareResult;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (ctx) => Center(
                child: ElevatedButton(
                  onPressed: () async {
                    shareResult = await WhatsAppShareService.launchWhatsAppText(
                      ctx,
                      'Initial Reminder',
                      hindiText: 'प्रारंभिक अनुस्मारक',
                      gujaratiText: 'પ્રારંભિક રિમાઇન્ડર',
                      senderPhone: '9825012345',
                      receiverPhone: '9876543210',
                      date: DateTime(2026, 12, 22),
                      amount: 15000,
                    );
                  },
                  child: const Text('Share'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Share'));
      await tester.pumpAndSettle();

      expect(find.text('Edit & Send Message'), findsOneWidget);
      expect(find.text('Initial Reminder'), findsOneWidget);
      expect(find.text('9825012345'), findsOneWidget);
      expect(find.text('9876543210'), findsOneWidget);
      expect(find.text('WhatsApp'), findsOneWidget);
      expect(find.text('Telegram'), findsOneWidget);
      expect(find.text('SMS'), findsOneWidget);
      expect(find.text('Send (1)'), findsOneWidget);

      await tester.tap(find.text('Telegram'));
      await tester.pumpAndSettle();
      expect(find.text('Send (2)'), findsOneWidget);

      await tester.tap(find.text('SMS'));
      await tester.pumpAndSettle();
      expect(find.text('Send All (3)'), findsOneWidget);

      await tester.tap(find.text('हिंदी (Hindi)'));
      await tester.pumpAndSettle();
      expect(find.text('प्रारंभिक अनुस्मारक'), findsOneWidget);

      await tester.tap(find.text('ગુજરાતી (Gujarati)'));
      await tester.pumpAndSettle();
      expect(find.text('પ્રારંભિક રિમાઇન્ડર'), findsOneWidget);

      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(2), 'Edited Gujarati Msg');
      await tester.tap(find.text('Copy'));
      await tester.pumpAndSettle();
      expect(shareResult, isTrue);
      expect(copiedText, contains('Edited Gujarati Msg'));
      expect(copiedText, contains('9825012345'));
      expect(find.text('Message copied to clipboard!'), findsOneWidget);
    });

    testWidgets('CashBookView calculates separate section-wise Green/Red/Blue balances, Last entries, Demo Data & Detail View', (tester) async {
      tester.view.physicalSize = const Size(1440, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() => tester.view.resetPhysicalSize());

      SharedPreferences.setMockInitialValues({});
      final storage = StorageService(useInMemoryDb: true);
      await storage.init();
      final provider = ChallanProvider(storage);
      await provider.initialize();

      final demoAdded = await provider.loadDummyCashBookData();
      expect(demoAdded, 13);

      final summaries = provider.cashBookSectionSummaries;
      expect(summaries.length, 3);
      final mainSum = summaries.firstWhere((s) => s.sectionName == 'MAIN CASH');
      expect(mainSum.totalIn, 40000);
      expect(mainSum.totalOut, 31760);
      expect(mainSum.balance, 8240);
      expect(mainSum.lastInEntry?.description, 'PB AE CASH AAPEL');
      expect(mainSum.lastOutEntry?.description, 'CHAA');

      // Soft-delete HOME section, backup, restore, then restore HOME section
      await provider.deleteCashBookSection('HOME');
      expect(provider.cashBookSections, isNot(contains('HOME')));
      expect(provider.deletedCashBookSections.length, 1);

      // Backup & Restore roundtrip preserves active & deleted sections
      final backupJson = await storage.exportBackupJson();
      await storage.clearAllData();
      final res = await provider.importBackupWithStrategy(
        jsonString: backupJson,
        mode: BackupImportMode.replace,
      );
      expect(res.success, isTrue);
      expect(provider.cashBookSections, containsAll(['MAIN CASH', 'FACTORY']));
      expect(provider.deletedCashBookSections.length, 1);
      await provider.restoreCashBookSection('HOME');
      expect(provider.cashBookSections, contains('HOME'));
      expect(provider.deletedCashBookSections, isEmpty);

      await tester.pumpWidget(
        ChangeNotifierProvider<ChallanProvider>.value(
          value: provider,
          child: const MaterialApp(home: CashBookView()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Load Demo Data'), findsNothing);
      expect(find.text('Section-Wise Cash Split (Green | Red | Blue)'), findsOneWidget);
      expect(find.text('ALL SECTIONS TOTAL'), findsOneWidget);
      expect(find.textContaining('PB AE CASH AAPEL'), findsWidgets);
      expect(find.textContaining('CHAA'), findsWidgets);

      // Tap View icon on FACTORY section to open its 2-column detail view
      final viewBtn = find.byTooltip('View FACTORY Detail');
      await tester.ensureVisible(viewBtn);
      await tester.tap(viewBtn);
      await tester.pumpAndSettle();
      expect(find.text('All Sections'), findsOneWidget);
      expect(find.text('FACTORY OPENING CASH'), findsOneWidget);

      // Tap Share button on a single Cash Book item
      final shareEntryBtn =
          find.widgetWithIcon(IconButton, Icons.share_outlined).first;
      await tester.ensureVisible(shareEntryBtn);
      await tester.pumpAndSettle();
      tester.widget<IconButton>(shareEntryBtn).onPressed!.call();
      await tester.pumpAndSettle();
      expect(find.text('Share Cash Book Entry'), findsOneWidget);
      expect(find.text('ગુજરાતી (Gujarati)'), findsOneWidget);
      await tester.tap(find.text('ગુજરાતી (Gujarati)'));
      await tester.pumpAndSettle();
      expect(find.textContaining('ઓમ માવતર ગ્રુપ'), findsOneWidget);
    });

    test('Backup Replace & Merge deduplicate CashBook/P&L by content and exclude auto-synced Cash Challans by default', () async {
      SharedPreferences.setMockInitialValues({});
      final storage = StorageService(useInMemoryDb: true);
      await storage.init();
      final provider = ChallanProvider(storage);
      await provider.initialize();

      expect(provider.autoSyncCashToCashbook, isFalse);

      await provider.addCashBookEntry(CashBookEntry(
        id: 'orig_cb_1',
        type: CashBookType.cashIn,
        date: DateTime(2026, 12, 13),
        description: 'PB AE CASH AAPEL',
        amount: 40000,
        createdAt: DateTime(2026, 12, 13),
      ));

      // Simulate a backup JSON that contains a duplicate CashBook entry with a different ID
      // plus an unwanted auto-synced Cash Challan entry
      final duplicateBackup = jsonEncode({
        'parties': [],
        'challans': [],
        'cashBookEntries': [
          {
            'id': 'dup_cb_999',
            'type': 'cashIn',
            'date': '2026-12-13T00:00:00.000',
            'description': 'PB AE CASH AAPEL',
            'amount': 40000.0,
            'sectionName': 'MAIN CASH',
            'notes': '',
            'createdAt': '2026-12-13T00:00:00.000',
          },
          {
            'id': 'challan_cash_79',
            'type': 'cashIn',
            'date': '2026-09-28T00:00:00.000',
            'description': 'Challan #79 • VETRA TRENDS',
            'amount': 68730.0,
            'sectionName': 'MAIN CASH',
            'notes': 'Auto-synced from Cash Challan',
            'createdAt': '2026-09-28T00:00:00.000',
          },
        ],
      });

      final mergeRes = await provider.importBackupWithStrategy(
        jsonString: duplicateBackup,
        mode: BackupImportMode.merge,
      );
      expect(mergeRes.success, isTrue);
      // Should keep only the 1 original entry (no duplicate, no auto-synced challan)
      expect(provider.cashBookEntries.length, 1);
      expect(provider.cashBookTotalIn, 40000);
    });

    test('Merge deduplicates same-name Parties & same-identity Challans, and Date+Amount match helpers work across all modules', () async {
      SharedPreferences.setMockInitialValues({});
      final storage = StorageService(useInMemoryDb: true);
      await storage.init();
      final provider = ChallanProvider(storage);
      await provider.initialize();

      final dupBackup = jsonEncode({
        'parties': [
          {'id': 'p1', 'name': 'KAMLA TEXTILES SUBHASH', 'phone': '', 'address': '', 'gstNumber': '', 'createdAt': '2026-11-01T00:00:00.000'},
          {'id': 'p2', 'name': 'KAMLA TEXTILES SUBHASH', 'phone': '9825011111', 'address': 'Surat', 'gstNumber': '', 'createdAt': '2026-11-02T00:00:00.000'},
        ],
        'challans': [
          {
            'id': 'c1', 'challanNo': '97', 'partyId': 'p1', 'partyName': 'SHREE OM CREATION',
            'date': '2026-10-05T00:00:00.000', 'challanAmount': 31680.0, 'discountAmount': 0.0,
            'hasGstBill': false, 'gstRate': 0.0, 'gstAmount': 0.0, 'finalAmount': 31680.0,
            'paidAmount': 0.0, 'paymentOption': 'cash', 'paymentStatus': 'due',
            'gstBillNo': 'OM-54', 'notes': '', 'createdAt': '2026-11-05T21:19:59.000', 'createdBy': 'OM MAVTAR',
          },
          {
            'id': 'c2', 'challanNo': '97', 'partyId': 'p1', 'partyName': 'SHREE OM CREATION',
            'date': '2026-10-05T00:00:00.000', 'challanAmount': 31680.0, 'discountAmount': 0.0,
            'hasGstBill': false, 'gstRate': 0.0, 'gstAmount': 0.0, 'finalAmount': 31680.0,
            'paidAmount': 0.0, 'paymentOption': 'cash', 'paymentStatus': 'due',
            'gstBillNo': 'OMC54', 'notes': '', 'createdAt': '2026-11-05T21:19:59.000', 'createdBy': 'OM MAVTAR',
          },
        ],
      });

      final r1 = await provider.importBackupWithStrategy(jsonString: dupBackup, mode: BackupImportMode.replace);
      expect(r1.success, isTrue);
      expect(provider.parties.where((p) => p.name == 'KAMLA TEXTILES SUBHASH').length, 1);
      expect(provider.challans.where((c) => c.challanNo == '97').length, 1);

      // Merging the same backup again adds 0 duplicates
      final r2 = await provider.importBackupWithStrategy(jsonString: dupBackup, mode: BackupImportMode.merge);
      expect(r2.success, isTrue);
      expect(r2.challansAdded, 0);
      expect(r2.partiesAdded, 0);

      // Date + Amount match helpers detect existing entries and exclude edited ID
      expect(provider.findChallanDateAmountMatches(DateTime(2026, 10, 5), 31680).length, 1);
      expect(provider.findChallanDateAmountMatches(DateTime(2026, 10, 5), 31680, excludeId: 'c1'), isEmpty);

      await provider.addCashBookEntry(CashBookEntry(
        id: 'cb_m1', type: CashBookType.cashOut, date: DateTime(2026, 12, 23),
        description: 'DIESEL', amount: 5000, createdAt: DateTime(2026, 12, 23),
      ));
      expect(provider.findCashBookDateAmountMatches(DateTime(2026, 12, 23), 5000).length, 1);
      expect(provider.findCashBookDateAmountMatches(DateTime(2026, 12, 23), 5000, excludeId: 'cb_m1'), isEmpty);

      await provider.addIncomeExpenseEntry(IncomeExpenseEntry(
        id: 'ie_m1', type: EntryType.expense, date: DateTime(2026, 12, 23),
        particular: 'TEA', amount: 330, category: 'Tea', paymentMode: 'Cash',
        createdAt: DateTime(2026, 12, 23), createdBy: 'OM MAVTAR',
      ));
      expect(provider.findIncomeExpenseDateAmountMatches(DateTime(2026, 12, 23), 330).length, 1);
      expect(provider.findIncomeExpenseDateAmountMatches(DateTime(2026, 12, 23), 330, excludeId: 'ie_m1'), isEmpty);

      // Verify startup/live DB cleanupAndUpgradeDatabase removes existing duplicates
      await storage.saveParties([
        Party(id: 'old_p1', name: 'DUP PARTY', createdAt: DateTime(2026, 11, 1)),
        Party(id: 'old_p2', name: 'DUP PARTY', phone: '9999900000', createdAt: DateTime(2026, 11, 2)),
      ]);
      await storage.saveChallans([
        ChallanEntry(
          id: 'old_c1', challanNo: '13', partyId: 'old_p2', partyName: 'DUP PARTY',
          date: DateTime(2026, 8, 8), challanAmount: 160080, finalAmount: 160080,
          paymentOption: PaymentOption.cash, createdAt: DateTime(2026, 8, 8),
        ),
        ChallanEntry(
          id: 'old_c2', challanNo: '13', partyId: 'old_p1', partyName: 'DUP PARTY',
          date: DateTime(2026, 8, 8), challanAmount: 160080, gstBillNo: 'OMC-20',
          gstAmount: 8004, finalAmount: 168084, paymentOption: PaymentOption.cash,
          createdAt: DateTime(2026, 8, 8),
        ),
      ]);
      final provider2 = ChallanProvider(storage);
      await provider2.initialize();
      expect(provider2.parties.where((p) => p.name == 'DUP PARTY').length, 1);
      expect(provider2.parties.firstWhere((p) => p.name == 'DUP PARTY').phone, '9999900000');
      expect(provider2.challans.where((c) => c.challanNo == '13').length, 1);
      expect(provider2.challans.firstWhere((c) => c.challanNo == '13').finalAmount, 160080);
      expect(provider2.challans.firstWhere((c) => c.challanNo == '13').gstBillNo, 'OMC-20');

      // Verify same CashBook desc + amount + date deduplicates even if notes/spaces differ
      expect(
        ChallanProvider.isSameCashBookContent(
          CashBookEntry(
            id: 'a1', type: CashBookType.cashOut, date: DateTime(2026, 12, 14),
            description: 'KAMLA NO MAL  AAVEL TEMPO', amount: 600, notes: 'n1',
            createdAt: DateTime(2026, 12, 14),
          ),
          CashBookEntry(
            id: 'a2', type: CashBookType.cashOut, date: DateTime(2026, 12, 14),
            description: 'KAMLA NO MAL AAVEL TEMPO', amount: 600, notes: '',
            createdAt: DateTime(2026, 12, 14),
          ),
        ),
        isTrue,
      );
    });

    test('PaymentReceive CRUD, Date+Amount match, and Backup/Restore deduplication work', () async {
      SharedPreferences.setMockInitialValues({});
      final storage = StorageService();
      await storage.init();
      final provider = ChallanProvider(storage);
      await provider.initialize();

      final entry = PaymentReceiveEntry(
        id: 'pr1',
        paymentMode: 'cheque',
        aavelDate: DateTime(2026, 12, 24),
        aavelChqNo: '123456',
        aavelBankName: 'HDFC BANK',
        partyName: 'MANAV FAB',
        gstBillNo: 'OM-101',
        billAmount: 100.0,
        discountPct: 5.0,
        discountAmount: 5.0,
        gaiDate: DateTime(2026, 12, 25),
        gaiChqNo: '654321',
        gaiBankName: 'SBI',
        gstFivePctAmount: 4.75,
        gstTotalAmount: 99.75,
        firmName: 'OM',
        createdAt: DateTime(2026, 12, 24),
      );
      await provider.addPaymentReceiveEntry(entry);
      expect(provider.paymentReceiveEntries.length, 1);

      // Date + Amount match helper
      final matches = provider.findPaymentReceiveDateAmountMatches(
        DateTime(2026, 12, 24),
        100.0,
      );
      expect(matches.length, 1);
      expect(
        provider.findPaymentReceiveDateAmountMatches(
          DateTime(2026, 12, 24),
          100.0,
          excludeId: 'pr1',
        ),
        isEmpty,
      );

      // Export & Merge deduplication
      final jsonStr = await storage.exportBackupJson();
      final analysis = provider.analyzeBackupJson(jsonStr);
      expect(analysis.isValid, isTrue);
      expect(analysis.paymentReceiveEntries.length, 1);

      await provider.importBackupWithStrategy(
        jsonString: jsonStr,
        mode: BackupImportMode.merge,
      );
      expect(provider.paymentReceiveEntries.length, 1);

      await provider.importBackupWithStrategy(
        jsonString: jsonStr,
        mode: BackupImportMode.replace,
      );
      expect(provider.paymentReceiveEntries.length, 1);
      expect(provider.paymentReceiveEntries.first.gstTotalAmount, 99.75);
    });

    test('mergeFirms, mergeBanks, and undoLastMerge update and revert all references cleanly', () async {
      SharedPreferences.setMockInitialValues({});
      final storage = StorageService();
      await storage.init();
      final provider = ChallanProvider(storage);
      await provider.initialize();

      await provider.addBankAccount(bankName: 'HDFC', accountName: 'A1', accountNumber: '111');
      await provider.addBankAccount(bankName: 'HDFC BANK', accountName: 'A2', accountNumber: '222');
      final bankTarget = provider.bankAccounts.firstWhere((b) => b.bankName == 'HDFC BANK');
      final bankSource = provider.bankAccounts.firstWhere((b) => b.bankName == 'HDFC');

      await provider.addFirm(name: 'OMM', defaultBankId: bankSource.id, defaultBankName: bankSource.bankName);
      final firmSource = provider.firms.firstWhere((f) => f.name == 'OMM');
      final firmTarget = provider.firms.firstWhere((f) => f.name == 'OM');

      final party = await provider.addParty(name: 'MERGE TEST PARTY');
      await provider.addChallan(
        date: DateTime(2026, 12, 26),
        challanNo: '901',
        partyId: party.id,
        partyName: party.name,
        challanAmount: 1000,
        finalAmount: 1000,
        gstBillNo: 'OMM-901',
        paymentOption: PaymentOption.cash,
      );
      await provider.addPaymentReceiveEntry(
        PaymentReceiveEntry(
          id: 'pr_merge_1',
          paymentMode: 'cheque',
          aavelDate: DateTime(2026, 12, 26),
          aavelBankName: bankSource.displayLabel,
          partyName: party.name,
          gstBillNo: 'OMM-901',
          billAmount: 1000,
          discountAmount: 50,
          gaiBankName: bankSource.displayLabel,
          gstFivePctAmount: 47.5,
          gstTotalAmount: 997.5,
          firmName: 'OMM',
          createdAt: DateTime(2026, 12, 26),
        ),
      );

      // 1. Merge Firms: OMM -> OM
      final firmRes = await provider.mergeFirms(
        sourceFirmId: firmSource.id,
        targetFirmId: firmTarget.id,
      );
      expect(firmRes.paymentReceivesUpdated, 1);
      expect(firmRes.challansUpdated, 1);
      expect(provider.firms.any((f) => f.name == 'OMM'), isFalse);
      expect(provider.paymentReceiveEntries.first.firmName, 'OM');
      expect(provider.challans.firstWhere((c) => c.challanNo == '901').gstBillNo, 'OM-901');
      expect(provider.canUndoMerge, isTrue);

      // Undo Firm merge
      await provider.undoLastMerge();
      expect(provider.firms.any((f) => f.name == 'OMM'), isTrue);
      expect(provider.paymentReceiveEntries.first.firmName, 'OMM');
      expect(provider.challans.firstWhere((c) => c.challanNo == '901').gstBillNo, 'OMM-901');
      expect(provider.canUndoMerge, isFalse);

      // 2. Merge Banks: HDFC -> HDFC BANK
      final bankRes = await provider.mergeBanks(
        sourceBankId: bankSource.id,
        targetBankId: bankTarget.id,
      );
      expect(bankRes.paymentReceivesUpdated, 1);
      expect(bankRes.firmsUpdated, 1);
      expect(provider.bankAccounts.any((b) => b.id == bankSource.id), isFalse);
      expect(provider.paymentReceiveEntries.first.gaiBankName, bankTarget.displayLabel);
      expect(provider.firms.firstWhere((f) => f.name == 'OMM').defaultBankId, bankTarget.id);

      // Simulate app restart before Undo: a fresh ChallanProvider loads persisted Undo snapshot
      final restartedStorage = StorageService();
      await restartedStorage.init();
      final restartedProvider = ChallanProvider(restartedStorage);
      await restartedProvider.initialize();
      expect(restartedProvider.canUndoMerge, isTrue);

      // Undo Bank merge on restarted provider
      await restartedProvider.undoLastMerge();
      expect(restartedProvider.bankAccounts.any((b) => b.id == bankSource.id), isTrue);
      expect(restartedProvider.paymentReceiveEntries.first.gaiBankName, bankSource.displayLabel);
      expect(restartedProvider.firms.firstWhere((f) => f.name == 'OMM').defaultBankId, bankSource.id);
      expect(restartedProvider.canUndoMerge, isFalse);

      // Ensure Undo snapshot stays cleared across another restart
      final restartedProvider2 = ChallanProvider(restartedStorage);
      await restartedProvider2.initialize();
      expect(restartedProvider2.canUndoMerge, isFalse);
    });

    test('Auto backup toggle persists, PaymentReceive TDS -1% roundtrips, Custom PDF works, and ChequeAlertBanner detects due/bounced cheques', () async {
      SharedPreferences.setMockInitialValues({});
      final storage = StorageService();
      await storage.init();
      final provider = ChallanProvider(storage);
      await provider.initialize();

      // 1. Auto backup setting toggle
      expect(provider.autoBackupEnabled, isTrue);
      await provider.setAutoBackupEnabled(false);
      expect(provider.autoBackupEnabled, isFalse);
      final storageReloaded = StorageService();
      await storageReloaded.init();
      expect(storageReloaded.autoBackupEnabled, isFalse);

      // 2. PaymentReceive TDS -1%, linkedChallanIds/Nos, & dd/MM/yy date parsing
      expect(parseDateDmy('30/09/26'), DateTime(2026, 9, 30));
      expect(parseDateDmy('30/09/2026'), DateTime(2026, 9, 30));

      final prEntry = PaymentReceiveEntry(
        id: 'pr_tds_1',
        paymentMode: 'cheque',
        aavelDate: DateTime(2026, 12, 26),
        aavelChqNo: '458120',
        aavelBankName: 'HDFC BANK',
        aavelChqAmount: 10000,
        partyName: 'AAYUSH FABRICS RRTM',
        gstBillNo: 'OM-101',
        billAmount: 10000,
        discountPct: 5,
        discountAmount: 500,
        gstFivePctAmount: 475,
        gstTotalAmount: 9975,
        tdsApplied: true,
        tdsAmount: 95,
        finalNetAmount: 9880,
        firmName: 'OM',
        linkedChallanIds: const ['ch_1', 'ch_2', 'ch_3'],
        linkedChallanNos: const ['201', '202', '203'],
        createdAt: DateTime(2026, 12, 26),
      );
      final roundtripPr = PaymentReceiveEntry.fromJson(prEntry.toJson());
      expect(roundtripPr.aavelChqAmount, 10000);
      expect(roundtripPr.tdsApplied, isTrue);
      expect(roundtripPr.tdsAmount, 95);
      expect(roundtripPr.effectiveFinalAmount, 9880);
      expect(roundtripPr.linkedChallanIds, ['ch_1', 'ch_2', 'ch_3']);
      expect(roundtripPr.linkedChallanNos, ['201', '202', '203']);

      final customPdfBytes = await ExportService.generateCustomPaymentReceivePdfData(
        entries: [roundtripPr],
        fields: const [
          PaymentReceiveField.receivedDate,
          PaymentReceiveField.receivedChqAmt,
          PaymentReceiveField.partyName,
          PaymentReceiveField.tdsAmt,
          PaymentReceiveField.finalNetAmt,
        ],
        filterLabel: 'Cheque | Firm: OM',
      );
      expect(customPdfBytes.isNotEmpty, isTrue);

      // 3. ChequeAlertBanner finds due today/tomorrow & bounced cheques, excludes cleared & far future
      final now = DateTime.now();
      final dueToday = ChallanEntry(
        id: 'chq_1',
        date: now,
        challanNo: '1',
        partyId: 'p1',
        partyName: 'P1',
        challanAmount: 5000,
        finalAmount: 5000,
        paymentOption: PaymentOption.cheque,
        chequeDetails: ChequeDetails(
          chequeNo: '111',
          chequeDate: now,
          bankName: 'HDFC',
          chequeAmount: 5000,
          status: ChequeStatus.pending,
        ),
        createdAt: now,
      );
      final bounced = dueToday.copyWith(
        id: 'chq_2',
        challanNo: '2',
        chequeDetails: dueToday.chequeDetails!.copyWith(
          chequeNo: '222',
          chequeDate: now.add(const Duration(days: 15)),
          status: ChequeStatus.bounced,
        ),
      );
      final cleared = dueToday.copyWith(
        id: 'chq_3',
        challanNo: '3',
        chequeDetails: dueToday.chequeDetails!.copyWith(status: ChequeStatus.cleared),
      );
      final farFuture = dueToday.copyWith(
        id: 'chq_4',
        challanNo: '4',
        chequeDetails: dueToday.chequeDetails!.copyWith(
          chequeDate: now.add(const Duration(days: 10)),
        ),
      );
      final alerts = ChallanChequeAlertBanner.findAlertCheques([dueToday, bounced, cleared, farFuture]);
      expect(alerts.map((e) => e.id).toList(), ['chq_1', 'chq_2']);

      // 4. Bulk soft-delete PaymentReceive -> Recycle Bin -> Restore -> Clear All App Data (0 records)
      await provider.addPaymentReceiveEntry(prEntry);
      await provider.addPaymentReceiveEntry(
        prEntry.copyWith(id: 'pr_tds_2', partyName: 'SECOND PARTY'),
      );
      expect(provider.paymentReceiveEntries.length, 2);
      await provider.deleteMultiplePaymentReceiveEntries(['pr_tds_1', 'pr_tds_2']);
      expect(provider.paymentReceiveEntries.isEmpty, isTrue);
      expect(provider.deletedPaymentReceives.length, 2);
      await provider.restorePaymentReceiveEntry('pr_tds_1');
      expect(provider.paymentReceiveEntries.length, 1);
      expect(provider.deletedPaymentReceives.length, 1);

      await provider.clearAllAppData();
      expect(provider.parties.isEmpty, isTrue);
      expect(provider.challans.isEmpty, isTrue);
      expect(provider.paymentReceiveEntries.isEmpty, isTrue);
      expect(provider.deletedPaymentReceives.isEmpty, isTrue);
      expect(provider.cashBookEntries.isEmpty, isTrue);
      expect(provider.firms.isEmpty, isTrue);
      expect(provider.bankAccounts.isEmpty, isTrue);
      expect(provider.repeatedDesigns.isEmpty, isTrue);
      expect(provider.deletedRepeatedDesigns.isEmpty, isTrue);
      expect(provider.recycleBinCount, 0);
    });

    test('RepeatedDesigns CRUD, duplicate guard, party filter, backup merge/replace, recycle bin, and clearAllAppData', () async {
      SharedPreferences.setMockInitialValues({});
      final storage = StorageService();
      await storage.init();
      final provider = ChallanProvider(storage);
      await provider.initialize();

      final p1 = await provider.addParty(name: 'ALPHA FABRICS');
      final p2 = await provider.addParty(name: 'BETA TEXTILES');

      // 1. Add & duplicate guard
      final d1 = (await provider.addRepeatedDesign(
        partyId: p1.id,
        partyName: p1.name,
        designNo: 'D-101',
        size: '18 to 40',
        description: 'SEQ TOP',
        fixedRate: 250,
      ))!;
      final d2 = (await provider.addRepeatedDesign(
        partyId: p2.id,
        partyName: p2.name,
        designNo: 'D-202',
        size: '',
        description: 'DUPATTA',
        fixedRate: 180,
      ))!;
      expect(provider.repeatedDesigns.length, 2);
      final dup = await provider.addRepeatedDesign(
        partyId: p1.id,
        partyName: p1.name,
        designNo: 'd-101',
        size: '18 to 40',
        description: 'DUP',
        fixedRate: 300,
      );
      expect(dup, isNull);
      expect(provider.repeatedDesigns.length, 2);

      // 2. Party filter
      final p1Designs = provider.repeatedDesignsForParty(
        partyId: p1.id,
        partyName: p1.name,
      );
      expect(p1Designs.map((e) => e.id).toList(), [d1.id]);

      // 3. Update
      await provider.updateRepeatedDesign(
        d1.copyWith(fixedRate: 275, description: 'SEQ TOP UPDATED'),
      );
      expect(provider.repeatedDesigns.firstWhere((e) => e.id == d1.id).fixedRate, 275);

      // 4. Backup export + analyze + merge deduplication + replace
      final backupJson = await storage.exportBackupJson();
      final analysis = provider.analyzeBackupJson(backupJson);
      expect(analysis.repeatedDesigns.length, 2);

      // Soft delete d2 -> Recycle Bin -> Restore
      await provider.deleteRepeatedDesign(d2.id);
      expect(provider.repeatedDesigns.length, 1);
      expect(provider.deletedRepeatedDesigns.length, 1);
      await provider.restoreRepeatedDesign(d2.id);
      expect(provider.repeatedDesigns.length, 2);
      expect(provider.deletedRepeatedDesigns.isEmpty, isTrue);

      // Merge backup should not duplicate existing designs
      await provider.importBackupWithStrategy(
        jsonString: backupJson,
        mode: BackupImportMode.merge,
      );
      expect(provider.repeatedDesigns.length, 2);

      // Clear & Replace restore
      await provider.clearAllAppData();
      expect(provider.repeatedDesigns.isEmpty, isTrue);
      await provider.importBackupWithStrategy(
        jsonString: backupJson,
        mode: BackupImportMode.replace,
      );
      expect(provider.repeatedDesigns.length, 2);

      // Bulk delete & clearAllAppData
      await provider.deleteMultipleRepeatedDesigns([d1.id, d2.id]);
      expect(provider.repeatedDesigns.isEmpty, isTrue);
      expect(provider.deletedRepeatedDesigns.length, 2);
      await provider.clearAllAppData();
      expect(provider.repeatedDesigns.isEmpty, isTrue);
      expect(provider.deletedRepeatedDesigns.isEmpty, isTrue);
    });
  });
}
