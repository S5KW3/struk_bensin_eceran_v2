import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:struk_bensin_eceran/data/database_helper.dart';
import 'package:struk_bensin_eceran/models/cart.dart';
import 'package:struk_bensin_eceran/models/receipt.dart';
import 'package:struk_bensin_eceran/models/receipt_item.dart';
import 'package:struk_bensin_eceran/services/checkout_submission.dart';
import 'package:struk_bensin_eceran/services/transaction_csv.dart';

int _seq = 0;

void main() {
  setUpAll(sqfliteFfiInit);

  late Directory tempDir;
  late Database db;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('checkout_vehicle_');
    db = await databaseFactoryFfi.openDatabase(
      p.join(tempDir.path, 'test.db'),
      options: OpenDatabaseOptions(
        version: 7,
        onCreate: DatabaseHelper.createSchema,
      ),
    );
  });

  tearDown(() async {
    await db.close();
    await tempDir.delete(recursive: true);
  });

  CartItem item() {
    return CartItem(
      productId: 1,
      productName: 'PERTALITE',
      unit: 'L',
      unitPrice: 50000,
      quantity: 2,
      subtotal: 100000,
    );
  }

  CheckoutForm form({
    String vehicleNo = '',
    String? customerName,
    String paymentStatus = 'paid',
    int? amountPaid,
    int? cashReceived,
  }) {
    return CheckoutForm(
      receiptNo: '0001${_seq++}',
      storeName: 'Toko Test',
      storeAddress: 'Jl. Test 1',
      storePhone: '081234567890',
      pumpNo: '01',
      createdAt: DateTime(2026, 12, 20, 10, 0),
      vehicleNo: vehicleNo,
      operator: 'ARYA',
      customerName: customerName,
      paymentStatus: paymentStatus,
      amountPaid: amountPaid,
      cashReceived: cashReceived,
    );
  }

  Future<Map<String, Object?>> savedRow(CheckoutForm form) async {
    final cart = ReceiptCart()..add(item());
    final id = await saveCheckout(db: db, form: form, cart: cart);
    final rows = await db.query('receipts', where: 'id = ?', whereArgs: [id]);
    return rows.single;
  }

  test('lunas tanpa nama menyimpan vehicle dan customerName kosong',
      () async {
    final row = await savedRow(
      form(vehicleNo: '', customerName: '', paymentStatus: 'paid'),
    );

    expect(row['vehicle_no'], '');
    expect(row['customerName'], '');
  });

  test('lunas dengan Inah menyimpan vehicle tetapi customerName kosong',
      () async {
    final row = await savedRow(
      form(vehicleNo: 'Inah', customerName: '', paymentStatus: 'paid'),
    );

    expect(row['vehicle_no'], 'Inah');
    expect(row['customerName'], '');
  });

  test('partial dengan Budi menyimpan vehicle dan customerName sama',
      () async {
    final row = await savedRow(
      form(
        vehicleNo: 'Budi',
        customerName: 'Budi',
        paymentStatus: 'partial',
        amountPaid: 40000,
      ),
    );

    expect(row['vehicle_no'], 'Budi');
    expect(row['customerName'], 'Budi');
    expect(row['paymentStatus'], 'partial');
    expect(row['amountPaid'], 40000);
    expect(row['amountDue'], 60000);
  });

  test('bayar nanti dengan Inah menyimpan vehicle dan customerName sama',
      () async {
    final row = await savedRow(
      form(
        vehicleNo: 'Inah',
        customerName: 'Inah',
        paymentStatus: 'unpaid',
      ),
    );

    expect(row['vehicle_no'], 'Inah');
    expect(row['customerName'], 'Inah');
    expect(row['paymentStatus'], 'unpaid');
    expect(row['amountPaid'], 0);
    expect(row['amountDue'], 100000);
  });

  test('partial tanpa nama ditolak', () async {
    final noName = form(
      vehicleNo: '',
      customerName: '',
      paymentStatus: 'partial',
      amountPaid: 40000,
    );

    expect(
      validatePayment(form: noName, total: 100000),
      'Nama pelanggan wajib diisi',
    );
    expect(
      () => receiptFromCheckoutForm(
        form: noName,
        cart: ReceiptCart()..add(item()),
      ),
      throwsFormatException,
    );
  });

  test('CSV memuat Kendaraan dan Pelanggan sesuai status', () async {
    final paidRow = await savedRow(
      form(vehicleNo: 'Inah', customerName: '', paymentStatus: 'paid'),
    );
    final paidReceipt = Receipt.fromMap(paidRow);
    final paidCsv = TransactionCsv.build(
      [paidReceipt],
      [
        ReceiptItem(
          receiptId: paidReceipt.id!,
          productName: 'PERTALITE',
          quantity: 2,
          unitPrice: 50000,
          subtotal: 100000,
        ),
      ],
    ).split('\n').where((line) => line.trim().isNotEmpty).last.split(',');
    expect(paidCsv[4], 'Inah');
    expect(paidCsv[15], '');

    final partialRow = await savedRow(
      form(
        vehicleNo: 'Budi',
        customerName: 'Budi',
        paymentStatus: 'partial',
        amountPaid: 40000,
      ),
    );
    final partialReceipt = Receipt.fromMap(partialRow);
    final partialCsv = TransactionCsv.build(
      [partialReceipt],
      [
        ReceiptItem(
          receiptId: partialReceipt.id!,
          productName: 'PERTALITE',
          quantity: 2,
          unitPrice: 50000,
          subtotal: 100000,
        ),
      ],
    ).split('\n').where((line) => line.trim().isNotEmpty).last.split(',');
    expect(partialCsv[4], 'Budi');
        expect(partialCsv[15], 'Budi');

        final unpaidRow = await savedRow(
          form(
            vehicleNo: 'Inah',
            customerName: 'Inah',
            paymentStatus: 'unpaid',
          ),
        );
        final unpaidReceipt = Receipt.fromMap(unpaidRow);
        final unpaidCsv = TransactionCsv.build(
          [unpaidReceipt],
          [
            ReceiptItem(
              receiptId: unpaidReceipt.id!,
              productName: 'PERTALITE',
              quantity: 2,
              unitPrice: 50000,
              subtotal: 100000,
            ),
          ],
        ).split('\n').where((line) => line.trim().isNotEmpty).last.split(',');
        expect(unpaidCsv[4], 'Inah');
        expect(unpaidCsv[15], 'Inah');
      });
}