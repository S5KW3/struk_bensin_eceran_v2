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
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(sqfliteFfiInit);

  late Directory tempDir;
  late Database db;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('cart_receipt_');
    db = await databaseFactoryFfi.openDatabase(
      p.join(tempDir.path, 'test.db'),
      options: OpenDatabaseOptions(
        version: 4,
        onCreate: DatabaseHelper.createSchema,
      ),
    );
    await db.execute('PRAGMA foreign_keys = ON');
  });

  tearDown(() async {
    await db.close();
    await tempDir.delete(recursive: true);
  });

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
        receiptId: 0,
        productId: 1,
        productName: 'PERTALITE',
        unit: 'L',
        quantity: 2,
        unitPrice: 10000,
        subtotal: 20000,
      ),
      ReceiptItem(
        receiptId: 0,
        productId: 2,
        productName: 'PERTAMAX',
        unit: 'L',
        quantity: 3,
        unitPrice: 17500,
        subtotal: 52500,
      ),
      ReceiptItem(
        receiptId: 0,
        productId: 4,
        productName: 'MINYAK TANAH',
        unit: 'kg',
        quantity: 5,
        unitPrice: 12500,
        subtotal: 62500,
      ),
    ];
  }

  test('simpan 3 item sebagai satu receipt dengan field legacy konsisten',
      () async {
    final receiptId = await insertReceiptWithItems(
      db,
      receiptFixture(),
      items(),
    );

    final receiptRows = await db.query('receipts', where: 'id = ?', whereArgs: [receiptId]);
    expect(receiptRows, hasLength(1));
    expect(receiptRows.first['grade'], 'PERTALITE');
    expect(receiptRows.first['volume'], 2);
    expect(receiptRows.first['unit_price'], 10000);
    expect(receiptRows.first['amount'], 90000);

    final saved = await ReceiptItemRepository(db).getItemsByReceiptId(receiptId);
    expect(saved, hasLength(3));
    expect(saved.map((item) => item.productName), [
      'PERTALITE',
      'PERTAMAX',
      'MINYAK TANAH',
    ]);
    expect(saved.map((item) => item.subtotal), [20000, 52500, 62500]);
    expect(await db.lastReceiptNumber(), '020123');
  });

  test('rollback receipt bila salah satu item gagal', () async {
    await db.execute('''
      CREATE TRIGGER fail_item
      BEFORE INSERT ON receipt_items
      WHEN NEW.product_name = 'GAGAL'
      BEGIN
        SELECT RAISE(ABORT, 'item gagal');
      END
    ''');

    final before = await lastReceiptNumber(db);
    final broken = [...items(), ReceiptItem(
      receiptId: 0,
      productName: 'GAGAL',
      unit: 'L',
      quantity: 1,
      unitPrice: 1000,
      subtotal: 1000,
    )];

    await expectLater(
      () => insertReceiptWithItems(db, receiptFixture(), broken),
      throwsA(anything),
    );

    expect(await countRows(db, 'receipts'), 0);
    expect(await countRows(db, 'receipt_items'), 0);
    expect(await lastReceiptNumber(db), before);
  });
}