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
  final TextEditingController _searchController = TextEditingController();
  String _query = '';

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
      builder: (dialogContext) => _ProductFormDialog(
        product: product,
        categories: _products
            .map((product) => product.category)
            .where((category) => category != null && category.isNotEmpty)
            .toSet()
            .toList()
          ..sort(),
      ),
    );
    if (updated == null || !mounted) return;
    await _saveProduct(updated, isEdit: true);
  }

  Future<void> _addProduct() async {
    final created = await showDialog<Product?>(
      context: context,
      builder: (dialogContext) => _ProductFormDialog(
        categories: _products
            .map((product) => product.category)
            .where((category) => category != null && category.isNotEmpty)
            .toSet()
            .toList()
          ..sort(),
      ),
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
        final dataSource = await _dataSource();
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

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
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

  List<Product> get _visibleProducts {
    final query = _query.trim().toLowerCase();
    if (query.isEmpty) return _products;
    return _products
        .where((product) => product.name.toLowerCase().contains(query))
        .toList();
  }

  Future<void> _toggleFavorite(Product product, bool favorite) async {
    final dataSource = await _dataSource();
    setState(() => _saving = true);
    try {
      await dataSource.updateProduct(
        product.copyWith(isFavorite: favorite),
      );
      if (!mounted) return;
      await _reload();
    } catch (error) {
      if (!mounted) return;
      _showMessage('Gagal mengubah favorit: $error', error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Produk')),
      body: _loading
          ? const Center(child: Text('Memuat produk...'))
          : _error == null
              ? Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                      child: TextField(
                        controller: _searchController,
                        onChanged: (value) => setState(() => _query = value),
                        textInputAction: TextInputAction.search,
                        decoration: InputDecoration(
                          hintText: 'Cari produk...',
                          prefixIcon: const Icon(Icons.search),
                          suffixIcon: _query.isEmpty
                              ? null
                              : IconButton(
                                  tooltip: 'Bersihkan pencarian',
                                  onPressed: () {
                                    _searchController.clear();
                                    setState(() => _query = '');
                                  },
                                  icon: const Icon(Icons.clear),
                                ),
                          border: const OutlineInputBorder(),
                        ),
                      ),
                    ),
                    Expanded(
                      child: _visibleProducts.isEmpty
                          ? Center(
                              child: Padding(
                                padding: const EdgeInsets.all(24),
                                child: Text(
                                  'Tidak ada produk yang cocok.',
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            )
                          : ListView.separated(
                              padding: const EdgeInsets.fromLTRB(16, 0, 16, 104),
                              itemCount: _visibleProducts.length,
                              separatorBuilder: (_, __) =>
                                  const Divider(height: 1),
                              itemBuilder: (context, index) {
                                final product = _visibleProducts[index];
                                return _ProductTile(
                                  product: product,
                                  busy: _saving,
                                  onEdit: () => _editProduct(product),
                                  onDelete: () => _deleteProduct(product),
                                  onToggleActive: (value) =>
                                      _setActive(product, value),
                                  onToggleFavorite: (value) =>
                                      _toggleFavorite(product, value),
                                );
                              },
                            ),
                    ),
                  ],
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
    required this.onToggleFavorite,
  });

  final Product product;
  final bool busy;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final ValueChanged<bool> onToggleActive;
  final ValueChanged<bool> onToggleFavorite;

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
                    '${product.unit} · ${formatRupiah(product.price)} · '
                    '${product.category == null || product.category!.isEmpty ? 'Tanpa kategori' : product.category!}',
                    style: Theme.of(context).textTheme.bodySmall,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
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
            IconButton(
              tooltip: product.isFavorite ? 'Hapus favorit' : 'Favoritkan',
              icon: Icon(
                product.isFavorite ? Icons.star : Icons.star_border,
                color: product.isFavorite ? const Color(0xFFF5B73C) : null,
              ),
              onPressed: busy ? null : () => onToggleFavorite(!product.isFavorite),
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
  const _ProductFormDialog({this.product, this.categories = const []});

  final Product? product;
  final List<String> categories;

  @override
  State<_ProductFormDialog> createState() => _ProductFormDialogState();
}

class _ProductFormDialogState extends State<_ProductFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _priceController;
  late final TextEditingController _unitController;
  late final TextEditingController _categoryController;
  bool _isFavorite = false;

  @override
  void initState() {
    super.initState();
    final product = widget.product;
    _nameController = TextEditingController(text: product?.name ?? '');
    _priceController =
        TextEditingController(text: product?.price.toString() ?? '');
    _unitController = TextEditingController(text: product?.unit ?? '');
    _categoryController =
        TextEditingController(text: product?.category ?? '');
    _isFavorite = product?.isFavorite ?? false;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _priceController.dispose();
    _unitController.dispose();
    _categoryController.dispose();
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
        category: _categoryController.text.trim().isEmpty
            ? null
            : _categoryController.text.trim(),
        isFavorite: _isFavorite,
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
              const SizedBox(height: 12),
              TextFormField(
                controller: _categoryController,
                textInputAction: TextInputAction.done,
                decoration: const InputDecoration(
                  labelText: 'Kategori',
                  hintText: 'Kosongkan untuk tanpa kategori',
                  border: OutlineInputBorder(),
                ),
              ),
              if (widget.categories.isNotEmpty) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: widget.categories
                      .where((category) => category.isNotEmpty)
                      .map(
                        (category) => ActionChip(
                          label: Text(category),
                          onPressed: () {
                            _categoryController.text = category;
                            setState(() {});
                          },
                        ),
                      )
                      .toList(),
                ),
              ],
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: _isFavorite,
                onChanged: (value) => setState(() => _isFavorite = value),
                title: const Text('Favorit'),
                subtitle: const Text('Tampil di chip Favorit beranda'),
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
