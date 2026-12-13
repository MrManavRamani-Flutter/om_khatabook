import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:om_khatabook/services/storage_service.dart';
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
}

