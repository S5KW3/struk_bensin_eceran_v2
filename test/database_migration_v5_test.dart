import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:struk_bensin_eceran/data/database_helper.dart';
import 'package:struk_bensin_eceran/models/receipt.dart';
import 'package:struk_bensin_eceran/models/receipt_item.dart';
import 'package:struk_bensin_eceran/services/receipt_item_repository.dart';
import 'package:struk_bensin_eceran/services/receipt_writer.dart';

import 'database_test_utils.dart';

void main() {
  setUpAll(sqfliteFfiInit);

  test('migrasi v4 -> v5 menambah operator nullable dan data lama utuh',
      () async {
    final directory = await Directory.systemTemp.createTemp('v5_migrate_');
    addTearDown(() => directory.delete(recursive: true));

    final v4 = await openV4Database(directory.path);
    addTearDown(() => v4.close());

    expect(await columnNames(v4, 'receipts'), isNot(contains('operator')));
    expect(await countRows(v4, 'receipts'), 0);

    await insertReceipt(v4, receiptNo: '000001', volume: 2.5, amount: 25000);
    await insertReceipt(
      v4,
      receiptNo: '000002',
      grade: 'PERTAMAX',
      volume: 4,
      unitPrice: 17500,
      amount: 70000,
    );
    await v4.close();

    final v5 = await openV5Database(directory.path);
    addTearDown(() => v5.close());

    expect(await columnNames(v5, 'receipts'), contains('operator'));
    expect(await countRows(v5, 'receipts'), 2);
    expect(await countRows(v5, 'receipt_items'), 2);

    final rows = await v5.query('receipts', orderBy: 'id ASC');
    expect(rows, hasLength(2));
    for (final row in rows) {
      expect(row['operator'], isNull);
      expect(row['vehicle_no'], isNotNull);
    }

    // Migrasi idempotent: memanggil lagi tidak menambahkan kolom atau baris.
    await DatabaseHelper.onUpgrade(v5, 4, 5);
    await DatabaseHelper.onUpgrade(v5, 4, 5);
    expect(await countRows(v5, 'receipts'), 2);
    expect(await countRows(v5, 'receipt_items'), 2);
  });

  test('DB baru v5 membuat kolom operator dan simpan menulis nilainya',
      () async {
    final directory = await Directory.systemTemp.createTemp('v5_fresh_');
    addTearDown(() => directory.delete(recursive: true));

    final db = await databaseFactoryFfi.openDatabase(
      p.join(directory.path, 'test.db'),
      options: OpenDatabaseOptions(
        version: 5,
        onCreate: DatabaseHelper.createSchema,
      ),
    );
    addTearDown(() => db.close());

    expect(await columnNames(db, 'receipts'), contains('operator'));

    final receiptId = await insertReceiptWithItems(
      db,
      Receipt(
        receiptNo: '000001',
        storeName: 'Toko Test',
        storeAddress: 'Jl. Test 1',
        storePhone: '081234567890',
        createdAt: DateTime(2026, 1, 1, 10),
        pumpNo: '01',
        grade: 'PERTALITE',
        volume: 2,
        unitPrice: 10000,
        amount: 20000,
        vehicleNo: 'A 0000 ZZ',
        operator: 'ARYA',
      ),
      [
        ReceiptItem(
          receiptId: 0,
          productId: 1,
          productName: 'PERTALITE',
          unit: 'L',
          quantity: 2,
          unitPrice: 10000,
          subtotal: 20000,
        ),
      ],
    );

    final row = (await db.query('receipts', where: 'id = ?', whereArgs: [receiptId]))
        .single;
    expect(row['operator'], 'ARYA');
    expect(row['vehicle_no'], 'A 0000 ZZ');

    final saved = await ReceiptItemRepository(db).getItemsByReceiptId(receiptId);
    expect(saved, hasLength(1));
    expect(saved.single.subtotal, 20000);
  });
}