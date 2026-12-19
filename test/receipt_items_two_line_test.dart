import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:struk_bensin_eceran/models/multi_column.dart';
import 'package:struk_bensin_eceran/models/receipt.dart';
import 'package:struk_bensin_eceran/models/receipt_item.dart';
import 'package:struk_bensin_eceran/models/receipt_line.dart';
import 'package:struk_bensin_eceran/models/receipt_template.dart';
import 'package:struk_bensin_eceran/services/default_receipt_template.dart';
import 'package:struk_bensin_eceran/services/receipt_renderer.dart';
import 'package:struk_bensin_eceran/services/template_parser.dart';

Receipt _receipt() {
  return Receipt(
    id: 1,
    receiptNo: '020123',
    storeName: 'SPBU MINI 47-42100',
    storeAddress: 'Jl. Ahmad Yani km 3\nBalaraja',
    storePhone: '081300005000',
    createdAt: DateTime(2026, 12, 10, 9, 30),
    pumpNo: '01',
    grade: 'PERTALITE',
    volume: 1,
    unitPrice: 22000,
    amount: 42000,
    vehicleNo: 'B 1234 XY',
    operator: 'ARYA',
  );
}

ReceiptItem _item(
  String name,
  String unit,
  double quantity,
  int price,
  int subtotal,
) {
  return ReceiptItem(
    receiptId: 1,
    productName: name,
    unit: unit,
    quantity: quantity,
    unitPrice: price,
    subtotal: subtotal,
  );
}

ItemsTableElement _twoLineTable({bool showHeader = true}) {
  return ItemsTableElement(
    columns: [
      ItemsTableColumn(
        key: 'productName',
        label: 'Produk / Jumlah',
        weight: 6,
        align: ReceiptAlign.left,
      ),
      ItemsTableColumn(
        key: 'subtotal',
        label: 'Subtotal',
        weight: 6,
        align: ReceiptAlign.right,
        format: 'currency',
      ),
    ],
    showHeader: showHeader,
    dividerBefore: true,
    dividerAfter: true,
    showUnitPrice: true,
  );
}

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  const parser = TemplateParser();
  const renderer = ReceiptRenderer();

  test('golden bytes dua item dua baris dengan unit Tb dan L', () async {
    final receipt = _receipt();
    final data = receiptData(receipt);
    final template = ReceiptTemplate(
      paperWidth: 32,
      elements: [
        _twoLineTable(),
        const TextElement('{{total|currency}}', bold: true),
      ],
    );
    final items = [
      _item('GAS LPG 3KG', 'Tb', 1, 22000, 22000),
      _item('PERTAMAX', 'L', 1.14, 17500, 20000),
    ];

    final actual = await renderer.render(
      parser.parse(template, data, items: items),
      paperWidth: 32,
    );

    final expected = await renderer.render([
      TextOp(ReceiptLine('-' * 32), TextSize.normal),
      const RowOp([
        RowColumn('Produk / Jumlah', weight: 6),
        RowColumn('Subtotal', weight: 6, align: ReceiptAlign.right),
      ], bold: true),
      const RowOp([
        RowColumn('GAS LPG 3KG', weight: 6),
        RowColumn('Rp 22.000', weight: 6, align: ReceiptAlign.right),
      ]),
      const TextOp(ReceiptLine('  1,00 Tb x Rp 22.000'), TextSize.normal),
      const RowOp([
        RowColumn('PERTAMAX', weight: 6),
        RowColumn('Rp 20.000', weight: 6, align: ReceiptAlign.right),
      ]),
      const TextOp(ReceiptLine('  1,14 L x Rp 17.500'), TextSize.normal),
      TextOp(ReceiptLine('-' * 32), TextSize.normal),
      const TextOp(
        ReceiptLine('Rp 42.000', bold: true),
        TextSize.normal,
      ),
    ], paperWidth: 32);

    expect(actual, expected);

    final printable = String.fromCharCodes(actual);
    expect(printable, contains('1,00 Tb x Rp 22.000'));
    expect(printable, contains('1,14 L x Rp 17.500'));
  });

  test('sanitasi diterapkan pada TextOp dan RowOp', () async {
    final ops = [
      const TextOp(ReceiptLine('Header × footer'), TextSize.normal),
      const RowOp([
        RowColumn('A × B', weight: 6),
        RowColumn('Rp 1.000', weight: 6, align: ReceiptAlign.right),
      ]),
    ];

    final bytes = await renderer.render(ops, paperWidth: 32);
    final printable = String.fromCharCodes(bytes);

    expect(printable, contains('Header x footer'));
    expect(printable, contains('A x B'));
  });

  test('wrap dua baris tidak memotong kata lama "tabung"', () async {
    final receipt = _receipt();
    final data = receiptData(receipt);
    final template = ReceiptTemplate(
      paperWidth: 32,
      elements: [
        _twoLineTable(showHeader: false),
        const TextElement('{{total|currency}}'),
      ],
    );
    final items = [
      _item('GAS LPG 3KG', 'tabung', 12, 1250000, 15000000),
    ];

    final ops = parser.parse(template, data, items: items);
    final details = ops
        .whereType<TextOp>()
        .map((op) => op.line.text)
        .toList();

    expect(details.any((line) => line.contains('12,00 tabung')), isTrue);
    expect(details.any((line) => line.contains('1.250.000')), isTrue);
    expect(details.any((line) => line.endsWith('ta')), isFalse);
    expect(details.any((line) => line.startsWith('bung')), isFalse);
    expect(details.every((line) => line.length <= 32), isTrue);
    expect(details.join(' ').contains('tabung'), isTrue);

    final bytes = await renderer.render(ops, paperWidth: 32);
    expect(bytes, isNotEmpty);
  });

  test('template tiga kolom lama tanpa showUnitPrice tetap raw dan satu baris',
      () {
    final receipt = _receipt();
    final data = receiptData(receipt);
    final template = ReceiptTemplate(
      paperWidth: 32,
      elements: [
        ItemsTableElement(
          columns: [
            ItemsTableColumn(
              key: 'productName',
              label: 'Produk',
              weight: 4,
            ),
            ItemsTableColumn(
              key: 'quantity',
              label: 'Volume',
              weight: 2,
              align: ReceiptAlign.right,
            ),
            ItemsTableColumn(
              key: 'subtotal',
              label: 'Subtotal',
              weight: 3,
              align: ReceiptAlign.right,
            ),
          ],
          showHeader: true,
          dividerBefore: true,
          dividerAfter: true,
        ),
      ],
    );

    final ops = parser.parse(template, data, items: [
      _item('PERTALITE', 'L', 1.54, 13000, 20000),
    ]);

    expect(
      ops
          .whereType<TextOp>()
          .where((op) => op.line.text.contains('×'))
          .isEmpty,
      isTrue,
    );
    final rows = ops.whereType<RowOp>();
    expect(rows.first.columns.map((column) => column.text), [
      'Produk',
      'Volume',
      'Subtotal',
    ]);
    expect(rows.last.columns.map((column) => column.text), [
      'PERTALITE',
      '1,54',
      '20000',
    ]);
  });
}