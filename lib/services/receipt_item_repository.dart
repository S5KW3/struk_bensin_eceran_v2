import 'package:sqflite/sqflite.dart';

import '../models/receipt_item.dart';

/// Akses data baris item struk.
class ReceiptItemRepository {
  ReceiptItemRepository(this._db);

  final Database _db;

  static const String _receiptItemsTable = 'receipt_items';

  Future<List<ReceiptItem>> getItemsByReceiptId(int receiptId) async {
    final rows = await _db.query(
      _receiptItemsTable,
      where: 'receipt_id = ?',
      whereArgs: [receiptId],
      orderBy: 'id ASC',
    );
    return rows.map(ReceiptItem.fromMap).toList();
  }

  Future<void> insertItem(ReceiptItem item) async {
    await _db.insert(_receiptItemsTable, _insertMap(item));
  }

  Future<void> insertItems(List<ReceiptItem> items) async {
    if (items.isEmpty) return;

    await _db.transaction((txn) async {
      for (final item in items) {
        await txn.insert(_receiptItemsTable, _insertMap(item));
      }
    });
  }

  Future<void> deleteItemsByReceiptId(int receiptId) async {
    await _db.delete(
      _receiptItemsTable,
      where: 'receipt_id = ?',
      whereArgs: [receiptId],
    );
  }

  Map<String, Object?> _insertMap(ReceiptItem item) {
    return {
      'receipt_id': item.receiptId,
      'product_id': item.productId,
      'product_name': item.productName,
      'unit': item.unit,
      'quantity': item.quantity,
      'unit_price': item.unitPrice,
      'subtotal': item.subtotal,
    };
  }
}