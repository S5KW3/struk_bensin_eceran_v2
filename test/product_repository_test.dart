import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:struk_bensin_eceran/data/database_helper.dart';
import 'package:struk_bensin_eceran/models/product.dart';
import 'package:struk_bensin_eceran/services/product_repository.dart';

void main() {
  setUpAll(sqfliteFfiInit);

  late Directory directory;
  late Database db;
  late ProductRepository repository;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('product_repo_');
    db = await databaseFactoryFfi.openDatabase(
      p.join(directory.path, 'test.db'),
      options: OpenDatabaseOptions(
        version: 8,
        onCreate: DatabaseHelper.createSchema,
      ),
    );
    repository = ProductRepository(db);
  });

  tearDown(() async {
    await db.close();
    await directory.delete(recursive: true);
  });

  test('insertProduct memakai sort_order max+1 dan mengisi timestamp',
      () async {
    final idA = await repository.insertProduct(
      Product(name: 'A', price: 1000, unit: 'L'),
    );
    final idB = await repository.insertProduct(
      Product(name: 'B', price: 2000, unit: 'kg'),
    );
    final idC = await repository.insertProduct(
      Product(name: 'C', price: 3000, unit: 'pcs', sortOrder: 10),
    );
    final idD = await repository.insertProduct(
      Product(name: 'D', price: 4000, unit: 'pcs'),
    );

    final a = await repository.getProductById(idA);
    final b = await repository.getProductById(idB);
    final c = await repository.getProductById(idC);
    final d = await repository.getProductById(idD);

    expect(a!.sortOrder, 0);
    expect(b!.sortOrder, 1);
    expect(c!.sortOrder, 10);
    expect(d!.sortOrder, 11);
    expect(a.createdAt, isNotNull);
    expect(a.updatedAt, isNotNull);
    expect(a.createdAt.isAfter(DateTime.utc(2020)), isTrue);
  });

  test('getAllProducts dan getActiveProducts memfilter is_active', () async {
    await repository.insertProduct(
      Product(name: 'Aktif', price: 1000, unit: 'L'),
    );
    await repository.insertProduct(
      Product(name: 'Nonaktif', price: 2000, unit: 'kg', isActive: false),
    );

    final all = await repository.getAllProducts();
    final active = await repository.getActiveProducts();

    expect(all.map((product) => product.name), ['Aktif', 'Nonaktif']);
    expect(active.map((product) => product.name), ['Aktif']);
  });

  test('updateProduct tidak mengubah created_at dan memperbarui updated_at',
      () async {
    final id = await repository.insertProduct(
      Product(name: 'Lama', price: 1000, unit: 'L'),
    );
    final original = await repository.getProductById(id);

    await Future<void>.delayed(const Duration(milliseconds: 5));
    await repository.updateProduct(
      original!.copyWith(
        name: 'Baru',
        price: 2000,
        unit: 'kg',
        isActive: false,
        sortOrder: 7,
      ),
    );

    final updated = await repository.getProductById(id);
    expect(updated!.name, 'Baru');
    expect(updated.price, 2000);
    expect(updated.unit, 'kg');
    expect(updated.isActive, isFalse);
    expect(updated.sortOrder, 7);
    expect(updated.createdAt, original.createdAt);
    expect(updated.updatedAt.isAfter(original.updatedAt), isTrue);
  });

  test('setProductActive bisa dinyalakan dan dimatikan', () async {
    final id = await repository.insertProduct(
      Product(name: 'Aktif', price: 1000, unit: 'L'),
    );
    final before = await repository.getProductById(id);
        await Future<void>.delayed(const Duration(milliseconds: 5));

        await repository.setProductActive(id, false);
    expect((await repository.getProductById(id))!.isActive, isFalse);
    expect(
      (await repository.getProductById(id))!.updatedAt.isAfter(
        before!.updatedAt,
      ),
      isTrue,
    );

    await repository.setProductActive(id, true);
    expect((await repository.getProductById(id))!.isActive, isTrue);
  });

  test('deleteProduct menghapus baris', () async {
    final id = await repository.insertProduct(
      Product(name: 'Hapus', price: 1000, unit: 'L'),
    );

    await repository.deleteProduct(id);

    expect(await repository.getProductById(id), isNull);
    expect(await repository.getAllProducts(), isEmpty);
  });

  test('Product.fromMap memakai default kategori dan favorit untuk data lama',
      () async {
    final product = Product.fromMap({
      'id': 1,
      'name': 'PERTALITE',
      'price': 13000,
      'unit': 'L',
      'is_active': 1,
      'sort_order': 0,
      'created_at': DateTime.utc(2026, 1, 1).millisecondsSinceEpoch,
      'updated_at': DateTime.utc(2026, 1, 1).millisecondsSinceEpoch,
    });

    expect(product.category, isNull);
    expect(product.isFavorite, isFalse);
  });

  test('insert dan update memuatkan category serta isFavorite', () async {
    final id = await repository.insertProduct(
      Product(
        name: 'Aditif',
        price: 5000,
        unit: 'L',
        category: 'Aditif',
        isFavorite: true,
      ),
    );

    final inserted = await repository.getProductById(id);
    expect(inserted!.category, 'Aditif');
    expect(inserted.isFavorite, isTrue);

    await repository.updateProduct(
      inserted.copyWith(category: 'Bahan Bakar', isFavorite: false),
    );
    final updated = await repository.getProductById(id);
    expect(updated!.category, 'Bahan Bakar');
    expect(updated.isFavorite, isFalse);
  });

  test('reorderProducts mengubah sort_order sesuai urutan dalam satu transaksi',
      () async {
    final idA = await repository.insertProduct(
      Product(name: 'A', price: 1000, unit: 'L'),
    );
    final idB = await repository.insertProduct(
      Product(name: 'B', price: 2000, unit: 'kg'),
    );
    final idC = await repository.insertProduct(
      Product(name: 'C', price: 3000, unit: 'pcs'),
    );

    await repository.reorderProducts([idC, idA, idB]);

    final all = await repository.getAllProducts();
    expect(all.map((product) => product.id), [idC, idA, idB]);
    expect(all.map((product) => product.sortOrder!), [0, 1, 2]);
  });
}