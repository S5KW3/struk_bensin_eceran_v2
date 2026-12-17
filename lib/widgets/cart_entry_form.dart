import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/cart.dart';
import '../models/product.dart';
import '../utils/format.dart';

class CartEntryForm extends StatefulWidget {
  const CartEntryForm({
    super.key,
    required this.products,
    required this.onAdd,
    this.enabled = true,
  });

  final List<Product> products;
  final ValueChanged<CartItem> onAdd;
  final bool enabled;

  @override
  State<CartEntryForm> createState() => _CartEntryFormState();
}

class _CartEntryFormState extends State<CartEntryForm> {
  final GlobalKey<FormState> _formKey = GlobalKey<FormState>();
  final TextEditingController _priceController = TextEditingController();
  final TextEditingController _amountController = TextEditingController();
  Product? _selectedProduct;

  @override
  void initState() {
    super.initState();
    if (widget.products.isNotEmpty) {
      _selectedProduct = widget.products.first;
      _priceController.text = _selectedProduct!.price.toString();
    }
  }

  @override
  void dispose() {
    _priceController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  int _intFrom(String value) =>
      int.tryParse(value.replaceAll('.', '').replaceAll(' ', '')) ?? 0;

  void _selectProduct(Product? product) {
    setState(() {
      _selectedProduct = product;
      _priceController.text = product?.price.toString() ?? '';
    });
  }

  void _add() {
    if (!widget.enabled) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final product = _selectedProduct;
    if (product == null) return;

    final amount = _intFrom(_amountController.text);
    final unitPrice = _intFrom(_priceController.text);
    final quantity = calculateVolume(amount: amount, unitPrice: unitPrice);
    if (quantity <= 0) return;

    widget.onAdd(CartItem(
      productId: product.id!,
      productName: product.name,
      unit: product.unit,
      unitPrice: unitPrice,
      quantity: quantity,
      subtotal: amount,
    ));
    setState(() => _amountController.clear());
  }

  @override
  Widget build(BuildContext context) {
    if (widget.products.isEmpty) {
      return const Text('Belum ada produk aktif. Tambah produk di pengaturan.');
    }

    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DropdownButtonFormField<Product>(
            value: _selectedProduct,
            decoration: const InputDecoration(
              labelText: 'Produk',
              border: OutlineInputBorder(),
            ),
            items: [
              for (final product in widget.products)
                DropdownMenuItem(
                  value: product,
                  child: Text(
                    '${product.name} — ${formatRupiah(product.price)}/${product.unit}',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            validator: (value) => value == null ? 'Pilih produk' : null,
            onChanged: widget.enabled
                ? (value) => _selectProduct(value)
                : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            key: const Key('cart-price'),
            controller: _priceController,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: const InputDecoration(
              labelText: 'Harga Satuan',
              prefixText: 'Rp ',
              border: OutlineInputBorder(),
            ),
            onChanged: (_) => setState(() {}),
            validator: (value) {
              if (_intFrom(value ?? '') <= 0) {
                return 'Harga satuan harus lebih dari 0';
              }
              return null;
            },
          ),
          const SizedBox(height: 12),
          TextFormField(
            key: const Key('cart-amount'),
            controller: _amountController,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: const InputDecoration(
              labelText: 'Nominal / Volume',
              prefixText: 'Rp ',
              helperText: 'Volume dihitung dari Nominal / Harga Satuan.',
              border: OutlineInputBorder(),
            ),
            onChanged: (_) => setState(() {}),
            validator: (value) {
              if (_intFrom(value ?? '') <= 0) {
                return 'Nominal harus lebih dari 0';
              }
              return null;
            },
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: widget.enabled ? _add : null,
            child: const Text('+ Tambah to Keranjang'),
          ),
        ],
      ),
    );
  }
}