import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:struk_bensin_eceran/models/receipt_template.dart';
import 'package:struk_bensin_eceran/widgets/image_element_editor_sheet.dart';

void main() {
  testWidgets('Edit Gambar menampilkan slider dan align', (tester) async {
    ImageElement? saved;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: ElevatedButton(
                onPressed: () => showModalBottomSheet<void>(
                  context: context,
                  isScrollControlled: true,
                  builder: (context) => SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: ImageElementEditorSheet(
                      element: const ImageElement(
                        '',
                        width: 120,
                        align: ReceiptAlign.left,
                      ),
                      onSaved: (value) => saved = value,
                    ),
                  ),
                ),
                child: const Text('Buka'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Buka'));
    await tester.pumpAndSettle();

    expect(find.byType(Slider), findsOneWidget);
    expect(find.widgetWithText(ChoiceChip, 'Kiri'), findsOneWidget);
    expect(find.widgetWithText(ChoiceChip, 'Tengah'), findsOneWidget);
    expect(find.widgetWithText(ChoiceChip, 'Kanan'), findsOneWidget);

    expect(tester.widget<Slider>(find.byType(Slider)).value, 120);

    await tester.drag(find.byType(Slider), const Offset(80, 0));
    await tester.pump();
    expect(tester.widget<Slider>(find.byType(Slider)).value, greaterThan(120));

    await tester.tap(find.widgetWithText(ChoiceChip, 'Kanan'));
    await tester.pump();
    expect(
      tester.widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'Kanan')).selected,
      isTrue,
    );

    await tester.ensureVisible(find.widgetWithText(FilledButton, 'Simpan'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Simpan'));
    await tester.pumpAndSettle();

    expect(saved, isNotNull);
    expect(saved!.width, greaterThan(120));
    expect(saved!.align, ReceiptAlign.right);
  });
}