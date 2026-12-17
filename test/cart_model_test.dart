import 'package:flutter_test/flutter_test.dart';
import 'package:struk_bensin_eceran/models/cart.dart';

void main() {
  CartItem item({
    required int productId,
    required String name,
    required int price,
    required double quantity,
    required int subtotal,
  }) {
    return CartItem(
      productId: productId,
      productName: name,
      unit: 'L',
      unitPrice: price,
      quantity: quantity,
      subtotal: subtotal,
    );
  }

  test('tambah dua produk menghasilkan dua baris', () {
    final cart = ReceiptCart();

    expect(
      cart.add(item(productId: 1, name: 'PERTALITE', price: 10000, quantity: 2, subtotal: 20000)),
      isTrue,
    );
    expect(
      cart.add(item(productId: 2, name: 'PERTAMAX', price: 17500, quantity: 1, subtotal: 17500)),
      isTrue,
    );

    expect(cart.items, hasLength(2));
    expect(cart.count, 2);
    expect(cart.total, 37500);
  });

  test('produk sama digabung qty dan subtotal', () {
    final cart = ReceiptCart();

    cart.add(item(productId: 1, name: 'PERTALITE', price: 10000, quantity: 2, subtotal: 20000));
    cart.add(item(productId: 1, name: 'PERTALITE', price: 10000, quantity: 1.5, subtotal: 15000));

    expect(cart.items, hasLength(1));
    expect(cart.items.single.quantity, 3.5);
    expect(cart.items.single.subtotal, 35000);
    expect(cart.total, 35000);
  });

  test('hapus item dan kosongkan keranjang', () {
    final cart = ReceiptCart()
      ..add(item(productId: 1, name: 'PERTALITE', price: 10000, quantity: 2, subtotal: 20000))
      ..add(item(productId: 2, name: 'PERTAMAX', price: 17500, quantity: 1, subtotal: 17500));

    expect(cart.remove(1), isTrue);
    expect(cart.items, hasLength(1));
    expect(cart.total, 17500);

    cart.clear();
    expect(cart.isEmpty, isTrue);
    expect(cart.items, isEmpty);
    expect(cart.total, 0);
  });

  test('menolak qty atau subtotal tidak positif', () {
    final cart = ReceiptCart();

    expect(
      cart.add(item(productId: 1, name: 'PERTALITE', price: 10000, quantity: 0, subtotal: 0)),
      isFalse,
    );
    expect(
      cart.add(item(productId: 2, name: 'PERTAMAX', price: 17500, quantity: 1, subtotal: -1)),
      isFalse,
    );
    expect(cart.isEmpty, isTrue);
  });
}