import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:struk_bensin_eceran/models/receipt_template.dart';
import 'package:struk_bensin_eceran/screens/preview_screen.dart';

void main() {
  testWidgets('Preview menerapkan ukuran dan bold dari TextOp', (tester) async {
    const template = ReceiptTemplate(
      elements: [
        TextElement('Halo', size: TextSize.big, bold: true),
        TextElement('Normal', size: TextSize.wide, bold: false),
      ],
    );

    await tester.pumpWidget(
      const MaterialApp(home: const PreviewScreen(template: template)),
    );
    await tester.pumpAndSettle();

    final texts = tester
        .widgetList<Text>(find.byType(Text))
        .where((widget) =>
            widget.data != null &&
            (widget.data!.contains('Halo') || widget.data!.contains('Normal')))
        .toList();
    expect(texts, hasLength(2));

    final halo = texts.firstWhere((widget) => widget.data!.contains('Halo'));
    expect(halo.style?.fontSize, 24);
    expect(halo.style?.fontWeight, FontWeight.bold);

    final normal = texts.firstWhere((widget) => widget.data!.contains('Normal'));
    expect(normal.style?.fontSize, 18);
    expect(normal.style?.fontWeight, FontWeight.normal);
  });
}