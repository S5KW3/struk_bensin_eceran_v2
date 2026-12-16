import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:struk_bensin_eceran/data/database_helper.dart';

import 'database_test_utils.dart';

void main() {
  setUpAll(sqfliteFfiInit);

  test('beberapa receipts v3 setelah v4 masing-masing punya tepat 1 item',
      () async {
    final directory = await Directory.systemTemp.createTemp('v4_backfill_');
    addTearDown(() => directory.delete(recursive: true));

    final v3 = await openV3Database(directory.path);
    addTearDown(() => v3.close());
    final receiptOne = await insertReceipt(
      v3,
      receiptNo: '000001',
      grade: 'Pertalite',
      volume: 2.5,
      unitPrice: 10000,
      amount: 25000,
    );
    final receiptTwo = await insertReceipt(
      v3,
      receiptNo: '000002',
      grade: 'PERTAMAX',
      volume: 2,
      unitPrice: 17500,
      amount: 35000,
    );
    final receiptThree = await insertReceipt(
      v3,
      receiptNo: '000003',
      grade: 'DEX',
      volume: 1,
      unitPrice: 27500,
      amount: 27500,
    );
    await v3.close();

    final v4 = await openV4Database(directory.path);
    addTearDown(() => v4.close());

    expect(await countRows(v4, 'receipts'), 3);
    expect(await countRows(v4, 'receipt_items'), 3);

    final cases = <Map<String, Object?>>[
      {
        'receipt_id': receiptOne,
        'product_name': 'Pertalite',
        'quantity': 2.5,
        'unit_price': 10000,
        'subtotal': 25000,
      },
      {
        'receipt_id': receiptTwo,
        'product_name': 'PERTAMAX',
        'quantity': 2,
        'unit_price': 17500,
        'subtotal': 35000,
      },
      {
        'receipt_id': receiptThree,
        'product_name': 'DEX',
        'quantity': 1,
        'unit_price': 27500,
        'subtotal': 27500,
      },
    ];

    for (final expected in cases) {
      final items = await v4.query(
        'receipt_items',
        where: 'receipt_id = ?',
        whereArgs: [expected['receipt_id']],
        orderBy: 'id ASC',
      );
      expect(items, hasLength(1));
      expect(items.single['product_name'], expected['product_name']);
      expect(items.single['unit'], 'L');
      expect(items.single['quantity'], expected['quantity']);
      expect(items.single['unit_price'], expected['unit_price']);
      expect(items.single['subtotal'], expected['subtotal']);
      expect(items.single['product_id'], isNull);
    }
  });
}