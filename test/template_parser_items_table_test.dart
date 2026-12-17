import 'package:flutter_test/flutter_test.dart';
import 'package:struk_bensin_eceran/models/receipt.dart';
import 'package:struk_bensin_eceran/models/receipt_item.dart';
import 'package:struk_bensin_eceran/models/receipt_template.dart';
import 'package:struk_bensin_eceran/services/default_receipt_template.dart';
import 'package:struk_bensin_eceran/services/template_parser.dart';

Receipt _receipt({
  double volume = 2,
  int unitPrice = 10000,
  int amount = 20000,
}) {
  return Receipt(
    id: 1,
    receiptNo: '020123',
    storeName: 'SPBU MINI 47-42100',
    storeAddress: 'Jl. Ahmad Yani km 3\nBalaraja',
    storePhone: '081300005000',
    createdAt: DateTime(2026, 12, 10, 9, 30),
    pumpNo: '01',
    grade: 'PERTALITE',
    volume: volume,
    unitPrice: unitPrice,
    amount: amount,
    vehicleNo: 'B 1234 XY',
  );
}

List<ReceiptItem> _items() {
  return [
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
    ReceiptItem(
      receiptId: 1,
      productName: 'GAS LPG 3KG',
      unit: 'TABUNG',
      quantity: 1,
      unitPrice: 15000,
      subtotal: 15000,
    ),
  ];
}

ReceiptTemplate _tableTemplate({bool showHeader = true}) {
  return ReceiptTemplate(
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
        showHeader: showHeader,
        dividerBefore: true,
        dividerAfter: true,
      ),
      const TextElement('Total: {{total|currency}}'),
    ],
  );
}

void main() {
  const parser = TemplateParser();

  test('items_table 1 item menghasilkan header + 1 baris dan total', () {
    final receipt = _receipt();
    final ops = parser.parse(
      _tableTemplate(),
      receiptData(receipt),
      items: [
        ReceiptItem(
          receiptId: 1,
          productName: 'PERTALITE',
          unit: 'L',
          quantity: 2,
          unitPrice: 10000,
          subtotal: 20000,
        ),
      ],
    );

    final rows = ops.whereType<RowOp>().toList();
    expect(rows, hasLength(2));
    expect(rows.first.columns.map((column) => column.text).toList(), [
      'Produk',
      'Volume',
      'Satuan',
      'Harga',
      'Subtotal',
    ]);
    expect(rows[1].columns.map((column) => column.text).toList(), [
      'PERTALITE',
      '2,00',
      'L',
      '10000',
      '20000',
    ]);
    expect((ops.last as TextOp).line.text, 'Total: Rp 20.000');
  });

  test('items_table 3 item menghasilkan 3 baris dan total benar', () {
    final receipt = _receipt();
    final ops = parser.parse(
      _tableTemplate(),
      receiptData(receipt),
      items: _items(),
    );

    final rows = ops.whereType<RowOp>().toList();
    expect(rows, hasLength(4));
    expect(rows[1].columns.map((column) => column.text).toList(), [
      'PERTALITE',
      '2,00',
      'L',
      '10000',
      '20000',
    ]);
    expect(rows[2].columns.map((column) => column.text).toList(), [
      'PERTAMAX',
      '3,00',
      'L',
      '8000',
      '24000',
    ]);
    expect(rows[3].columns.map((column) => column.text).toList(), [
      'GAS LPG 3KG',
      '1,00',
      'TABUNG',
      '15000',
      '15000',
    ]);
    expect((ops.last as TextOp).line.text, 'Total: Rp 59.000');
  });

  test('items_table tanpa item memakai fallback sintetis dari receipt lama', () {
    final receipt = _receipt(volume: 1.54, unitPrice: 13000, amount: 20000);
    final ops = parser.parse(
      _tableTemplate(),
      receiptData(receipt),
    );

    final rows = ops.whereType<RowOp>().toList();
    expect(rows, hasLength(2));
    expect(rows[1].columns.map((column) => column.text).toList(), [
      'PERTALITE',
      '1,54',
      'L',
      '13000',
      '20000',
    ]);
    expect((ops.last as TextOp).line.text, 'Total: Rp 20.000');
  });

  test('items_table dengan items list kosong juga memakai fallback sintetis', () {
    final receipt = _receipt(volume: 1.54, unitPrice: 13000, amount: 20000);
    final ops = parser.parse(
      _tableTemplate(),
      receiptData(receipt),
      items: const [],
    );

    final rows = ops.whereType<RowOp>().toList();
    expect(rows, hasLength(2));
    expect(rows[1].columns.map((column) => column.text).toList(), [
      'PERTALITE',
      '1,54',
      'L',
      '13000',
      '20000',
    ]);
  });

  test('items_table mengurutkan item berdasarkan id ASC', () {
    final receipt = _receipt();
    final ops = parser.parse(
      ReceiptTemplate(
        elements: [
          ItemsTableElement(
            columns: [
              ItemsTableColumn(key: 'productName', weight: 4),
              ItemsTableColumn(key: 'subtotal', weight: 3, align: ReceiptAlign.right),
            ],
            showHeader: false,
          ),
        ],
      ),
      receiptData(receipt),
      items: [
        ReceiptItem(
          id: 3,
          receiptId: 1,
          productName: 'PERTAMAX',
          unit: 'L',
          quantity: 3,
          unitPrice: 8000,
          subtotal: 24000,
        ),
        ReceiptItem(
          id: 1,
          receiptId: 1,
          productName: 'PERTALITE',
          unit: 'L',
          quantity: 2,
          unitPrice: 10000,
          subtotal: 20000,
        ),
        ReceiptItem(
          id: 2,
          receiptId: 1,
          productName: 'GAS LPG 3KG',
          unit: 'TABUNG',
          quantity: 1,
          unitPrice: 15000,
          subtotal: 15000,
        ),
      ],
    );

    final rows = ops.whereType<RowOp>().toList();
    expect(rows.map((row) => row.columns.first.text).toList(), [
      'PERTALITE',
      'PERTAMAX',
      'GAS LPG 3KG',
    ]);
  });

  test('placeholder lama diisi dari item pertama dan total dari semua item', () {
    final receipt = _receipt();
    final ops = parser.parse(
      const ReceiptTemplate(
        elements: [
          TextElement(
            '{{grade}}|{{volume}}|{{unitPrice}}|{{amount}}|{{total|currency}}',
          ),
        ],
      ),
      receiptData(receipt),
      items: _items(),
    );

    expect((ops.single as TextOp).line.text,
        'PERTALITE|2,00|10000|20000|Rp 59.000');
  });

  test('placeholder lama tanpa item tetap memakai nilai receipt', () {
    final receipt = _receipt(volume: 1.54, unitPrice: 13000, amount: 20000);
    final ops = parser.parse(
      const ReceiptTemplate(
        elements: [
          TextElement(
            '{{grade}}|{{volume}}|{{unitPrice}}|{{amount}}|{{total|currency}}',
          ),
        ],
      ),
      receiptData(receipt),
    );

    expect((ops.single as TextOp).line.text,
        'PERTALITE|1,54|13000|20000|Rp 20.000');
  });

  test('items_table bisa tanpa header dan tetap memakai divider', () {
    final receipt = _receipt();
    final ops = parser.parse(
      ReceiptTemplate(
        paperWidth: 32,
        elements: [
          ItemsTableElement(
            columns: [
              ItemsTableColumn(key: 'productName', weight: 4),
              ItemsTableColumn(key: 'subtotal', weight: 3, align: ReceiptAlign.right),
            ],
            showHeader: false,
            dividerBefore: true,
            dividerAfter: true,
          ),
          const TextElement('Total: {{total|currency}}'),
        ],
      ),
      receiptData(receipt),
      items: [
        ReceiptItem(
          receiptId: 1,
          productName: 'PERTALITE',
          unit: 'L',
          quantity: 2,
          unitPrice: 10000,
          subtotal: 20000,
        ),
      ],
    );

    expect(ops.first, isA<TextOp>());
    expect((ops.first as TextOp).line.text, '-' * 32);
    final rows = ops.whereType<RowOp>().toList();
    expect(rows, hasLength(1));
    expect(rows.single.columns.map((column) => column.text).toList(), [
      'PERTALITE',
      '20000',
    ]);
    expect((ops.last as TextOp).line.text, 'Total: Rp 20.000');
  });
}