import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:struk_bensin_eceran/models/multi_column.dart';
import 'package:struk_bensin_eceran/models/receipt_template.dart';
import 'package:struk_bensin_eceran/services/receipt_renderer.dart';
import 'package:struk_bensin_eceran/services/template_parser.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final tempDir = Directory.systemTemp.createTempSync('struk_row_test_');
  tearDownAll(() {
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  test('layout multi-kolom memakai tepat 12 unit', () {
    expect(
      MultiColumnLayout.widthsFor([
        const RowColumn('a', weight: 1),
        const RowColumn('b', weight: 1),
      ]),
      [6, 6],
    );
    expect(
      MultiColumnLayout.widthsFor([
        const RowColumn('a', weight: 1),
        const RowColumn('b', weight: 1),
        const RowColumn('c', weight: 1),
      ]),
      [4, 4, 4],
    );
    expect(
      MultiColumnLayout.widthsFor([
        const RowColumn('a', weight: 2),
        const RowColumn('b', weight: 1),
      ]),
      [8, 4],
    );
  });

  test('JSON row 2/3 kolom round-trip dengan align dan weight', () {
    const template = ReceiptTemplate(
      elements: [
        const MultiColumnElement([
          RowColumn('Busa', align: ReceiptAlign.center, weight: 2),
          RowColumn('10.000', align: ReceiptAlign.right, weight: 1),
        ]),
        const MultiColumnElement([
          RowColumn('Bensin', weight: 1),
          RowColumn('Aditif', weight: 1),
          RowColumn('1.000', align: ReceiptAlign.right, weight: 1),
        ]),
      ],
    );

    final json = template.toJson();
    final decoded = ReceiptTemplate.fromJson(json);

    expect(decoded.toJson(), json);
    expect(decoded.elements, hasLength(2));
    expect(decoded.elements.first, isA<MultiColumnElement>());
    expect((decoded.elements.first as MultiColumnElement).columns[0].align,
        ReceiptAlign.center);
    expect((decoded.elements.first as MultiColumnElement).columns[0].weight, 2);
  });

  test('parser row menghasilkan RowOp dengan kolom dan bobot', () {
    const template = ReceiptTemplate(
      elements: [
        const MultiColumnElement([
          RowColumn('Busa', align: ReceiptAlign.center, weight: 2),
          RowColumn('10.000', align: ReceiptAlign.right, weight: 1),
        ]),
      ],
    );

    final ops = const TemplateParser().parse(template, {});
    expect(ops.single, isA<RowOp>());
    final row = ops.single as RowOp;
    expect(row.columns, hasLength(2));
    expect(row.columns[0].text, 'Busa');
    expect(row.columns[0].weight, 2);
    expect(row.columns[1].align, ReceiptAlign.right);
  });

  test('renderer baris multi-kolom menghasilkan bytes ESC/POS', () async {
    const template = ReceiptTemplate(
      elements: [
        const MultiColumnElement([
          RowColumn('Busa', align: ReceiptAlign.left, weight: 2),
          RowColumn('10.000', align: ReceiptAlign.right, weight: 1),
        ]),
      ],
    );
    final ops = const TemplateParser().parse(template, {});
    final bytes = await const ReceiptRenderer().render(ops, paperWidth: 32);

    expect(bytes, isNotEmpty);
  });

  test('renderer gambar memakai align Kiri/Tengah/Kanan', () async {
    final file = File('${tempDir.path}/logo.png');
    await file.writeAsBytes(img.encodePng(img.Image(width: 400, height: 120)));

    Future<List<int>> render(ReceiptAlign align) async {
      const template = ReceiptTemplate(
        elements: [ImageElement(file.path, width: 300, align: align)],
      );
      final ops = const TemplateParser().parse(template, {});
      return const ReceiptRenderer().render(ops, paperWidth: 32);
    }

    final left = await render(ReceiptAlign.left);
    final center = await render(ReceiptAlign.center);
    final right = await render(ReceiptAlign.right);

    expect(left, isNotEmpty);
    expect(center, isNotEmpty);
    expect(right, isNotEmpty);
    expect(left, isNot(equals(center)));
    expect(center, isNot(equals(right)));
  });
}