import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:struk_bensin_eceran/models/multi_column.dart';
import 'package:struk_bensin_eceran/models/receipt_template.dart';
import 'package:struk_bensin_eceran/screens/preview_screen.dart';

void main() {
  testWidgets('Preview menampilkan RowOp sebagai baris Flutter', (tester) async {
    const template = ReceiptTemplate(
      elements: [
        MultiColumnElement(
          [
            RowColumn('Busa', weight: 2, align: ReceiptAlign.left),
            RowColumn('10.000', weight: 1, align: ReceiptAlign.right),
          ],
          bold: true,
          size: TextSize.wide,
        ),
      ],
    );

    await tester.pumpWidget(
      const MaterialApp(home: const PreviewScreen(template: template)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Busa'), findsOneWidget);
    expect(find.text('10.000'), findsOneWidget);
    expect(find.textContaining('[Row'), findsNothing);

    final row = tester.widget<Row>(find.byType(Row).first);
    final expanded = row.children.whereType<Expanded>().toList();
    expect(expanded.map((item) => item.flex).toList(), [8, 4]);

    final label = tester.widget<Text>(find.text('Busa'));
    expect(label.style?.fontSize, 18);
    expect(label.style?.fontWeight, FontWeight.bold);
  });
}