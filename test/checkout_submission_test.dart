import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:struk_bensin_eceran/data/database_helper.dart';
import 'package:struk_bensin_eceran/models/cart.dart';
import 'package:struk_bensin_eceran/models/receipt.dart';
import 'package:struk_bensin_eceran/services/checkout_submission.dart';
import 'package:struk_bensin_eceran/services/receipt_item_repository.dart';
import 'package:struk_bensin_eceran/services/transaction_csv.dart';

void main() {
  setUpAll(sqfliteFfiInit);

  test('saveCheckout menyimpan vehicle/operator dan CSV memuat nilainya',
      () async {
    final directory = await Directory.systemTemp.createTemp('checkout_');
    addTearDown(() => directory.delete(recursive: true));

    final db = await databaseFactoryFfi.openDatabase(
      p.join(directory.path, 'test.db'),
      options: OpenDatabaseOptions(
        version: 5,
        onCreate: DatabaseHelper.createSchema,
      ),
    );
    addTearDown(() => db.close());

    final cart = ReceiptCart()
      ..add(
        CartItem(
          productId: 1,
          productName: 'PERTALITE',
          unit: 'L',
          unitPrice: 10000,
          quantity: 2,
          subtotal: 20000,
        ),
      );

    final form = CheckoutForm(
      receiptNo: '000001',
      storeName: 'Toko Test',
      storeAddress: 'Jl. Test 1',
      storePhone: '081234567890',
      pumpNo: '01',
      createdAt: DateTime(2026, 12, 18, 10, 0),
      vehicleNo: 'A 0000 ZZ',
      operator: 'ARYA',
    );

    final receiptId = await saveCheckout(db: db, form: form, cart: cart);

    final row = (await db.query('receipts', where: 'id = ?', whereArgs: [receiptId]))
        .single;
    expect(row['vehicle_no'], 'A 0000 ZZ');
    expect(row['operator'], 'ARYA');

    final receipt = Receipt.fromMap(row);
    final items = await ReceiptItemRepository(db)
        .getItemsByReceiptId(receipt.id!);
    expect(items, hasLength(1));

    final csv = TransactionCsv.build([receipt], items);
    expect(csv, contains('ARYA'));
    expect(csv, contains('A 0000 ZZ'));
  });
}