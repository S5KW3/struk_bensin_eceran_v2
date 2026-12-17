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
    volume: 2,
    unitPrice: 10000,
    amount: 20000,
    vehicleNo: 'B 1234 XY',
  );
}

ReceiptItem _item(String name, String unit, double quantity, int price, int subtotal) {
  return ReceiptItem(
    receiptId: 1,
    productName: name,
    unit: unit,
    quantity: quantity,
    unitPrice: price,
    subtotal: subtotal,
  );
}

List<RowColumn> _row(
  String product,
  String quantity,
  String unit,
  String unitPrice,
  String subtotal,
) {
  return [
    RowColumn(product, weight: 4),
    RowColumn(quantity, weight: 2, align: ReceiptAlign.right),
    RowColumn(unit, weight: 1),
    RowColumn(unitPrice, weight: 2, align: ReceiptAlign.right),
    RowColumn(subtotal, weight: 3, align: ReceiptAlign.right),
  ];
}

List<ReceiptOp> _expectedOps(List<List<String>> rows) {
  const header = [
    RowColumn('Produk', weight: 4),
    RowColumn('Volume', weight: 2, align: ReceiptAlign.right),
    RowColumn('Satuan', weight: 1),
    RowColumn('Harga', weight: 2, align: ReceiptAlign.right),
    RowColumn('Subtotal', weight: 3, align: ReceiptAlign.right),
  ];
  final totalAmount = rows
      .map((row) => int.parse(row[4]))
      .fold(0, (sum, value) => sum + value);
  final totalText = _formatRupiah(totalAmount);

  return [
    TextOp(ReceiptLine('-' * 32), TextSize.normal),
    const RowOp(header, bold: true),
    for (final row in rows)
      RowOp(_row(row[0], row[1], row[2], row[3], row[4])),
    TextOp(ReceiptLine('-' * 32), TextSize.normal),
    TextOp(ReceiptLine('Total: $totalText'), TextSize.normal),
  ];
}

String _formatRupiah(int value) {
  final digits = value.toString();
  final buffer = StringBuffer();
  for (var index = 0; index < digits.length; index++) {
    if (index > 0 && (digits.length - index) % 3 == 0) {
      buffer.write('.');
    }
    buffer.write(digits[index]);
  }
  return 'Rp $buffer';
}

ReceiptTemplate _template() {
  return ReceiptTemplate(
    paperWidth: 32,
    elements: [
      ItemsTableElement(
        columns: [
          ItemsTableColumn(key: 'productName', label: 'Produk', weight: 4),
          ItemsTableColumn(
            key: 'quantity',
            label: 'Volume',
            weight: 2,
            align: ReceiptAlign.right,
          ),
          ItemsTableColumn(key: 'unit', label: 'Satuan', weight: 1),
          ItemsTableColumn(
            key: 'unitPrice',
            label: 'Harga',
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
      const TextElement('Total: {{total|currency}}'),
    ],
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const parser = TemplateParser();
  const renderer = ReceiptRenderer();

  test('golden 1 item identik dengan baris legacy yang sama', () async {
    final receipt = _receipt();
    final items = [_item('PERTALITE', 'L', 2, 10000, 20000)];
    final actualOps = parser.parse(_template(), receiptData(receipt), items: items);
    final expectedOps = _expectedOps([
      ['PERTALITE', '2,00', 'L', '10000', '20000'],
    ]);

    final actualBytes = await renderer.render(actualOps, paperWidth: 32);
    final expectedBytes = await renderer.render(expectedOps, paperWidth: 32);

    expect(actualBytes, expectedBytes);
  });

  test('golden 3 item menghasilkan 3 baris dan total benar', () async {
    final receipt = _receipt();
    final items = [
      _item('PERTALITE', 'L', 2, 10000, 20000),
      _item('PERTAMAX', 'L', 3, 8000, 24000),
      _item('GAS LPG 3KG', 'TABUNG', 1, 15000, 15000),
    ];
    final actualOps = parser.parse(_template(), receiptData(receipt), items: items);
    final expectedOps = _expectedOps([
      ['PERTALITE', '2,00', 'L', '10000', '20000'],
      ['PERTAMAX', '3,00', 'L', '8000', '24000'],
      ['GAS LPG 3KG', '1,00', 'TABUNG', '15000', '15000'],
    ]);

    final actualBytes = await renderer.render(actualOps, paperWidth: 32);
    final expectedBytes = await renderer.render(expectedOps, paperWidth: 32);

    expect(actualBytes, expectedBytes);
  });
}