import 'package:flutter_test/flutter_test.dart';
import 'package:struk_bensin_eceran/models/receipt.dart';
import 'package:struk_bensin_eceran/models/receipt_item.dart';
import 'package:struk_bensin_eceran/models/receipt_template.dart';
import 'package:struk_bensin_eceran/services/default_receipt_template.dart';
import 'package:struk_bensin_eceran/services/template_parser.dart';
import 'package:struk_bensin_eceran/utils/format.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Receipt receiptFixture() {
    return Receipt(
      receiptNo: '020123',
      storeName: 'SPBU MINI 47-42100',
      storeAddress: 'Jl. Ahmad Yani km 3\nBalaraja',
      storePhone: '081300005000',
      createdAt: DateTime(2026, 12, 10, 9, 30),
      pumpNo: '01',
      grade: 'PERTALITE',
      volume: 2,
      unitPrice: 10000,
      amount: 90000,
      vehicleNo: 'B 1234 XY',
    );
  }

  List<ReceiptItem> items() {
    return [
      ReceiptItem(
        receiptId: 1,
        productId: 1,
        productName: 'PERTALITE',
        unit: 'L',
        quantity: 2,
        unitPrice: 10000,
        subtotal: 20000,
      ),
      ReceiptItem(
        receiptId: 1,
        productId: 2,
        productName: 'PERTAMAX',
        unit: 'L',
        quantity: 3,
        unitPrice: 17500,
        subtotal: 52500,
      ),
      ReceiptItem(
        receiptId: 1,
        productId: 4,
        productName: 'MINYAK TANAH',
        unit: 'kg',
        quantity: 5,
        unitPrice: 12500,
        subtotal: 62500,
      ),
    ];
  }

  ReceiptTemplate itemsTableTemplate() {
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
            ItemsTableColumn(
              key: 'unit',
              label: 'Satuan',
              weight: 1,
            ),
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
        ),
        const TextElement('Total: {{total|currency}}'),
      ],
    );
  }

  test('3 item pada template items_table menghasilkan 3 baris item', () {
    final ops = const TemplateParser().parse(
      itemsTableTemplate(),
      receiptData(receiptFixture()),
      items: items(),
    );
    final rows = ops.whereType<RowOp>().toList();

    expect(rows, hasLength(4)); // header + 3 item
    expect(rows.skip(1).map((row) => row.columns.first.text), [
      'PERTALITE',
      'PERTAMAX',
      'MINYAK TANAH',
    ]);
    expect(
      ops.whereType<TextOp>().map((op) => op.line.text),
      contains('Total: Rp 135.000'),
    );
  });

  test('template lama memakai item pertama dan total semua', () {
    const template = ReceiptTemplate(
      paperWidth: 32,
      elements: [
        TextElement('{{grade}}'),
        TextElement('{{volume}}'),
        TextElement('{{unitPrice}}'),
        TextElement('{{amount}}'),
        TextElement('{{total|currency}}'),
      ],
    );

    final ops = const TemplateParser().parse(
      template,
      receiptData(receiptFixture()),
      items: items(),
    );
    final texts = ops.whereType<TextOp>().map((op) => op.line.text).toList();

    expect(texts, contains('PERTALITE'));
    expect(texts, contains('2,00'));
    expect(texts, contains('10000'));
    expect(texts, contains('20000'));
    expect(texts, contains(formatRupiah(135000)));
  });
}