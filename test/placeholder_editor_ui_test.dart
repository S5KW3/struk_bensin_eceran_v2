import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:struk_bensin_eceran/models/receipt_template.dart';
import 'package:struk_bensin_eceran/widgets/template_element_editor_sheet.dart';

void main() {
  testWidgets('placeholder tanggal membuka pilihan format', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TemplateElementEditorSheet(
            element: const TextElement(''),
            onSaved: (_) {},
          ),
        ),
      ),
    );

    await tester.tap(find.widgetWithText(ActionChip, '{{dateTime}}'));
    await tester.pumpAndSettle();

    expect(find.text('dd/MM/yyyy'), findsOneWidget);
    expect(find.text('Rupiah (Rp)'), findsNothing);

    await tester.tap(find.text('dd/MM/yy'));
    await tester.pumpAndSettle();

    final field = tester.widget<TextField>(find.byType(TextField).first);
    expect(field.controller?.text, contains('{{dateTime|dd/MM/yy}}'));
  });

  testWidgets('placeholder harga membuka pilihan format Rupiah', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TemplateElementEditorSheet(
            element: const TextElement(''),
            onSaved: (_) {},
          ),
        ),
      ),
    );

    await tester.tap(find.widgetWithText(ActionChip, '{{amount}}'));
    await tester.pumpAndSettle();

    expect(find.text('Rupiah (Rp)'), findsOneWidget);

    await tester.tap(find.text('Rupiah (Rp)'));
    await tester.pumpAndSettle();

    final field = tester.widget<TextField>(find.byType(TextField).first);
    expect(field.controller?.text, contains('{{amount|currency}}'));
  });
}