import 'package:flutter_test/flutter_test.dart';
import 'package:struk_bensin_eceran/models/multi_column.dart';
import 'package:struk_bensin_eceran/models/receipt_template.dart';
import 'package:struk_bensin_eceran/services/template_parser.dart';

void main() {
  test('JSON row mempertahankan bold per kolom', () {
    const template = ReceiptTemplate(
      elements: [
        MultiColumnElement([
          RowColumn('Busa', bold: true),
          RowColumn('10.000'),
        ]),
      ],
    );

    final json = template.toJson();
    final decoded = ReceiptTemplate.fromJson(json);

    expect(decoded.toJson(), json);
    final columns = (decoded.elements.first as MultiColumnElement).columns;
    expect(columns[0].bold, isTrue);
    expect(columns[1].bold, isFalse);
  });

  test('parser row mempertahankan bold per kolom dan bold baris', () {
    const template = ReceiptTemplate(
      elements: [
        MultiColumnElement([
          RowColumn('Busa', bold: true),
          RowColumn('10.000'),
        ], bold: true),
      ],
    );

    final row = const TemplateParser().parse(template, {}).single as RowOp;

    expect(row.bold, isTrue);
    expect(row.columns[0].bold, isTrue);
    expect(row.columns[1].bold, isFalse);
  });
}