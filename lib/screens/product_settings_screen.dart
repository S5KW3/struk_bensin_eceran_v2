import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';

import '../models/product.dart';
import '../services/database_helper.dart';
import '../services/product_repository.dart';
import '../utils/format.dart';

/// Daftar produk aktif yang digunakan dalam formulir struk.
class ProductSettingsScreen extends StatelessWidget {
  const ProductSettingsScreen({super.key, this.database});

  final Future<Database>? database;

  Future<List<Product>> _loadProducts() async {
    final db = await (database ?? DatabaseHelper.instance.database);
    return ProductRepository(db).getActiveProducts();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Produk')),
      body: FutureBuilder<List<Product>>(
        future: _loadProducts(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Gagal memuat produk: ${snapshot.error}',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          final products = snapshot.data ?? const <Product>[];
          if (products.isEmpty) {
            return const Center(child: Text('Belum ada produk aktif'));
          }
          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: products.length,
            separatorBuilder: (_, _) => const Divider(),
            itemBuilder: (context, index) {
              final product = products[index];
              return ListTile(
                leading: const Icon(Icons.local_offer_outlined),
                title: Text(product.name),
                subtitle: Text('${product.unit} · ${formatRupiah(product.price)}'),
                trailing: const Icon(Icons.check_circle_outline),
              );
            },
          );
        },
      ),
    );
  }
}