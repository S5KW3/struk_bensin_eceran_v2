import 'package:sqflite/sqflite.dart';

import '../models/payment.dart';

class PaymentRepository {
  PaymentRepository(this._db);

  final Database _db;

  Future<List<Payment>> getPaymentsByReceiptId(int receiptId) async {
    final rows = await _db.query(
      'payments',
      where: 'receipt_id = ?',
      whereArgs: [receiptId],
      orderBy: 'paid_at ASC, id ASC',
    );
    return rows.map(Payment.fromMap).toList();
  }

  Future<int> insertPayment(Payment payment) {
    return _db.insert('payments', payment.toMap()..remove('id'));
  }

  Future<void> deletePayment(int id) async {
    await _db.delete('payments', where: 'id = ?', whereArgs: [id]);
  }
}