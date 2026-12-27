import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:sqflite/sqflite.dart';

import '../data/database_helper.dart';
import '../models/product.dart';
import '../services/product_repository.dart';
import '../utils/format.dart';

/// Daftar produk dan CRUD lengkap: tambah, edit, hapus, aktif/nonaktif.
class ProductSettingsScreen extends StatefulWidget {
  const ProductSettingsScreen({super.key, this.database, this.dataSource});

  /// Database untuk produksi. Bila [dataSource] diberikan, widget test
  /// memakai fake dan tidak membuka SQLite.
  final Future<Database>? database;
  final ProductDataSource? dataSource;

  @override
  State<ProductSettingsScreen> createState() => _ProductSettingsScreenState();
}

class _ProductSettingsScreenState extends State<ProductSettingsScreen> {
  List<Product> _products = const <Product>[];
  bool _loading = true;
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<ProductDataSource> _dataSource() async {
    final custom = widget.dataSource;
    if (custom != null) return custom;
    final db = await (widget.database ?? DatabaseHelper.instance.database);
    return ProductRepository(db);
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final dataSource = await _dataSource();
      final products = await dataSource.getAllProducts();
      if (!mounted) return;
      setState(() {
        _products = products;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Gagal memuat produk: $error';
      });
    }
  }

  Future<void> _reload() async {
    await _load();
  }

  Future<void> _saveProduct(Product product, {required bool isEdit}) async {
    final dataSource = await _dataSource();
    setState(() => _saving = true);
    try {
      if (isEdit) {
        await dataSource.updateProduct(product);
      } else {
        await dataSource.insertProduct(product);
      }
      if (!mounted) return;
      _showMessage(isEdit ? 'Produk diperbarui.' : 'Produk ditambahkan.');
      await _reload();
    } catch (error) {
      if (!mounted) return;
      _showMessage('Gagal menyimpan produk: $error', error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _editProduct(Product product) async {
    final updated = await showDialog<Product?>(
      context: context,
      builder: (dialogContext) => _ProductFormDialog(product: product),
    );
    if (updated == null || !mounted) return;
    await _saveProduct(updated, isEdit: true);
  }

  Future<void> _addProduct() async {
    final created = await showDialog<Product?>(
      context: context,
      builder: (dialogContext) => const _ProductFormDialog(),
    );
    if (created == null || !mounted) return;
    await _saveProduct(created, isEdit: false);
  }

  Future<void> _deleteProduct(Product product) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Hapus Produk?'),
        content: Text('${product.name} akan dihapus dari katalog.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
        print('DEBUG delete confirmed=$confirmed id=${product.id}');

        final dataSource = await _dataSource();
        print('DEBUG delete dataSource=$dataSource');
    setState(() => _saving = true);
    try {
      await dataSource.deleteProduct(product.id!);
      if (!mounted) return;
      _showMessage('Produk dihapus.');
      await _reload();
    } catch (error) {
      if (!mounted) return;
      _showMessage('Gagal menghapus produk: $error', error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _setActive(Product product, bool active) async {
    final dataSource = await _dataSource();
    setState(() => _saving = true);
    try {
      await dataSource.setProductActive(product.id!, active);
      if (!mounted) return;
      await _reload();
    } catch (error) {
      if (!mounted) return;
      _showMessage('Gagal mengubah status produk: $error', error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _showMessage(String message, {bool error = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: error ? Theme.of(context).colorScheme.error : null,
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Produk')),
      body: _loading
          ? const Center(child: Text('Memuat produk...'))
          : _error == null
              ? ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 104),
                  itemCount: _products.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (context, index) {
                    final product = _products[index];
                    return _ProductTile(
                      product: product,
                      busy: _saving,
                      onEdit: () => _editProduct(product),
                      onDelete: () => _deleteProduct(product),
                      onToggleActive: (value) => _setActive(product, value),
                    );
                  },
                )
              : Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _error!,
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 12),
                        OutlinedButton(
                          onPressed: _reload,
                          child: const Text('Coba Lagi'),
                        ),
                      ],
                    ),
                  ),
                ),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('add-product'),
        onPressed: _saving ? null : _addProduct,
        icon: const Icon(Icons.add),
        label: const Text('Tambah'),
      ),
    );
  }
}

class _ProductTile extends StatelessWidget {
  const _ProductTile({
    required this.product,
    required this.busy,
    required this.onEdit,
    required this.onDelete,
    required this.onToggleActive,
  });

  final Product product;
  final bool busy;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final ValueChanged<bool> onToggleActive;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
        child: Row(
          children: [
            const Icon(Icons.local_offer_outlined),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    product.name,
                    style: Theme.of(context).textTheme.titleSmall,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${product.unit} · ${formatRupiah(product.price)}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  Text(
                    product.isActive ? 'Aktif' : 'Nonaktif',
                    style: TextStyle(
                      fontSize: 11,
                      color: product.isActive
                          ? scheme.primary
                          : scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            Switch(
              value: product.isActive,
              onChanged: busy ? null : onToggleActive,
            ),
            IconButton(
              key: const Key('edit-product'),
              tooltip: 'Edit',
              icon: const Icon(Icons.edit_outlined),
              onPressed: busy ? null : onEdit,
            ),
            IconButton(
              key: const Key('delete-product'),
              tooltip: 'Hapus',
              icon: const Icon(Icons.delete_outline),
              onPressed: busy ? null : onDelete,
            ),
          ],
        ),
      ),
    );
  }
}

class _ProductFormDialog extends StatefulWidget {
  const _ProductFormDialog({this.product});

  final Product? product;

  @override
  State<_ProductFormDialog> createState() => _ProductFormDialogState();
}

class _ProductFormDialogState extends State<_ProductFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _priceController;
  late final TextEditingController _unitController;

  @override
  void initState() {
    super.initState();
    final product = widget.product;
    _nameController = TextEditingController(text: product?.name ?? '');
    _priceController =
        TextEditingController(text: product?.price.toString() ?? '');
    _unitController = TextEditingController(text: product?.unit ?? '');
  }

  @override
  void dispose() {
    _nameController.dispose();
    _priceController.dispose();
    _unitController.dispose();
    super.dispose();
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final product = widget.product;
    Navigator.of(context).pop(
      Product(
        id: product?.id,
        name: _nameController.text.trim(),
        price: int.parse(_priceController.text.trim()),
        unit: _unitController.text.trim(),
        isActive: product?.isActive ?? true,
        sortOrder: product?.sortOrder,
        createdAt: product?.createdAt ?? DateTime.now(),
        updatedAt: DateTime.now(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.product == null ? 'Tambah Produk' : 'Edit Produk'),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _nameController,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(
                  labelText: 'Nama Produk',
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Nama produk wajib diisi';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _priceController,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(
                  labelText: 'Harga Satuan',
                  prefixText: 'Rp ',
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  final parsed = int.tryParse(value?.trim() ?? '');
                  if (parsed == null || parsed <= 0) {
                    return 'Harga harus lebih dari 0';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: _unitController,
                textInputAction: TextInputAction.done,
                decoration: const InputDecoration(
                  labelText: 'Satuan',
                  hintText: 'L, kg, tabung, pcs',
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Satuan wajib diisi';
                  }
                  return null;
                },
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Batal'),
        ),
        FilledButton(
          onPressed: _submit,
          child: const Text('Simpan'),
        ),
      ],
    );
  }
}
