import '../models/receipt_item.dart';

/// Satu baris keranjang. [quantity] dan [subtotal] boleh berbeda bila harga
/// satuan berubah; [subtotal] adalah nominal yang dipakai saat menambah.
class CartItem {
  CartItem({
    required this.productId,
    required this.productName,
    required this.unit,
    required this.unitPrice,
    required this.quantity,
    required this.subtotal,
  });

  final int productId;
  final String productName;
  final String unit;
  final int unitPrice;
  double quantity;
  int subtotal;

  ReceiptItem toReceiptItem({required int receiptId}) {
    return ReceiptItem(
      receiptId: receiptId,
      productId: productId,
      productName: productName,
      unit: unit,
      quantity: quantity,
      unitPrice: unitPrice,
      subtotal: subtotal,
    );
  }
}

/// Keranjang sesi layar utama. Data hanya di memori; disimpan saat aksi
/// Simpan/Cetak dipakai.
class ReceiptCart {
  final List<CartItem> _items = <CartItem>[];

  List<CartItem> get items => List<CartItem>.unmodifiable(_items);
  int get count => _items.length;
  int get total => _items.fold<int>(0, (sum, item) => sum + item.subtotal);
  bool get isEmpty => _items.isEmpty;

  bool add(CartItem item) {
    if (item.productId <= 0 ||
        item.quantity <= 0 ||
        item.subtotal <= 0) {
      return false;
    }

    final index = _items.indexWhere((existing) => existing.productId == item.productId);
    if (index >= 0) {
      // Harga satuan tetap dari item pertama; subtotal menjumlahkan nominal
      // setiap penambahan, sesuai perilaku gabung yang diminta.
      _items[index].quantity += item.quantity;
      _items[index].subtotal += item.subtotal;
      return true;
    }

    _items.add(item);
    return true;
  }

  bool remove(int productId) {
    final index = _items.indexWhere((item) => item.productId == productId);
    if (index < 0) return false;
    _items.removeAt(index);
    return true;
  }

  void clear() => _items.clear();

  List<ReceiptItem> toReceiptItems({required int receiptId}) {
    return _items.map((item) => item.toReceiptItem(receiptId: receiptId)).toList();
  }
}