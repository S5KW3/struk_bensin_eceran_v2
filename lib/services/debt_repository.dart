import 'package:sqflite/sqflite.dart';

import '../models/payment.dart';
import '../models/receipt.dart';
import 'payment_repository.dart';

/// Sumber data transaksi yang belum lunas dan pembayaran cicilannya.
abstract class DebtDataSource {
  Future<List<Receipt>> outstanding();

  Future<void> markPaid(int receiptId);

  Future<List<Payment>> getPayments(int receiptId);

  Future<int> recordPayment({
    required int receiptId,
    required int amount,
    required DateTime paidAt,
    String? note,
  });
}

/// Transaksi yang belum lunas dan cara menandai/mencatat pembayarannya.
class DebtRepository implements DebtDataSource {
  DebtRepository(this._db) : _payments = PaymentRepository(_db);

  final Database _db;
  final PaymentRepository _payments;

  @override
  Future<List<Receipt>> outstanding() async {
    final rows = await _db.query(
      'receipts',
      where: "paymentStatus IN ('unpaid', 'partial')",
      orderBy: 'created_at DESC, id DESC',
    );
    return rows.map(Receipt.fromMap).toList();
  }

  /// Menandai transaksi lunas tanpa menambah baris payment, sesuai perilaku
  /// lama. Seluruh total dihitung ulang dari receipt_items (fallback receipts).
  @override
  Future<void> markPaid(int receiptId) async {
    final rows = await _db.rawQuery(
      '''
      SELECT COALESCE(
               (SELECT SUM(i.subtotal) FROM receipt_items i
                WHERE i.receipt_id = ?),
               r.amount
             ) AS total
      FROM receipts r
      WHERE r.id = ?
      ''',
      [receiptId, receiptId],
    );
    if (rows.isEmpty) {
      throw StateError('Transaksi tidak ditemukan: $receiptId');
    }

    final total = (rows.first['total'] as num?)?.toInt() ?? 0;
    await _db.update(
      'receipts',
      {
        'paymentStatus': 'paid',
        'amountPaid': total,
        'amountDue': 0,
      },
      where: 'id = ?',
      whereArgs: [receiptId],
    );
  }

  @override
  Future<List<Payment>> getPayments(int receiptId) {
    return _payments.getPaymentsByReceiptId(receiptId);
  }

  /// Menyimpan satu pembayaran cicilan dan memutakhirkan receipt secara atomik.
  ///
  /// Jumlah harus > 0 dan tidak melebihi sisa utang. Jika sisa habis, status
  /// menjadi `paid` dan amountDue nol; tidak ada baris payment tambahan untuk
  /// tindakan "Tandai Lunas" lama.
  @override
  Future<int> recordPayment({
    required int receiptId,
    required int amount,
    required DateTime paidAt,
    String? note,
  }) async {
    if (amount <= 0) {
      throw StateError('Jumlah pembayaran harus lebih dari 0.');
    }

    final rows = await _db.rawQuery(
      '''
      SELECT r.id AS id,
             r.amount AS amount,
             r.amountPaid AS amountPaid,
             COALESCE(
               (SELECT SUM(i.subtotal) FROM receipt_items i
                WHERE i.receipt_id = r.id),
               r.amount
             ) AS total
      FROM receipts r
      WHERE r.id = ?
      ''',
      [receiptId],
    );
    if (rows.isEmpty) {
      throw StateError('Transaksi tidak ditemukan: $receiptId');
    }

    final currentPaid = (rows.first['amountPaid'] as num?)?.toInt() ?? 0;
    final total = (rows.first['total'] as num?)?.toInt() ?? 0;
    final remaining = total - currentPaid;
    if (remaining <= 0) {
      throw StateError('Transaksi sudah lunas.');
    }
    if (amount > remaining) {
      throw StateError('Jumlah pembayaran melebihi sisa utang.');
    }

    final paidAtMillis = paidAt.millisecondsSinceEpoch;
    return _db.transaction((txn) async {
      final paymentId = await txn.insert('payments', {
        'receipt_id': receiptId,
        'amount': amount,
        'paid_at': paidAtMillis,
        'note': note,
        'created_at': paidAtMillis,
      });

      final newPaid = currentPaid + amount;
      final newDue = total - newPaid;
      await txn.update(
        'receipts',
        {
          'amountPaid': newPaid,
          'amountDue': newDue <= 0 ? 0 : newDue,
          'paymentStatus': newDue <= 0 ? 'paid' : 'partial',
        },
        where: 'id = ?',
        whereArgs: [receiptId],
      );
      return paymentId;
    });
  }
}