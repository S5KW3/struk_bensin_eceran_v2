import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:struk_bensin_eceran/models/receipt_template.dart';
import 'package:struk_bensin_eceran/screens/preview_screen.dart';

void main() {
  testWidgets('PreviewScreen judul AppBar Preview Struk', (tester) async {
    const template = ReceiptTemplate(
      elements: [
        TextElement('Halo'),
      ],
    );

    await tester.pumpWidget(
      const MaterialApp(home: PreviewScreen(template: template)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Preview Struk'), findsOneWidget);
    expect(find.text('Preview Template'), findsNothing);
  });
}