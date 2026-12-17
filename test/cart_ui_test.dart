import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:struk_bensin_eceran/models/cart.dart';
import 'package:struk_bensin_eceran/models/product.dart';
import 'package:struk_bensin_eceran/widgets/cart_entry_form.dart';
import 'package:struk_bensin_eceran/widgets/cart_view.dart';
import 'package:struk_bensin_eceran/widgets/checkout_actions.dart';

void main() {
  testWidgets('tombol tambah ke keranjang memanggil callback dengan qty dan subtotal',
      (tester) async {
    CartItem? added;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: CartEntryForm(
              products: const [
                Product(id: 1, name: 'PERTALITE', price: 10000, unit: 'L'),
              ],
              onAdd: (item) => added = item,
            ),
          ),
        ),
      ),
    );

    expect(find.text('+ Tambah to Keranjang'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('cart-price')), '10000');
    await tester.enterText(find.byKey(const Key('cart-amount')), '20000');
    await tester.tap(find.text('+ Tambah to Keranjang'));
    await tester.pump();

    expect(added, isNotNull);
    expect(added!.quantity, 2);
    expect(added!.subtotal, 20000);
  });

  testWidgets('daftar keranjang menampilkan item, badge, dan pesan kosong',
      (tester) async {
    final cart = ReceiptCart()
      ..add(CartItem(
        productId: 1,
        productName: 'PERTALITE',
        unit: 'L',
        unitPrice: 10000,
        quantity: 2,
        subtotal: 20000,
      ));

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CartView(
            cart: cart,
            onRemove: (_) {},
            onClear: () {},
          ),
        ),
      ),
    );

    expect(find.text('Keranjang'), findsOneWidget);
    expect(find.text('1 item'), findsOneWidget);
    expect(find.textContaining('PERTALITE'), findsOneWidget);
    expect(find.textContaining('20.000'), findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CartView(
            cart: ReceiptCart(),
            onRemove: (_) {},
            onClear: () {},
          ),
        ),
      ),
    );

    expect(
      find.text(
        'Keranjang kosong. Pilih produk, isi nominal/jumlah, lalu tambah ke keranjang.',
      ),
      findsOneWidget,
    );
  });

  testWidgets('tombol aksi nonaktif saat keranjang kosong dan aktif saat ada item',
      (tester) async {
    Widget build({required bool enabled}) {
      return MaterialApp(
        home: Scaffold(
          body: Center(
            child: CheckoutActions(
              enabled: enabled,
              busy: false,
              onPreview: () {},
              onSave: () {},
              onPrint: () {},
            ),
          ),
        ),
      );
    }

    await tester.pumpWidget(build(enabled: false));
    expect(
      tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Cetak')).onPressed,
      isNull,
    );
    expect(
      tester.widget<OutlinedButton>(
        find.widgetWithText(OutlinedButton, 'Simpan saja'),
      ).onPressed,
      isNull,
    );

    await tester.pumpWidget(build(enabled: true));
    expect(
      tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Cetak')).onPressed,
      isNotNull,
    );
    expect(
      tester.widget<OutlinedButton>(
        find.widgetWithText(OutlinedButton, 'Simpan saja'),
      ).onPressed,
      isNotNull,
    );
  });
}