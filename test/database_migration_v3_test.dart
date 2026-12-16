import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:struk_bensin_eceran/data/database_helper.dart';

import 'database_test_utils.dart';

void main() {
  setUpAll(sqfliteFfiInit);

  test('migrasi v2 -> v3 membuat products + index dan mempertahankan data lama',
      () async {
    final directory = await Directory.systemTemp.createTemp('product_migrate_');
    addTearDown(() => directory.delete(recursive: true));

    final v2 = await openV2Database(directory.path);
    addTearDown(() => v2.close());

    await v2.insert('receipts', {
      'receipt_no': '000001',
      'store_name': 'Toko Lama',
      'store_address': 'Jl. Lama 1',
      'store_phone': '081234567890',
      'created_at': DateTime.utc(2026, 1, 2, 3, 4, 5).toIso8601String(),
      'pump_no': '1',
      'grade': 'Pertalite',
      'volume': 5.5,
      'unit_price': 10000,
      'amount': 55000,
      'vehicle_no': 'B 1234 CD',
    });
    await v2.insert('receipt_templates', {
      'name': 'Default',
      'json': '{}',
      'is_active': 1,
      'created_at': 1,
      'updated_at': 1,
    });
    await v2.close();

    final v3 = await openV3Database(directory.path);
    addTearDown(() => v3.close());

    expect(await tableExists(v3, 'products'), isTrue);
    expect(await indexExists(v3, 'idx_products_active'), isTrue);
    expect(
      await columnNames(v3, 'products'),
      ['id', 'name', 'price', 'unit', 'is_active', 'sort_order', 'created_at', 'updated_at'],
    );

    expect(await countRows(v3, 'receipts'), 1);
    expect(await countRows(v3, 'receipt_templates'), 1);

    final receipt = (await v3.query('receipts')).single;
    expect(receipt['receipt_no'], '000001');
    expect(receipt['store_name'], 'Toko Lama');
    expect(receipt['volume'], 5.5);
    expect(receipt['amount'], 55000);

    final template = (await v3.query('receipt_templates')).single;
    expect(template['name'], 'Default');
    expect(template['is_active'], 1);

    await DatabaseHelper.onUpgrade(v3, 2, 3);
    expect(await countRows(v3, 'receipts'), 1);
    expect(await countRows(v3, 'receipt_templates'), 1);
    expect(await countRows(v3, 'products'), 0);
  });

  test('onUpgrade v2 -> v3 idempotent dan tidak mengduplikasi products',
      () async {
    final directory = await Directory.systemTemp.createTemp('product_migrate_idem_');
    addTearDown(() => directory.delete(recursive: true));

    final v2 = await openV2Database(directory.path);
    addTearDown(() => v2.close());
    await v2.insert('receipts', {
      'receipt_no': '000001',
      'store_name': 'Toko Lama',
      'store_address': 'Jl. Lama 1',
      'store_phone': '081234567890',
      'created_at': DateTime.utc(2026, 1, 2, 3, 4, 5).toIso8601String(),
      'pump_no': '1',
      'grade': 'Pertalite',
      'volume': 1,
      'unit_price': 10000,
      'amount': 10000,
      'vehicle_no': '',
    });
    await v2.close();

    final v3 = await openV3Database(directory.path);
    addTearDown(() => v3.close());

    await DatabaseHelper.onUpgrade(v3, 2, 3);
    await DatabaseHelper.onUpgrade(v3, 2, 3);

    expect(await countRows(v3, 'products'), 0);
    expect(await countRows(v3, 'receipts'), 1);
    expect(await indexExists(v3, 'idx_products_active'), isTrue);
  });

  test('DB baru v3 membuat settings, receipts, templates, products dan index',
      () async {
    final directory = await Directory.systemTemp.createTemp('product_fresh_');
    addTearDown(() => directory.delete(recursive: true));

    final db = await databaseFactoryFfi.openDatabase(
      databasePathIn(directory.path),
      options: OpenDatabaseOptions(
        version: 3,
        onCreate: DatabaseHelper.createSchema,
      ),
    );
    addTearDown(() => db.close());

    expect(await tableExists(db, 'settings'), isTrue);
    expect(await tableExists(db, 'receipts'), isTrue);
    expect(await tableExists(db, 'receipt_templates'), isTrue);
    expect(await tableExists(db, 'products'), isTrue);
    expect(await indexExists(db, 'idx_products_active'), isTrue);
    expect(await indexExists(db, 'idx_receipt_templates_active'), isTrue);
    expect(await indexExists(db, 'idx_receipts_created_at'), isTrue);

    expect(await countRows(db, 'products'), 0);
  });
}