import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:struk_bensin_eceran/models/receipt_template.dart';
import 'package:struk_bensin_eceran/widgets/signature_line_editor_sheet.dart';

void main() {
  testWidgets('form signature_line menyimpan label, subtitle, kondisi, width, dan align',
      (tester) async {
    SignatureLineElement? saved;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SignatureLineEditorSheet(
            element: SignatureLineElement('Tanda Tangan'),
            onSaved: (element) => saved = element as SignatureLineElement,
          ),
        ),
      ),
    );

    await tester.enterText(
      find.byType(TextFormField).at(0),
      'Tanda Tangan Utang',
    );
    await tester.enterText(
      find.byType(TextFormField).at(1),
      'Pelanggan',
    );
    await tester.tap(find.text('Hanya tampil belum lunas'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).at(2), '20');

    await tester.tap(find.text('Rata'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tengah'));
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(FilledButton, 'Simpan'));
    await tester.pumpAndSettle();

    expect(saved, isA<SignatureLineElement>());
    final element = saved!;
    expect(element.label, 'Tanda Tangan Utang');
    expect(element.subtitle, 'Pelanggan');
    expect(element.showOnlyWhenUnpaid, isTrue);
    expect(element.width, 20);
    expect(element.align, ReceiptAlign.center);
  });

  testWidgets('form signature_line menolak width tidak valid', (tester) async {
    SignatureLineElement? saved;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SignatureLineEditorSheet(
            element: SignatureLineElement('Tanda Tangan'),
            onSaved: (element) => saved = element as SignatureLineElement,
          ),
        ),
      ),
    );

    await tester.enterText(find.byType(TextFormField).at(2), '0');
    await tester.tap(find.widgetWithText(FilledButton, 'Simpan'));
    await tester.pumpAndSettle();

    expect(saved, isNull);
    expect(find.text('Harus angka bulat lebih dari 0.'), findsOneWidget);
  });
}