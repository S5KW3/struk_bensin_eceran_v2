import 'package:flutter/material.dart';

import '../models/cart.dart';
import '../utils/format.dart';

class CartView extends StatelessWidget {
  const CartView({
    super.key,
    required this.cart,
    required this.onRemove,
    required this.onClear,
    this.busy = false,
  });

  final ReceiptCart cart;
  final ValueChanged<CartItem> onRemove;
  final VoidCallback onClear;
  final bool busy;

  Future<void> _confirmClear(BuildContext context) async {
    if (cart.isEmpty) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Kosongkan keranjang?'),
        content: const Text('Semua item di keranjang akan dihapus.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Kosongkan'),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) onClear();
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                const Text(
                                                                  'Keranjang',
                                                                  maxLines: 1,
                                                                  softWrap: false,
                                                                  style: TextStyle(fontWeight: FontWeight.bold),
                                                                ),
                                const Spacer(),
                                TextButton(
                                  onPressed: busy || cart.isEmpty ? null : () => _confirmClear(context),
                                  child: const Text(
                                    'Kosongkan',
                                    style: TextStyle(fontSize: 12),
                                  ),
                                ),
                              ],
                            ),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: Chip(
                                label: Text('${cart.count} item'),
                                visualDensity: VisualDensity.compact,
                              ),
                            ),
                          ],
                        ),
            if (cart.isEmpty)
              const Padding(
                              padding: EdgeInsets.only(top: 8, bottom: 8),
                              child: Text(
                                'Keranjang kosong. Pilih produk, isi nominal/jumlah, '
                                'lalu tambah ke keranjang.',
                              ),
                            )
            else
              for (final item in cart.items)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(item.productName),
                  subtitle: Text(
                    '${formatVolume(item.quantity)} ${item.unit} × '
                    '${formatRupiah(item.unitPrice)}',
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Text(
                        formatRupiah(item.subtotal),
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      IconButton(
                        onPressed: busy ? null : () => onRemove(item),
                        tooltip: 'Hapus',
                        icon: const Icon(Icons.delete_outline),
                        iconSize: 18,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                      ),
                    ],
                  ),
                ),
          ],
        ),
      ),
    );
  }
}