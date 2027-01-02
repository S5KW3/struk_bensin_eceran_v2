import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:struk_bensin_eceran/data/database_helper.dart';
import 'package:struk_bensin_eceran/models/receipt.dart';
import 'package:struk_bensin_eceran/models/receipt_item.dart';
import 'package:struk_bensin_eceran/services/receipt_writer.dart';

import 'database_test_utils.dart';

void main() {
  setUpAll(sqfliteFfiInit);

  test('migrasi v6 -> v7 membuat payments dan index, data utuh, idempotent',
      () async {
    final directory = await Directory.systemTemp.createTemp('v7_migrate_');
    addTearDown(() => directory.delete(recursive: true));

    final v5 = await openV5Database(directory.path);
    addTearDown(() => v5.close());
    final receiptId = await insertReceiptWithItems(
      v5,
      Receipt(
        receiptNo: '000001',
        storeName: 'Toko Test',
        storeAddress: 'Jl. Test 1',
        storePhone: '081234567890',
        createdAt: DateTime(2026, 12, 20, 9, 0),
        pumpNo: '01',
        grade: 'PERTALITE',
        volume: 2,
        unitPrice: 10000,
        amount: 100000,
        vehicleNo: 'B 1234 XY',
        customerName: 'Budi',
        paymentStatus: 'partial',
        amountPaid: 40000,
        amountDue: 60000,
      ),
      [
        ReceiptItem(
          receiptId: 0,
          productId: 1,
          productName: 'PERTALITE',
          unit: 'L',
          quantity: 2,
          unitPrice: 10000,
          subtotal: 100000,
        ),
      ],
    );
    await v5.close();

    final v6 = await databaseFactoryFfi.openDatabase(
      p.join(directory.path, 'test.db'),
      options: OpenDatabaseOptions(
        version: 6,
        onCreate: _createEmpty,
        onUpgrade: DatabaseHelper.onUpgrade,
      ),
    );
    addTearDown(() => v6.close());
    await v6.execute(
      "UPDATE receipts SET customerName = 'Budi', paymentStatus = 'partial', "
      'amountPaid = 40000, amountDue = 60000 WHERE id = ?',
      [receiptId],
    );
    await v6.close();

    final v7 = await databaseFactoryFfi.openDatabase(
      p.join(directory.path, 'test.db'),
      options: OpenDatabaseOptions(
        version: 7,
        onCreate: _createEmpty,
        onUpgrade: DatabaseHelper.onUpgrade,
      ),
    );
    addTearDown(() => v7.close());

    expect(await tableExists(v7, 'payments'), isTrue);
    expect(await indexExists(v7, 'idx_payments_receipt'), isTrue);
    expect(await columnNames(v7, 'payments'), contains('receipt_id'));

    final row = (await v7.query('receipts', where: 'id = ?', whereArgs: [receiptId]))
        .single;
    expect(row['receipt_no'], '000001');
    expect(row['customerName'], 'Budi');
    expect(row['amountPaid'], 40000);

    // Idempoten: migrasi ulang tidak gagal atau mengubah data.
    await DatabaseHelper.onUpgrade(v7, 6, 7);
    expect(await tableExists(v7, 'payments'), isTrue);
    expect((await v7.query('receipts', where: 'id = ?', whereArgs: [receiptId]))
        .single['amountPaid'], 40000);
  });

  test('migrasi v7 -> v8 menambah category dan is_favorite tanpa mengubah data', () async {
    final directory = await Directory.systemTemp.createTemp('v8_migrate_');
    addTearDown(() => directory.delete(recursive: true));

    final path = p.join(directory.path, 'test.db');
    final v7 = await databaseFactoryFfi.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 7,
        onCreate: DatabaseHelper.createSchema,
      ),
    );
    addTearDown(() => v7.close());

    final createdAt = DateTime.utc(2026, 12, 1, 8, 0, 0).millisecondsSinceEpoch;
    final id = await v7.insert('products', {
      'name': 'PERTALITE',
      'price': 13000,
      'unit': 'L',
      'is_active': 1,
      'sort_order': 0,
      'created_at': createdAt,
      'updated_at': createdAt,
    });
    await v7.close();

    final v8 = await databaseFactoryFfi.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 8,
        onCreate: _createEmpty,
        onUpgrade: DatabaseHelper.onUpgrade,
      ),
    );
    addTearDown(() => v8.close());

    final columns = await columnNames(v8, 'products');
    expect(columns, contains('category'));
    expect(columns, contains('is_favorite'));

    final row = (await v8.query('products', where: 'id = ?', whereArgs: [id]))
        .single;
    expect(row['name'], 'PERTALITE');
    expect(row['price'], 13000);
    expect(row['category'], isNull);
    expect(row['is_favorite'], 0);

    // Idempoten: jalankan migrasi lagi tanpa mengubah data.
    await DatabaseHelper.onUpgrade(v8, 7, 8);
    final after = (await v8.query('products', where: 'id = ?', whereArgs: [id]))
        .single;
    expect(after['category'], isNull);
    expect(after['is_favorite'], 0);
  });

  test('DB baru v8 langsung punya category dan is_favorite', () async {
    final db = await databaseFactoryFfi.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(
        version: 8,
        onCreate: DatabaseHelper.createSchema,
      ),
    );
    addTearDown(() => db.close());

    final columns = await columnNames(db, 'products');
    expect(columns, contains('category'));
    expect(columns, contains('is_favorite'));
  });

  test('DB baru v7 membuat payments dan index', () async {
    final db = await databaseFactoryFfi.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(
        version: 7,
        onCreate: DatabaseHelper.createSchema,
      ),
    );
    addTearDown(() => db.close());

    expect(await tableExists(db, 'payments'), isTrue);
    expect(await indexExists(db, 'idx_payments_receipt'), isTrue);
  });
}

Future<void> _createEmpty(Database db, int version) async {}