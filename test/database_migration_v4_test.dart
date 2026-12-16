import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:struk_bensin_eceran/data/database_helper.dart';

import 'database_test_utils.dart';

void main() {
  setUpAll(sqfliteFfiInit);

  test('migrasi v3 -> v4 membuat receipt_items + index dan backfill 1 item',
      () async {
    final directory = await Directory.systemTemp.createTemp('v4_migrate_');
    addTearDown(() => directory.delete(recursive: true));

    final v3 = await openV3Database(directory.path);
    addTearDown(() => v3.close());
    final receiptId = await insertReceipt(
      v3,
      receiptNo: '000001',
      grade: 'Pertalite',
      volume: 2.5,
      unitPrice: 10000,
      amount: 25000,
    );
    await v3.close();

    final v4 = await openV4Database(directory.path);
    addTearDown(() => v4.close());

    expect(await tableExists(v4, 'receipt_items'), isTrue);
    expect(await indexExists(v4, 'idx_receipt_items_receipt'), isTrue);
    expect(
      await columnNames(v4, 'receipt_items'),
      [
        'id',
        'receipt_id',
        'product_id',
        'product_name',
        'unit',
        'quantity',
        'unit_price',
        'subtotal',
      ],
    );

    expect(await countRows(v4, 'receipts'), 1);
    final receipt = (await v4.query('receipts')).single;
    expect(receipt['receipt_no'], '000001');
    expect(receipt['grade'], 'Pertalite');
    expect(receipt['volume'], 2.5);
    expect(receipt['unit_price'], 10000);
    expect(receipt['amount'], 25000);

    final items = await v4.query('receipt_items', orderBy: 'id ASC');
    expect(items, hasLength(1));
    expect(items.single['receipt_id'], receiptId);
    expect(items.single['product_id'], isNull);
    expect(items.single['product_name'], 'Pertalite');
    expect(items.single['unit'], 'L');
    expect(items.single['quantity'], 2.5);
    expect(items.single['unit_price'], 10000);
    expect(items.single['subtotal'], 25000);
  });

  test('onUpgrade v3 -> v4 idempotent dan tidak duplikat backfill',
      () async {
    final directory = await Directory.systemTemp.createTemp('v4_idem_');
    addTearDown(() => directory.delete(recursive: true));

    final v3 = await openV3Database(directory.path);
    addTearDown(() => v3.close());
    await insertReceipt(v3, receiptNo: '000001', volume: 1, amount: 10000);
    await insertReceipt(
      v3,
      receiptNo: '000002',
      grade: 'PERTAMAX',
      volume: 2,
      unitPrice: 17500,
      amount: 35000,
    );
    await v3.close();

    final v4 = await openV4Database(directory.path);
    addTearDown(() => v4.close());

    await DatabaseHelper.onUpgrade(v4, 3, 4);
    await DatabaseHelper.onUpgrade(v4, 3, 4);

    expect(await countRows(v4, 'receipts'), 2);
    expect(await countRows(v4, 'receipt_items'), 2);

    final counts = await v4.rawQuery(
      'SELECT receipt_id, COUNT(*) AS item_count FROM receipt_items '
      'GROUP BY receipt_id',
    );
    expect(counts, hasLength(2));
    for (final row in counts) {
      expect(row['item_count'], 1);
    }
  });

  test('DB baru v4 membuat receipts, templates, products, dan receipt_items',
      () async {
    final directory = await Directory.systemTemp.createTemp('v4_fresh_');
    addTearDown(() => directory.delete(recursive: true));

    final db = await databaseFactoryFfi.openDatabase(
      databasePathIn(directory.path),
      options: OpenDatabaseOptions(
        version: 4,
        onCreate: DatabaseHelper.createSchema,
      ),
    );
    addTearDown(() => db.close());

    expect(await tableExists(db, 'receipts'), isTrue);
    expect(await tableExists(db, 'receipt_templates'), isTrue);
    expect(await tableExists(db, 'products'), isTrue);
    expect(await tableExists(db, 'receipt_items'), isTrue);
    expect(await indexExists(db, 'idx_receipt_items_receipt'), isTrue);
    expect(await indexExists(db, 'idx_products_active'), isTrue);
    expect(await countRows(db, 'receipt_items'), 0);
  });
}