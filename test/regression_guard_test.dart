import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:om_khatabook/models/cash_book_entry.dart';
import 'package:om_khatabook/models/challan_entry.dart';
import 'package:om_khatabook/providers/challan_provider.dart';
import 'package:om_khatabook/services/export_service.dart';
import 'package:om_khatabook/services/storage_service.dart';
import 'package:om_khatabook/utils/formatters.dart';
import 'package:om_khatabook/widgets/selectable_table_row.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Regression Guard: Keyboard Navigation & UI Scale', () {
    test('StorageService.uiScale clamps out-of-range values between 0.85 and 1.25', () async {
      SharedPreferences.setMockInitialValues({});
      final storage = StorageService();
      await storage.init();

      expect(storage.uiScale, 1.0);

      await storage.setUiScale(0.40);
      expect(storage.uiScale, 0.85);

      await storage.setUiScale(2.50);
      expect(storage.uiScale, 1.25);

      await storage.setUiScale(1.10);
      expect(storage.uiScale, 1.10);
    });

    testWidgets('KeyboardTableNavigator starts at index 0 when selectedIndex is null and supports PageUp/PageDown/Home/End/F2', (tester) async {
      int? selected;
      int? edited;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) {
                return KeyboardTableNavigator(
                  itemCount: 25,
                  selectedIndex: selected,
                  onSelectIndex: (idx) => setState(() => selected = idx),
                  onEditIndex: (idx) => edited = idx,
                  child: const SizedBox(width: 200, height: 200),
                );
              },
            ),
          ),
        ),
      );
      await tester.pump();

      // Up arrow when null should select first item (0), not last item
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
      await tester.pump();
      expect(selected, 0);

      // Down arrow advances 0 -> 1
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      expect(selected, 1);

      // PageDown jumps +10 (1 -> 11)
      await tester.sendKeyEvent(LogicalKeyboardKey.pageDown);
      await tester.pump();
      expect(selected, 11);

      // End jumps to last item (24)
      await tester.sendKeyEvent(LogicalKeyboardKey.end);
      await tester.pump();
      expect(selected, 24);

      // Home jumps to first item (0)
      await tester.sendKeyEvent(LogicalKeyboardKey.home);
      await tester.pump();
      expect(selected, 0);

      // F2 triggers edit on selected row (0)
      await tester.sendKeyEvent(LogicalKeyboardKey.f2);
      await tester.pump();
      expect(edited, 0);
    });

    testWidgets('SearchTableArrowWrapper navigates rows from search TextField and Escape clears', (tester) async {
      int? selected;
      bool cleared = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) {
                return SearchTableArrowWrapper(
                  itemCount: 5,
                  selectedIndex: selected,
                  onSelectIndex: (idx) => setState(() => selected = idx),
                  onClear: () => cleared = true,
                  child: const TextField(autofocus: true),
                );
              },
            ),
          ),
        ),
      );
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      expect(selected, 0);

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      expect(selected, 1);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      expect(cleared, isTrue);
    });

    testWidgets('SelectableTableRowBox inside horizontal + vertical SingleChildScrollView scrolls without error', (tester) async {
      int selected = 0;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              height: 200,
              child: SingleChildScrollView(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: StatefulBuilder(
                    builder: (context, setState) {
                      return Column(
                        children: [
                          ElevatedButton(
                            onPressed: () => setState(() => selected = 14),
                            child: const Text('Select 14'),
                          ),
                          ...List.generate(
                            15,
                            (i) => SelectableTableRowBox(
                              isSelected: selected == i,
                              baseColor: Colors.white,
                              child: SizedBox(width: 400, height: 40, child: Text('Row $i')),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Select 14'));
      await tester.pumpAndSettle();
      expect(find.text('Row 14'), findsOneWidget);
    });
  });

  group('Regression Guard v2.5.0+9: GST, Formatters, Cheque & Backup Compatibility', () {
    test('Formatters.numberToWords handles rounding rollover at .996 cleanly', () {
      expect(Formatters.numberToWords(10.996), 'Rupees Eleven Only');
      expect(Formatters.numberToWords(100.50), 'Rupees One Hundred and Fifty Paise Only');
    });

    test('ChallanEntry cheque constructor defaults paidAmount to 0 when pending', () {
      final entry = ChallanEntry(
        id: 'chk_1',
        date: DateTime(2026, 12, 13),
        challanNo: '201',
        partyId: 'p1',
        partyName: 'MANAV FAB',
        challanAmount: 10000,
        finalAmount: 10000,
        paymentOption: PaymentOption.cheque,
        chequeDetails: ChequeDetails(
          chequeDate: DateTime(2026, 12, 20),
          chequeNo: '123456',
          bankName: 'HDFC',
          chequeAmount: 10000,
          status: ChequeStatus.pending,
        ),
        createdAt: DateTime(2026, 12, 13),
      );
      expect(entry.paidAmount, 0.0);
      expect(entry.isFullyPaid, isFalse);
    });

    test('ExportService.generateSingleInvoicePdfData generates valid PDF for both legacy pre-GST and new GST-inclusive entries', () async {
      final legacyEntry = ChallanEntry(
        id: 'inv_old',
        date: DateTime(2026, 10, 1),
        challanNo: '101',
        partyId: 'p1',
        partyName: 'MANAV FAB',
        challanAmount: 10000,
        finalAmount: 10000,
        gstBillNo: 'JK-101',
        gstAmount: 500,
        paymentOption: PaymentOption.cash,
        isCashPaid: true,
        createdAt: DateTime(2026, 10, 1),
      );
      final newGstInclusiveEntry = ChallanEntry(
        id: 'inv_new',
        date: DateTime(2026, 12, 13),
        challanNo: '102',
        partyId: 'p1',
        partyName: 'MANAV FAB',
        challanAmount: 10000,
        finalAmount: 10500,
        gstBillNo: 'JK-102',
        gstAmount: 500,
        paymentOption: PaymentOption.cash,
        isCashPaid: true,
        createdAt: DateTime(2026, 12, 13),
      );
      final pdf1 = await ExportService.generateSingleInvoicePdfData(entry: legacyEntry);
      final pdf2 = await ExportService.generateSingleInvoicePdfData(entry: newGstInclusiveEntry);
      expect(pdf1.isNotEmpty, isTrue);
      expect(pdf2.isNotEmpty, isTrue);
    });

    test('StorageService skips malformed record without wiping valid data and imports legacy List-root JSON', () async {
      SharedPreferences.setMockInitialValues({
        'om_parties_v2': '[{"id":"p1","name":"VALID PARTY","createdAt":"2026-01-01T00:00:00.000"},"corrupt_item"]',
      });
      final storage = StorageService();
      await storage.init();

      final parties = await storage.loadParties();
      expect(parties.length, 1);
      expect(parties.first.name, 'VALID PARTY');

      // Legacy List-root backup import
      const legacyListJson = '[{"id":"c1","challanNo":"99","partyId":"p1","partyName":"VALID PARTY","date":"2026-01-01T00:00:00.000","challanAmount":5000,"finalAmount":5000,"paymentOption":"cash","isCashPaid":true,"createdAt":"2026-01-01T00:00:00.000"}]';
      final ok = await storage.importBackupJson(legacyListJson);
      expect(ok, isTrue);
      final challans = await storage.loadChallans();
      expect(challans.length, 1);
      expect(challans.first.challanNo, '99');
    });

    test('Cash Book (Rojmel) dynamically calculates Green In - Red Out balance, alert limit, and 2-column PDF', () async {
      SharedPreferences.setMockInitialValues({});
      final storage = StorageService();
      await storage.init();
      final provider = ChallanProvider(storage);
      await provider.initialize();

      await provider.addCashBookEntry(CashBookEntry(
        id: 'cb_1',
        type: CashBookType.cashIn,
        date: DateTime(2026, 7, 14),
        description: 'Het',
        amount: 5000,
        createdAt: DateTime(2026, 7, 14),
      ));
      await provider.addCashBookEntry(CashBookEntry(
        id: 'cb_2',
        type: CashBookType.cashOut,
        date: DateTime(2026, 7, 15),
        description: 'TEA',
        amount: 3000,
        createdAt: DateTime(2026, 7, 15),
      ));
      await provider.addCashBookEntry(CashBookEntry(
        id: 'cb_3',
        type: CashBookType.cashOut,
        date: DateTime(2026, 7, 16),
        description: 'Namkin',
        amount: 1500,
        createdAt: DateTime(2026, 7, 16),
      ));

      expect(provider.cashBookTotalIn, 5000.0);
      expect(provider.cashBookTotalOut, 4500.0);
      expect(provider.cashBookBalance, 500.0);
      expect(provider.isCashBookLowBalance, isFalse);

      await provider.setCashBookAlertLimit(600);
      expect(provider.isCashBookLowBalance, isTrue);

      final pdfBytes = await ExportService.generateCashBookPdfData(
        inEntries: provider.cashBookInEntries,
        outEntries: provider.cashBookOutEntries,
        totalIn: provider.cashBookTotalIn,
        totalOut: provider.cashBookTotalOut,
        balance: provider.cashBookBalance,
        alertLimit: provider.cashBookAlertLimit,
        isLowBalance: provider.isCashBookLowBalance,
      );
      expect(pdfBytes.isNotEmpty, isTrue);

      await provider.deleteCashBookEntry('cb_3');
      expect(provider.cashBookBalance, 2000.0);
      expect(provider.isCashBookLowBalance, isFalse);
    });
  });
}

