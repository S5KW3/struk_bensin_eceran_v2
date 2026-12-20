import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:struk_bensin_eceran/widgets/multi_column_editor_sheet.dart';

void main() {
  testWidgets('picker placeholder ada di setiap kolom 2 dan sisipkan ke kolom itu',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MultiColumnEditorSheet(
            columnCount: 2,
            onSaved: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('placeholder-picker-0')),
      findsOneWidget,
    );
    expect(
          find.byKey(const ValueKey('placeholder-picker-1')),
          findsOneWidget,
        );
        expect(find.textContaining('Untuk format tanggal dan jam'), findsNWidgets(2));

        for (final alias in const ['{{table}}', '{{cashier}}', '{{customer}}']) {
          expect(
            find.descendant(
              of: find.byKey(const ValueKey('placeholder-picker-0')),
              matching: find.widgetWithText(ActionChip, alias),
            ),
            findsOneWidget,
            reason: 'alias $alias hilang di kolom 1',
          );
          expect(
            find.descendant(
              of: find.byKey(const ValueKey('placeholder-picker-1')),
              matching: find.widgetWithText(ActionChip, alias),
            ),
            findsOneWidget,
            reason: 'alias $alias hilang di kolom 2',
          );
        }

        await tester.tap(
          find.descendant(
            of: find.byKey(const ValueKey('placeholder-picker-0')),
            matching: find.widgetWithText(ActionChip, '{{table}}'),
          ),
        );
        await tester.pump();

        expect(
          tester.widget<TextField>(find.byType(TextField).at(0)).controller?.text,
          contains('{{table}}'),
        );

    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey('placeholder-picker-0')),
        matching: find.widgetWithText(ActionChip, '{{dateTime}}'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('dd/MM/yy'));
    await tester.pumpAndSettle();

    final column0 = tester.widget<TextField>(find.byType(TextField).at(0));
    expect(column0.controller?.text, contains('{{dateTime|dd/MM/yy}}'));

    await tester.ensureVisible(
      find.byKey(const ValueKey('placeholder-picker-1')),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byKey(const ValueKey('placeholder-picker-1')),
        matching: find.widgetWithText(ActionChip, '{{amount}}'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rupiah (Rp)'));
    await tester.pumpAndSettle();

    final column1 = tester.widget<TextField>(find.byType(TextField).at(1));
    expect(column1.controller?.text, contains('{{amount|currency}}'));
    expect(
      tester.widget<TextField>(find.byType(TextField).at(0)).controller?.text,
      isNot(contains('{{amount')));
  });

  testWidgets('editor 3 kolom memuat pemilih placeholder untuk ketiga kolom',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MultiColumnEditorSheet(
            columnCount: 3,
            onSaved: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(const ValueKey('placeholder-picker-0')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('placeholder-picker-1')),
      findsOneWidget,
    );
    expect(
      find.byKey(const ValueKey('placeholder-picker-2')),
      findsOneWidget,
    );
    expect(find.textContaining('Untuk format tanggal dan jam'), findsNWidgets(3));

        for (final alias in const ['{{table}}', '{{cashier}}', '{{customer}}']) {
          for (final column in const [0, 1, 2]) {
            expect(
              find.descendant(
                of: find.byKey(ValueKey('placeholder-picker-$column')),
                matching: find.widgetWithText(ActionChip, alias),
              ),
              findsOneWidget,
              reason: 'alias $alias hilang di kolom ${column + 1}',
            );
          }
        }

        await tester.ensureVisible(
          find.byKey(const ValueKey('placeholder-picker-2')),
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.descendant(
            of: find.byKey(const ValueKey('placeholder-picker-2')),
            matching: find.widgetWithText(ActionChip, '{{customer}}'),
          ),
        );
        await tester.pump();

        expect(
                  tester.widget<TextField>(find.byType(TextField).at(2)).controller?.text,
                  contains('{{customer}}'),
                );
          );
            });
          }