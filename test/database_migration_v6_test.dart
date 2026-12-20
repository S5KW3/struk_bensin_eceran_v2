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

  test('migrasi v5 -> v6 mengisi default pembayaran dan idempotent', () async {
    final directory = await Directory.systemTemp.createTemp('v6_migrate_');
    addTearDown(() => directory.delete(recursive: true));

    final v5 = await openV5Database(directory.path);
    addTearDown(() => v5.close());

    expect(await columnNames(v5, 'receipts'), isNot(contains('customerName')));

    final withItems = await insertReceiptWithItems(
      v5,
      _receipt(receiptNo: '000001', amount: 50000),
      [
        _item(receiptId: 0, subtotal: 20000),
        _item(receiptId: 0, subtotal: 30000),
      ],
    );
    final withoutItems = await insertReceiptWithItems(
      v5,
      _receipt(receiptNo: '000002', amount: 70000),
      [],
    );
    expect(withItems, isNotNull);
    expect(withoutItems, isNotNull);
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

    final columns = await columnNames(v6, 'receipts');
    expect(columns, contains('customerName'));
    expect(columns, contains('paymentStatus'));
    expect(columns, contains('amountPaid'));
    expect(columns, contains('amountDue'));

    final rows = await v6.query('receipts', orderBy: 'id ASC');
    expect(rows, hasLength(2));

    final first = rows.first;
    expect(first['receipt_no'], '000001');
    expect(first['customerName'], isNull);
    expect(first['paymentStatus'], 'paid');
    expect(first['amountPaid'], 50000);
    expect(first['amountDue'], 0);

    final second = rows[1];
    expect(second['receipt_no'], '000002');
    expect(second['amountPaid'], 70000);
    expect(second['amountDue'], 0);

    // Migrasi idempotent: memanggil ulang tidak mengubah nilai.
    await DatabaseHelper.onUpgrade(v6, 5, 6);
    final after = await v6.query('receipts', orderBy: 'id ASC');
    expect(after.first['amountPaid'], 50000);
    expect(after[1]['amountPaid'], 70000);
    expect(after.first['amountDue'], 0);
  });

  test('DB baru v6 menyimpan status pembayaran dan nama pelanggan', () async {
    final directory = await Directory.systemTemp.createTemp('v6_fresh_');
    addTearDown(() => directory.delete(recursive: true));

    final db = await databaseFactoryFfi.openDatabase(
      p.join(directory.path, 'test.db'),
      options: OpenDatabaseOptions(
        version: 6,
        onCreate: DatabaseHelper.createSchema,
      ),
    );
    addTearDown(() => db.close());

    final receiptId = await insertReceiptWithItems(
      db,
      _receipt(
        receiptNo: '000010',
        amount: 100000,
        customerName: 'Budi',
        paymentStatus: 'partial',
        amountPaid: 40000,
        amountDue: 60000,
      ),
      [_item(receiptId: 0, subtotal: 100000)],
    );

    final row = (await db.query(
      'receipts',
      where: 'id = ?',
      whereArgs: [receiptId],
    ))
        .single;
    expect(row['customerName'], 'Budi');
    expect(row['paymentStatus'], 'partial');
    expect(row['amountPaid'], 40000);
    expect(row['amountDue'], 60000);
  });
}

Receipt _receipt({
  String receiptNo = '000001',
  int amount = 25000,
  String? customerName,
  String paymentStatus = 'paid',
  int amountPaid = 0,
  int amountDue = 0,
}) {
  return Receipt(
    receiptNo: receiptNo,
    storeName: 'Toko Test',
    storeAddress: 'Jl. Test 1',
    storePhone: '081234567890',
    createdAt: DateTime(2026, 12, 20, 10, 0),
    pumpNo: '01',
    grade: 'PERTALITE',
    volume: 2,
    unitPrice: 10000,
    amount: amount,
    vehicleNo: 'B 1234 XY',
    customerName: customerName,
    paymentStatus: paymentStatus,
    amountPaid: amountPaid,
    amountDue: amountDue,
  );
}

ReceiptItem _item({
  required int receiptId,
  int subtotal = 25000,
}) {
  return ReceiptItem(
    receiptId: receiptId,
    productId: 1,
    productName: 'PERTALITE',
    unit: 'L',
    quantity: 2,
    unitPrice: 10000,
    subtotal: subtotal,
  );
}

Future<void> _createEmpty(Database db, int version) async {}