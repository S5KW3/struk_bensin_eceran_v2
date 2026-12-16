import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:struk_bensin_eceran/data/database_helper.dart';
import 'package:struk_bensin_eceran/models/receipt_item.dart';
import 'package:struk_bensin_eceran/services/receipt_item_repository.dart';

import 'database_test_utils.dart';

void main() {
  setUpAll(sqfliteFfiInit);

  late Directory directory;
  late Database db;
  late ReceiptItemRepository repository;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('receipt_item_repo_');
    db = await databaseFactoryFfi.openDatabase(
      p.join(directory.path, 'test.db'),
      options: OpenDatabaseOptions(
        version: 4,
        onCreate: DatabaseHelper.createSchema,
      ),
    );
    await db.execute('PRAGMA foreign_keys = ON');
    repository = ReceiptItemRepository(db);
  });

  tearDown(() async {
    await db.close();
    await directory.delete(recursive: true);
  });

  test('insertItem dan insertItems menyimpan baris dengan benar', () async {
    final receiptId = await insertReceipt(db, receiptNo: '000001');

    await repository.insertItem(
      ReceiptItem(
        receiptId: receiptId,
        productId: 7,
        productName: 'PERTALITE',
        unit: 'L',
        quantity: 2.5,
        unitPrice: 10000,
        subtotal: 25000,
      ),
    );

    final single = await repository.getItemsByReceiptId(receiptId);
    expect(single, hasLength(1));
    expect(single.single.id, isNotNull);
    expect(single.single.receiptId, receiptId);
    expect(single.single.productId, 7);
    expect(single.single.productName, 'PERTALITE');
    expect(single.single.unit, 'L');
    expect(single.single.quantity, 2.5);
    expect(single.single.unitPrice, 10000);
    expect(single.single.subtotal, 25000);

    await repository.insertItems([
      ReceiptItem(
        receiptId: receiptId,
        productName: 'PERTAMAX',
        unit: 'L',
        quantity: 1,
        unitPrice: 17500,
        subtotal: 17500,
      ),
      ReceiptItem(
        receiptId: receiptId,
        productName: 'GAS LPG 3KG',
        unit: 'tabung',
        quantity: 2,
        unitPrice: 22000,
        subtotal: 44000,
      ),
    ]);

    final all = await repository.getItemsByReceiptId(receiptId);
    expect(all, hasLength(3));
    expect(all.map((item) => item.productName), [
      'PERTALITE',
      'PERTAMAX',
      'GAS LPG 3KG',
    ]);
    expect(all.map((item) => item.unit), ['L', 'L', 'tabung']);
  });

  test('getItemsByReceiptId mengembalikan urutan id', () async {
    final receiptOne = await insertReceipt(db, receiptNo: '000001');
    final receiptTwo = await insertReceipt(db, receiptNo: '000002');

    await repository.insertItem(
      ReceiptItem(
        receiptId: receiptTwo,
        productName: 'REK-1',
        unit: 'L',
        quantity: 1,
        unitPrice: 1000,
        subtotal: 1000,
      ),
    );
    await repository.insertItem(
      ReceiptItem(
        receiptId: receiptOne,
        productName: 'SAT-1',
        unit: 'L',
        quantity: 1,
        unitPrice: 1000,
        subtotal: 1000,
      ),
    );
    await repository.insertItem(
      ReceiptItem(
        receiptId: receiptOne,
        productName: 'SAT-2',
        unit: 'L',
        quantity: 1,
        unitPrice: 1000,
        subtotal: 1000,
      ),
    );

    final one = await repository.getItemsByReceiptId(receiptOne);
    final two = await repository.getItemsByReceiptId(receiptTwo);

    expect(one.map((item) => item.productName), ['SAT-1', 'SAT-2']);
    expect(one.first.id, isNotNull);
    expect(one.last.id, isNotNull);
    expect(one.last.id!, greaterThan(one.first.id!));
    expect(two.map((item) => item.productName), ['REK-1']);
  });

  test('deleteItemsByReceiptId hanya menghapus item receipt tersebut', () async {
    final receiptOne = await insertReceipt(db, receiptNo: '000001');
    final receiptTwo = await insertReceipt(db, receiptNo: '000002');

    await repository.insertItems([
      ReceiptItem(
        receiptId: receiptOne,
        productName: 'SAT-1',
        unit: 'L',
        quantity: 1,
        unitPrice: 1000,
        subtotal: 1000,
      ),
      ReceiptItem(
        receiptId: receiptOne,
        productName: 'SAT-2',
        unit: 'L',
        quantity: 1,
        unitPrice: 1000,
        subtotal: 1000,
      ),
      ReceiptItem(
        receiptId: receiptTwo,
        productName: 'LAIN',
        unit: 'L',
        quantity: 1,
        unitPrice: 1000,
        subtotal: 1000,
      ),
    ]);

    await repository.deleteItemsByReceiptId(receiptOne);

    expect(await repository.getItemsByReceiptId(receiptOne), isEmpty);
    final two = await repository.getItemsByReceiptId(receiptTwo);
    expect(two, hasLength(1));
    expect(two.single.productName, 'LAIN');
  });

  test('insertItems atomik bila salah satu insert gagal', () async {
    final receiptId = await insertReceipt(db, receiptNo: '000001');

    await expectLater(
      () => repository.insertItems([
        ReceiptItem(
          receiptId: receiptId,
          productName: 'Valid',
          unit: 'L',
          quantity: 1,
          unitPrice: 1000,
          subtotal: 1000,
        ),
        ReceiptItem(
          receiptId: 999999,
          productName: 'Invalid',
          unit: 'L',
          quantity: 1,
          unitPrice: 1000,
          subtotal: 1000,
        ),
      ]),
      throwsA(anything),
    );

    expect(await repository.getItemsByReceiptId(receiptId), isEmpty);
  });
}