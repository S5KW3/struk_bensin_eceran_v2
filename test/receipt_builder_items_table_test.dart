import 'package:flutter_test/flutter_test.dart';
import 'package:struk_bensin_eceran/models/receipt.dart';
import 'package:struk_bensin_eceran/models/receipt_item.dart';
import 'package:struk_bensin_eceran/models/receipt_template.dart';
import 'package:struk_bensin_eceran/services/default_receipt_template.dart';
import 'package:struk_bensin_eceran/services/receipt_builder.dart';
import 'package:struk_bensin_eceran/services/receipt_renderer.dart';
import 'package:struk_bensin_eceran/services/template_parser.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('ReceiptBuilder memakai items pada elemen items_table', () async {
    final receipt = Receipt(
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

    final template = ReceiptTemplate(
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
        ),
        const TextElement('Total: {{total|currency}}'),
      ],
    );

    final items = [
      ReceiptItem(
        receiptId: 1,
        productName: 'PERTALITE',
        unit: 'L',
        quantity: 2,
        unitPrice: 10000,
        subtotal: 20000,
      ),
      ReceiptItem(
        receiptId: 1,
        productName: 'PERTAMAX',
        unit: 'L',
        quantity: 3,
        unitPrice: 8000,
        subtotal: 24000,
      ),
    ];

    final bytes = await ReceiptBuilder.build(
      receipt,
      template: template,
      items: items,
    );
    final ops = const TemplateParser().parse(
      template,
      receiptData(receipt),
      items: items,
    );
    final expected = await const ReceiptRenderer().render(
      ops,
      paperWidth: template.paperWidth,
    );

    expect(bytes, expected);
  });
}