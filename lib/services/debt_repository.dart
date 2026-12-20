import 'package:sqflite/sqflite.dart';

import '../models/receipt.dart';

/// Sumber data transaksi yang belum lunas.
abstract class DebtDataSource {
  Future<List<Receipt>> outstanding();

  Future<void> markPaid(int receiptId);
}

/// Transaksi yang belum lunas dan cara menandainya lunas.
class DebtRepository implements DebtDataSource {
  DebtRepository(this._db);

  final Database _db;

  @override
  Future<List<Receipt>> outstanding() async {
    final rows = await _db.query(
      'receipts',
      where: "paymentStatus IN ('unpaid', 'partial')",
      orderBy: 'created_at DESC, id DESC',
    );
    return rows.map(Receipt.fromMap).toList();
  }

  /// Menandai transaksi lunas dan mencatat seluruh total sebagai sudah dibayar.
  ///
  /// Total dihitung ulang dari `receipt_items`; jika transaksi tidak punya
  /// item (data lama), memakai `receipts.amount`.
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
}