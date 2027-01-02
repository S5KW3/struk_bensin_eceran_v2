import 'package:sqflite/sqflite.dart';

import '../models/product.dart';

/// Sumber data produk untuk UI. Memisahkan sumber dari implementasi SQLite
/// agar widget test bisa memakai fake tanpa membuka database.
abstract class ProductDataSource {
  Future<List<Product>> getAllProducts();
  Future<int> insertProduct(Product product);
  Future<void> updateProduct(Product product);
  Future<void> deleteProduct(int id);
  Future<void> setProductActive(int id, bool active);
}

/// Akses data untuk katalog produk dinamis.
class ProductRepository implements ProductDataSource {
  ProductRepository(this._db);

  final Database _db;

  static const String _productsTable = 'products';

  @override
  Future<List<Product>> getAllProducts() async {
    final rows = await _db.query(
      _productsTable,
      orderBy: 'sort_order ASC, name ASC',
    );
    return rows.map(Product.fromMap).toList();
  }

  Future<List<Product>> getActiveProducts() async {
    final rows = await _db.query(
      _productsTable,
      where: 'is_active = 1',
      orderBy: 'sort_order ASC, name ASC',
    );
    return rows.map(Product.fromMap).toList();
  }

  Future<Product?> getProductById(int id) async {
    final rows = await _db.query(
      _productsTable,
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return Product.fromMap(rows.first);
  }

  @override
  Future<int> insertProduct(Product product) async {
    final sortOrder = product.sortOrder ?? await _nextSortOrder();
    final now = DateTime.now().millisecondsSinceEpoch;

    return _db.insert(_productsTable, {
      'name': product.name,
      'price': product.price,
      'unit': product.unit,
      'is_active': product.isActive ? 1 : 0,
      'sort_order': sortOrder,
      'category': product.category,
      'is_favorite': product.isFavorite ? 1 : 0,
      'created_at': now,
      'updated_at': now,
    });
  }

  Future<int> _nextSortOrder() async {
    final rows = await _db.rawQuery(
      'SELECT COALESCE(MAX(sort_order), -1) + 1 AS sort_order '
      'FROM $_productsTable',
    );
    return rows.first['sort_order'] as int;
  }

  @override
  Future<void> updateProduct(Product product) async {
    final id = product.id;
    if (id == null) {
      throw ArgumentError('Product id wajib ada untuk update.');
    }

    final updated = await _db.update(
      _productsTable,
      {
        'name': product.name,
        'price': product.price,
        'unit': product.unit,
        'is_active': product.isActive ? 1 : 0,
        'sort_order': product.sortOrder ?? 0,
        'category': product.category,
        'is_favorite': product.isFavorite ? 1 : 0,
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      },
      where: 'id = ?',
      whereArgs: [id],
    );

    if (updated == 0) {
      throw StateError('Product tidak ditemukan: $id');
    }
  }

  @override
  Future<void> deleteProduct(int id) async {
    await _db.delete(_productsTable, where: 'id = ?', whereArgs: [id]);
  }

  @override
  Future<void> setProductActive(int id, bool active) async {
    await _db.update(
      _productsTable,
      {
        'is_active': active ? 1 : 0,
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> reorderProducts(List<int> orderedIds) async {
    if (orderedIds.isEmpty) return;

    await _db.transaction((txn) async {
      final now = DateTime.now().millisecondsSinceEpoch;
      final batch = txn.batch();
      for (var index = 0; index < orderedIds.length; index++) {
        batch.update(
          _productsTable,
          {'sort_order': index, 'updated_at': now},
          where: 'id = ?',
          whereArgs: [orderedIds[index]],
        );
      }
      await batch.commit(noResult: true);
    });
  }
}