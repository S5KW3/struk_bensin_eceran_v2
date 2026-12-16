import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:struk_bensin_eceran/data/database_helper.dart';
import 'package:struk_bensin_eceran/models/product.dart';
import 'package:struk_bensin_eceran/services/product_repository.dart';

import 'database_test_utils.dart';

void main() {
  setUpAll(sqfliteFfiInit);

  test('DB kosong dibuka dan di-seed menghasilkan 7 produk default', () async {
    final directory = await Directory.systemTemp.createTemp('product_seed_');
    addTearDown(() => directory.delete(recursive: true));

    final db = await databaseFactoryFfi.openDatabase(
      databasePathIn(directory.path),
      options: OpenDatabaseOptions(
        version: 3,
        onCreate: DatabaseHelper.createSchema,
      ),
    );
    addTearDown(() => db.close());

    await DatabaseHelper.seedDefaultProductsIfEmpty(db);

    expect(await countRows(db, 'products'), 7);
    final rows = await db.query('products', orderBy: 'sort_order ASC, name ASC');
    expect(rows.map((row) => row['name'] as String), [
      'PERTALITE',
      'PERTAMAX',
      'DEX',
      'MINYAK TANAH',
      'BIOSOLAR',
      'ARANG BRIKET',
      'GAS LPG 3KG',
    ]);
    expect(rows.map((row) => row['price'] as int), [
      13000,
      17500,
      27500,
      12500,
      17500,
      7500,
      22000,
    ]);
    expect(rows.map((row) => row['unit'] as String), [
      'L',
      'L',
      'L',
      'L',
      'L',
      'kg',
      'tabung',
    ]);
    expect(rows.map((row) => row['is_active'] as int), List.filled(7, 1));
    expect(rows.map((row) => row['sort_order'] as int), [
      0,
      1,
      2,
      3,
      4,
      5,
      6,
    ]);
  });

  test('seeding produk idempotent saat DB dibuka ulang', () async {
    final directory = await Directory.systemTemp.createTemp('product_seed_idem_');
    addTearDown(() => directory.delete(recursive: true));

    var db = await databaseFactoryFfi.openDatabase(
      databasePathIn(directory.path),
      options: OpenDatabaseOptions(
        version: 3,
        onCreate: DatabaseHelper.createSchema,
      ),
    );
    await DatabaseHelper.seedDefaultProductsIfEmpty(db);
    final firstIds = (await db.query('products', orderBy: 'id ASC'))
        .map((row) => row['id'] as int)
        .toList();
    await db.close();

    db = await databaseFactoryFfi.openDatabase(
      databasePathIn(directory.path),
      options: OpenDatabaseOptions(
        version: 3,
        onCreate: DatabaseHelper.createSchema,
      ),
    );
    addTearDown(() => db.close());
    await DatabaseHelper.seedDefaultProductsIfEmpty(db);

    expect(await countRows(db, 'products'), 7);
    final secondIds = (await db.query('products', orderBy: 'id ASC'))
        .map((row) => row['id'] as int)
        .toList();
    expect(secondIds, firstIds);
  });

  test('seeding tidak menimpa produk custom yang sudah ada', () async {
    final directory = await Directory.systemTemp.createTemp('product_seed_custom_');
    addTearDown(() => directory.delete(recursive: true));

    var db = await databaseFactoryFfi.openDatabase(
      databasePathIn(directory.path),
      options: OpenDatabaseOptions(
        version: 3,
        onCreate: DatabaseHelper.createSchema,
      ),
    );
    final repository = ProductRepository(db);
    await repository.insertProduct(
      Product(name: 'Custom', price: 5000, unit: 'L', sortOrder: 50),
    );
    await db.close();

    db = await databaseFactoryFfi.openDatabase(
      databasePathIn(directory.path),
      options: OpenDatabaseOptions(
        version: 3,
        onCreate: DatabaseHelper.createSchema,
      ),
    );
    addTearDown(() => db.close());
    await DatabaseHelper.seedDefaultProductsIfEmpty(db);

    expect(await countRows(db, 'products'), 1);
    final rows = await db.query('products');
    expect(rows.single['name'], 'Custom');
    expect(rows.single['price'], 5000);
    expect(rows.single['sort_order'], 50);
  });

  test('upgrade v2 dengan receipts lalu seeding membuat 7 produk dan receipts utuh',
      () async {
    final directory = await Directory.systemTemp.createTemp('product_seed_upgrade_');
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
    await v2.close();

    final v3 = await openV3Database(directory.path);
    addTearDown(() => v3.close());
    await DatabaseHelper.seedDefaultProductsIfEmpty(v3);

    expect(await countRows(v3, 'products'), 7);
    expect(await countRows(v3, 'receipts'), 1);
    final receipt = (await v3.query('receipts')).single;
    expect(receipt['receipt_no'], '000001');
    expect(receipt['store_name'], 'Toko Lama');
    expect(receipt['volume'], 5.5);
    expect(receipt['amount'], 55000);
  });
}