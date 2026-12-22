import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:struk_bensin_eceran/data/database_helper.dart';
import 'package:struk_bensin_eceran/models/cart.dart';
import 'package:struk_bensin_eceran/models/receipt.dart';
import 'package:struk_bensin_eceran/services/checkout_submission.dart';

void main() {
  setUpAll(sqfliteFfiInit);

  late Directory tempDir;
  late Database db;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('checkout_payment_');
    db = await databaseFactoryFfi.openDatabase(
      p.join(tempDir.path, 'test.db'),
      options: OpenDatabaseOptions(
        version: 6,
        onCreate: DatabaseHelper.createSchema,
      ),
    );
  });

  tearDown(() async {
    await db.close();
    await tempDir.delete(recursive: true);
  });

  CartItem item({int price = 50000, double quantity = 2}) {
    return CartItem(
      productId: 1,
      productName: 'PERTALITE',
      unit: 'L',
      unitPrice: price,
      quantity: quantity,
      subtotal: (price * quantity).round(),
    );
  }

  CheckoutForm form({
      String? customerName,
      String paymentStatus = 'paid',
      int? amountPaid,
      int? cashReceived,
    }) {
      return CheckoutForm(
        receiptNo: '000100',
        storeName: 'Toko Test',
        storeAddress: 'Jl. Test 1',
        storePhone: '081234567890',
        pumpNo: '01',
        createdAt: DateTime(2026, 12, 20, 10, 0),
        vehicleNo: 'B 1234 XY',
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

  test('lunas dengan uang diterima lebih dari total menghitung kembalian',
      () async {
    final receipt = receiptFromCheckoutForm(
      form: form(cashReceived: 150000),
      cart: ReceiptCart()..add(item()),
    );

    expect(receipt.cashReceived, 150000);
    expect(receipt.amountPaid, 100000);
    expect(receipt.amountDue, 0);
    expect(receipt.change, 50000);
  });

  test('lunas uang diterima sama total menghasilkan kembalian nol', () {
    final receipt = receiptFromCheckoutForm(
      form: form(cashReceived: 100000),
      cart: ReceiptCart()..add(item()),
    );

    expect(receipt.cashReceived, 100000);
    expect(receipt.amountPaid, 100000);
    expect(receipt.change, 0);
  });

  test('lunas kosong uang diterima nol dan kembalian nol', () {
    final receipt = receiptFromCheckoutForm(
      form: form(),
      cart: ReceiptCart()..add(item()),
    );

    expect(receipt.cashReceived, 0);
    expect(receipt.amountPaid, 100000);
    expect(receipt.change, 0);
  });

  test('lunas uang diterima kurang dari total ditolak', () {
    expect(
      validatePayment(
        form: form(cashReceived: 90000),
        total: 100000,
      ),
      'Uang diterima kurang dari total',
    );
    expect(
      () => receiptFromCheckoutForm(
        form: form(cashReceived: 90000),
        cart: ReceiptCart()..add(item()),
      ),
      throwsFormatException,
    );
  });

  test('partial/unpaid tidak memakai nilai uang diterima', () {
    final partial = receiptFromCheckoutForm(
      form: form(
        customerName: 'Budi',
        paymentStatus: 'partial',
        amountPaid: 40000,
        cashReceived: 150000,
      ),
      cart: ReceiptCart()..add(item()),
    );
    expect(partial.paymentStatus, 'partial');
    expect(partial.cashReceived, 0);
    expect(partial.change, 0);

    final unpaid = receiptFromCheckoutForm(
      form: form(
        customerName: 'Ani',
        paymentStatus: 'unpaid',
        cashReceived: 150000,
      ),
      cart: ReceiptCart()..add(item()),
    );
    expect(unpaid.cashReceived, 0);
    expect(unpaid.change, 0);
  });

  test('cashReceived tidak disimpan ke database atau riwayat', () async {
    final row = await savedRow(form(cashReceived: 150000));
    expect(row.containsKey('cashReceived'), isFalse);

    final receipt = Receipt.fromMap(row);
    expect(receipt.cashReceived, 0);
    expect(receipt.change, 0);
    expect(receipt.amountPaid, 100000);
  });

  test('lunas menyimpan amountPaid total dan amountDue nol', () async {
    final row = await savedRow(form());
    final receipt = Receipt.fromMap(row);

    expect(row['paymentStatus'], 'paid');
    expect(row['amountPaid'], 100000);
    expect(row['amountDue'], 0);
    expect(receipt.customerName, isNull);
    expect(receipt.amount, 100000);
  });

  test('bayar sebagian menyimpan nama pelanggan dan sisa', () async {
    final row = await savedRow(
      form(customerName: 'Budi', paymentStatus: 'partial', amountPaid: 40000),
    );
    final receipt = Receipt.fromMap(row);

    expect(row['paymentStatus'], 'partial');
    expect(row['customerName'], 'Budi');
    expect(row['amountPaid'], 40000);
    expect(row['amountDue'], 60000);
    expect(receipt.amountPaid, 40000);
    expect(receipt.amountDue, 60000);
  });

  test('bayar nanti menyimpan nol dibayar dan seluruh total sebagai sisa',
      () async {
    final row = await savedRow(
      form(customerName: 'Ani', paymentStatus: 'unpaid'),
    );
    final receipt = Receipt.fromMap(row);

    expect(row['paymentStatus'], 'unpaid');
    expect(row['customerName'], 'Ani');
    expect(row['amountPaid'], 0);
    expect(row['amountDue'], 100000);
    expect(receipt.amountDue, 100000);
  });

  test('partial tanpa nama pelanggan ditolak', () async {
    expect(
      validatePayment(
        form: form(paymentStatus: 'partial', amountPaid: 40000),
        total: 100000,
      ),
      'Nama pelanggan wajib diisi',
    );
    expect(
      () => receiptFromCheckoutForm(
        form: form(paymentStatus: 'partial', amountPaid: 40000),
        cart: ReceiptCart()..add(item()),
      ),
      throwsFormatException,
    );
  });

  test('unpaid tanpa nama pelanggan ditolak', () async {
    expect(
      validatePayment(
        form: form(paymentStatus: 'unpaid'),
        total: 100000,
      ),
      'Nama pelanggan wajib diisi',
    );
  });

  test('jumlah dibayar harus 0 < amountPaid < total', () async {
    expect(
      validatePaymentValues(
        status: 'partial',
        customerName: 'Budi',
        amountPaid: 0,
        total: 100000,
      ),
      'Jumlah dibayar harus lebih dari 0',
    );
    expect(
      validatePaymentValues(
        status: 'partial',
        customerName: 'Budi',
        amountPaid: 100000,
        total: 100000,
      ),
      'Jumlah dibayar harus kurang dari total',
    );
    expect(
      validatePaymentValues(
        status: 'partial',
        customerName: 'Budi',
        amountPaid: 150000,
        total: 100000,
      ),
      'Jumlah dibayar harus kurang dari total',
    );
  });

  test('total nol ditolak', () async {
    expect(
      validatePaymentValues(
        status: 'paid',
        customerName: null,
        amountPaid: null,
        total: 0,
      ),
      'Total transaksi tidak valid',
    );
  });
}