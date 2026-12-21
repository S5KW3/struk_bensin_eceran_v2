import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:struk_bensin_eceran/models/multi_column.dart';
import 'package:struk_bensin_eceran/widgets/multi_column_editor_sheet.dart';
import 'package:struk_bensin_eceran/widgets/placeholder_picker.dart';

void main() {
  testWidgets('PlaceholderPicker menampilkan grup Utang / Pembayaran',
      (tester) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: PlaceholderPicker(controller: controller),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Utang / Pembayaran'), findsOneWidget);
    for (final placeholder in PlaceholderPicker.debtPlaceholders) {
      expect(
        find.widgetWithText(ActionChip, placeholder),
        findsOneWidget,
        reason: 'chip $placeholder hilang',
      );
    }
  });

  testWidgets('tap chip Utang menyisipkan token lengkap', (tester) async {
    for (final placeholder in PlaceholderPicker.debtPlaceholders) {
      final controller = TextEditingController(text: 'Nama: ');
      controller.selection = TextSelection.collapsed(offset: controller.text.length);
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: PlaceholderPicker(controller: controller),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(ActionChip, placeholder));
      await tester.pump();

      expect(controller.text, 'Nama: $placeholder');
    }
  });

  for (final columnCount in const [2, 3]) {
    testWidgets('grup Utang tersedia dan berfungsi di editor $columnCount kolom',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MultiColumnEditorSheet(
              columnCount: columnCount,
              onSaved: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      for (var column = 0; column < columnCount; column++) {
        final picker = find.byKey(ValueKey('placeholder-picker-$column'));
        expect(
          find.descendant(
            of: picker,
            matching: find.text('Utang / Pembayaran'),
          ),
          findsOneWidget,
          reason: 'grup Utang hilang di kolom ${column + 1}',
        );
        for (final placeholder in PlaceholderPicker.debtPlaceholders) {
          expect(
            find.descendant(
              of: picker,
              matching: find.widgetWithText(ActionChip, placeholder),
            ),
            findsOneWidget,
            reason: 'chip $placeholder hilang di kolom ${column + 1}',
          );
        }
      }

      await tester.tap(
        find.descendant(
          of: find.byKey(const ValueKey('placeholder-picker-0')),
          matching: find.widgetWithText(ActionChip, '{{customerName}}'),
        ),
      );
      await tester.pump();
      expect(
        tester.widget<TextField>(find.byType(TextField).at(0)).controller?.text,
        contains('{{customerName}}'),
      );

      final lastColumn = columnCount - 1;
      await tester.ensureVisible(
        find.byKey(ValueKey('placeholder-picker-$lastColumn')),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byKey(ValueKey('placeholder-picker-$lastColumn')),
          matching: find.widgetWithText(ActionChip, '{{amountDue|currency}}'),
        ),
      );
      await tester.pump();

      expect(
        tester
            .widget<TextField>(find.byType(TextField).at(lastColumn))
            .controller?.text,
        contains('{{amountDue|currency}}'),
      );
      expect(
        tester.widget<TextField>(find.byType(TextField).at(0)).controller?.text,
        contains('{{customerName}}'),
      );
    });
  }
}