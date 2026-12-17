import 'package:flutter_test/flutter_test.dart';
import 'package:struk_bensin_eceran/models/receipt_template.dart';

void main() {
  final table = ItemsTableElement(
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
  );

  test('items_table round-trip JSON dengan kolom, align, weight, dan divider', () {
    final template = ReceiptTemplate(
      paperWidth: 32,
      elements: [table],
    );

    final json = template.toJson();
    final decoded = ReceiptTemplate.fromJson(json);
    final decodedTable = decoded.elements.single as ItemsTableElement;

    expect(decoded.toJson(), json);
    expect(decodedTable.columns, hasLength(5));
    expect(decodedTable.columns.first.key, 'productName');
    expect(decodedTable.columns.first.label, 'Produk');
    expect(decodedTable.columns[1].weight, 2);
    expect(decodedTable.columns[1].align, ReceiptAlign.right);
    expect(decodedTable.columns[3].align, ReceiptAlign.right);
    expect(decodedTable.showHeader, isTrue);
    expect(decodedTable.dividerBefore, isTrue);
    expect(decodedTable.dividerAfter, isTrue);
  });

  test('items_table header dan divider memakai nilai default yang aman', () {
    final element = ItemsTableElement(
      columns: [
        ItemsTableColumn(key: 'productName'),
        ItemsTableColumn(key: 'subtotal'),
      ],
    );

    expect(element.showHeader, isTrue);
    expect(element.dividerBefore, isFalse);
    expect(element.dividerAfter, isFalse);
    expect(element.bold, isFalse);
    expect(element.size, TextSize.normal);
  });

  test('items_table menerima alias field dan menormalkan label kosong', () {
    final element = ItemsTableElement.fromJson(<String, dynamic>{
      'type': 'items_table',
      'columns': [
        {'field': 'product_name', 'label': 'Produk', 'weight': 2},
        {'key': 'subtotal', 'label': '', 'weight': 2},
      ],
      'showHeader': false,
      'dividerBefore': false,
      'dividerAfter': true,
    });

    expect(element.columns.first.key, 'product_name');
    expect(element.columns.first.label, 'Produk');
    expect(element.columns.last.label, '');
    expect(element.showHeader, isFalse);
    expect(element.dividerAfter, isTrue);
  });

  test('items_table menolak kurang dari dua kolom', () {
    expect(
      () => ItemsTableElement(
        columns: [ItemsTableColumn(key: 'productName')],
      ),
      throwsFormatException,
    );
  });

  test('items_table menolak key atau weight tidak valid', () {
    expect(
      () => ItemsTableElement(
        columns: [
                  ItemsTableColumn(key: ''),
                  ItemsTableColumn(key: 'subtotal'),
                ],
      ),
      throwsFormatException,
    );
    expect(
      () => ItemsTableElement(
        columns: [
                  ItemsTableColumn(key: 'productName', weight: 0),
                  ItemsTableColumn(key: 'subtotal'),
                ],
      ),
      throwsFormatException,
    );
  });

  test('items_table menolak JSON kolom tanpa key atau weight <= 0', () {
    expect(
      () => ItemsTableElement.fromJson(<String, dynamic>{
        'columns': [
          {'align': 'left', 'weight': 1},
          {'key': 'subtotal', 'weight': 1},
        ],
      }),
      throwsFormatException,
    );
    expect(
      () => ItemsTableElement.fromJson(<String, dynamic>{
        'columns': [
          {'key': 'productName', 'weight': 0},
          {'key': 'subtotal', 'weight': 1},
        ],
      }),
      throwsFormatException,
    );
  });

  test('items_table menolak JSON tanpa columns atau kolom bukan object', () {
    expect(
      () => ItemsTableElement.fromJson(<String, dynamic>{'columns': 'x'}),
      throwsFormatException,
    );
    expect(
      () => ItemsTableElement.fromJson(<String, dynamic>{
        'columns': ['productName', {'key': 'subtotal', 'weight': 1}],
      }),
      throwsFormatException,
    );
  });

  test('items_table menolak jumlah kolom di luar 2..12', () {
    final columns = List<ItemsTableColumn>.generate(
      13,
      (index) => ItemsTableColumn(key: 'c$index'),
      growable: false,
    );
    expect(() => ItemsTableElement(columns: columns), throwsFormatException);
  });
}