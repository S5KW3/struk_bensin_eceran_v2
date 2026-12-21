import 'package:sqflite/sqflite.dart';

import '../models/receipt.dart';
import '../models/receipt_item.dart';

/// Memasukkan kolom yang tersedia pada skema tabel saat ini.
///
/// Aplikasi v5 belum punya kolom pembayaran; memakai map penuh di skema
/// lama akan membuat insert gagal. Skema v6 memakai map penuh.
Future<Map<String, Object?>> receiptValuesForSchema(
  DatabaseExecutor db,
  Receipt receipt,
) async {
  final columns = await db.rawQuery('PRAGMA table_info(receipts)');
  final available = <String>{
    for (final column in columns) column['name'] as String,
  };
  return {
    for (final entry in receipt.toMap().entries)
      if (available.contains(entry.key)) entry.key: entry.value,
  };
}

/// Menyimpan receipt dan semua itemnya dalam satu transaksi SQLite.
///
/// Jika salah satu item gagal, transaksi dibatalkan dan receipt tidak
/// tersimpan setengah jadi.
Future<int> insertReceiptWithItems(
  Database db,
  Receipt receipt,
  List<ReceiptItem> items,
) async {
  return db.transaction((txn) async {
    final receiptId = await txn.insert(
          'receipts',
          await receiptValuesForSchema(txn, receipt),
          conflictAlgorithm: ConflictAlgorithm.abort,
        );
    await txn.insert(
      'settings',
      {'key': 'last_receipt_no', 'value': receipt.receiptNo},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );

    final batch = txn.batch();
    for (final item in items) {
      final values = item.toMap();
      values['receipt_id'] = receiptId;
      values.remove('id');
      batch.insert('receipt_items', values);
    }
    await batch.commit(noResult: true);
    return receiptId;
  });
}

Future<String> lastReceiptNumber(Database db) async {
  final rows = await db.query(
    'settings',
    where: 'key = ?',
    whereArgs: ['last_receipt_no'],
    limit: 1,
  );
  if (rows.isEmpty) return '000000';
  return rows.first['value'] as String? ?? '000000';
}