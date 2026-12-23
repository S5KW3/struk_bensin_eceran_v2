import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:struk_bensin_eceran/data/database_helper.dart';
import 'package:struk_bensin_eceran/models/payment.dart';
import 'package:struk_bensin_eceran/services/payment_repository.dart';

void main() {
  setUpAll(sqfliteFfiInit);

  test('PaymentRepository insert dan ambil per receipt terurut', () async {
    final db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
    addTearDown(() => db.close());
    await DatabaseHelper.createSchema(db, 7);

    final firstReceipt = await _insertReceipt(db, '000001');
    final secondReceipt = await _insertReceipt(db, '000002');

    final repository = PaymentRepository(db);
    await repository.insertPayment(
      _payment(receiptId: firstReceipt, amount: 10000, day: 1),
    );
    await repository.insertPayment(
      _payment(receiptId: firstReceipt, amount: 20000, day: 3),
    );
    await repository.insertPayment(
      _payment(receiptId: secondReceipt, amount: 5000, day: 2),
    );

    final payments = await repository.getPaymentsByReceiptId(firstReceipt);

    expect(payments, hasLength(2));
    expect(payments.map((payment) => payment.amount).toList(), [10000, 20000]);
    expect(payments.every((payment) => payment.receiptId == firstReceipt), isTrue);

    final second = await repository.getPaymentsByReceiptId(secondReceipt);
    expect(second.single.amount, 5000);
  });

  test('insertPayment menyimpan catatan dan waktu', () async {
    final db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
    addTearDown(() => db.close());
    await DatabaseHelper.createSchema(db, 7);
    final receiptId = await _insertReceipt(db, '000010');

    final repository = PaymentRepository(db);
    final id = await repository.insertPayment(
      _payment(receiptId: receiptId, amount: 12000, day: 5, note: 'Cicilan'),
    );

    final rows = await db.query('payments', where: 'id = ?', whereArgs: [id]);
    expect(rows, hasLength(1));
    expect(rows.single['receipt_id'], receiptId);
    expect(rows.single['amount'], 12000);
    expect(rows.single['note'], 'Cicilan');
  });
}

Future<int> _insertReceipt(Database db, String receiptNo) async {
  return db.insert('receipts', {
    'receipt_no': receiptNo,
    'store_name': 'Toko Test',
    'store_address': 'Jl. Test 1',
    'store_phone': '081234567890',
    'created_at': DateTime.utc(2026, 1, 1).toIso8601String(),
    'pump_no': '01',
    'grade': 'PERTALITE',
    'volume': 1,
    'unit_price': 10000,
    'amount': 100000,
    'vehicle_no': '',
    'customerName': 'Budi',
    'paymentStatus': 'partial',
    'amountPaid': 0,
    'amountDue': 100000,
  });
}

Payment _payment({
  required int receiptId,
  required int amount,
  required int day,
  String? note,
}) {
  final paidAt = DateTime.utc(2026, 12, day);
  return Payment(
    receiptId: receiptId,
    amount: amount,
    paidAt: paidAt,
    note: note,
    createdAt: paidAt,
  );
}