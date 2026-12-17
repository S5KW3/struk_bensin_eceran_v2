import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:struk_bensin_eceran/data/database_helper.dart';
import 'package:struk_bensin_eceran/models/receipt.dart';
import 'package:struk_bensin_eceran/models/receipt_item.dart';
import 'package:struk_bensin_eceran/services/receipt_item_repository.dart';
import 'package:struk_bensin_eceran/services/receipt_writer.dart';
import 'package:struk_bensin_eceran/services/transaction_csv.dart';

import 'database_test_utils.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(sqfliteFfiInit);

  late Directory tempDir;
  late Database db;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('receipt_vo_');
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

  test('v4 menyimpan vehicle tetapi tidak dapat menyimpan operator',
      () async {
    final receipt = Receipt(
      receiptNo: '020124',
      storeName: 'SPBU MINI 47-42100',
      storeAddress: 'Jl. Ahmad Yani km 3\nBalaraja',
      storePhone: '081300005000',
      createdAt: DateTime(2026, 12, 10, 10, 0),
      pumpNo: '01',
      grade: 'PERTALITE',
      volume: 2,
      unitPrice: 10000,
      amount: 20000,
      vehicleNo: 'A 0000 ZZ',
      operator: 'ARYA',
    );

    final receiptId = await insertReceiptWithItems(db, receipt, [
      ReceiptItem(
        receiptId: 0,
        productId: 1,
        productName: 'PERTALITE',
        unit: 'L',
        quantity: 2,
        unitPrice: 10000,
        subtotal: 20000,
      ),
    ]);

    final rows = await db.query(
      'receipts',
      where: 'id = ?',
      whereArgs: [receiptId],
    );
    expect(rows, hasLength(1));
    expect(rows.first['vehicle_no'], 'A 0000 ZZ');

    final columns = await db.rawQuery('PRAGMA table_info(receipts)');
    expect(columns.any((column) => column['name'] == 'operator'), isFalse);
    expect(receipt.toMap().containsKey('operator'), isFalse);

    final saved = Receipt.fromMap(rows.first);
    expect(saved.vehicleNo, 'A 0000 ZZ');
    expect(saved.operator, '');

    final savedItems = await ReceiptItemRepository(db).getItemsByReceiptId(receiptId);
    final csv = TransactionCsv.build([saved], savedItems);
    expect(csv, contains('A 0000 ZZ'));
    expect(csv, isNot(contains('ARYA')));
  });
}