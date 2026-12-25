import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:struk_bensin_eceran/data/database_helper.dart';
import 'package:struk_bensin_eceran/models/product.dart';
import 'package:struk_bensin_eceran/screens/compact_home_screen.dart';
import 'package:struk_bensin_eceran/models/cart.dart';
import 'package:struk_bensin_eceran/services/checkout_submission.dart';
import 'package:struk_bensin_eceran/services/product_repository.dart';

void main() {
  setUpAll(sqfliteFfiInit);

  late Directory directory;
  late Database db;
  late ProductRepository repository;

  setUp(() async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    directory = await Directory.systemTemp.createTemp('compact_home_');
    db = await databaseFactoryFfi.openDatabase(
      p.join(directory.path, 'test.db'),
      options: OpenDatabaseOptions(
        version: 7,
        onCreate: DatabaseHelper.createSchema,
      ),
    );
    repository = ProductRepository(db);
    await repository.insertProduct(
      Product(name: 'Pertalite', price: 10000, unit: 'L'),
    );
    await repository.insertProduct(
      Product(name: 'Solar', price: 13000, unit: 'L'),
    );
  });

  tearDown(() async {
    await db.close();
    await directory.delete(recursive: true);
  });

  Future<void> settle(WidgetTester tester) async {
    // Timer.periodic memunculkan frame terus-menerus, jadi pumpAndSettle
    // tidak selesai. Cukup paksakan beberapa frame untuk memproses I/O dan animasi.
    for (var index = 0; index < 80; index++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }


  Future<void> pumpScreen(
    WidgetTester tester, {
    Future<int> Function(CheckoutForm form, ReceiptCart cart)? saveOverride,
  }) async {
    tester.view.physicalSize = const Size(800, 5000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      await tester.pumpWidget(
        MaterialApp(
          home: CompactHomeScreen(
            helper: DatabaseHelper.forTesting(db),
            saveOverride: saveOverride,
          ),
        ),
      );
      await Future<void>.delayed(const Duration(seconds: 2));
      for (var index = 0; index < 100; index++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    });
    await tester.pump();
    for (var index = 0; index < 300; index++) {
      await tester.pump(const Duration(milliseconds: 100));
      if (find.text('Struk Bensin Eceran').evaluate().isNotEmpty) return;
    }
    fail(
      'Beranda compact tidak termuat '
      '(progress=${find.byType(CircularProgressIndicator).evaluate().length}, '
      'appbars=${find.byType(AppBar).evaluate().length}, '
      'texts=${find.byType(Text).evaluate().length})',
    );
  }

  testWidgets('beranda compact menampilkan produk, keranjang, dan aksi',
      (tester) async {
    await pumpScreen(tester);

    expect(find.text('Struk Bensin Eceran'), findsOneWidget);
    expect(find.text('Pilih produk'), findsOneWidget);
    expect(find.text('Pertalite'), findsOneWidget);
    expect(find.text('Solar'), findsOneWidget);
    expect(find.textContaining('Keranjang'), findsWidgets);
    expect(find.text('Total Belanja'), findsOneWidget);
        expect(find.text('Pembayaran'), findsOneWidget);
        expect(find.text('Simpan saja'), findsOneWidget);
        expect(find.text('Cetak'), findsOneWidget);
        expect(find.text('Preview'), findsOneWidget);
  });

  testWidgets('meta grid rapat dan nama produk dua baris', (tester) async {
    await repository.insertProduct(
      Product(name: 'MINYAK TANAH', price: 20000, unit: 'L'),
    );
    await repository.insertProduct(
      Product(name: 'ARANG BRIKET', price: 25000, unit: 'KG'),
    );
    await repository.insertProduct(
      Product(name: 'GAS LPG 3KG', price: 18000, unit: 'KG'),
    );
    await pumpScreen(tester);

    final receipt = tester.getRect(find.byKey(const Key('meta-receipt-no')));
    final vehicle = tester.getRect(find.byKey(const Key('meta-vehicle')));
    final operator = tester.getRect(find.byKey(const Key('meta-operator')));
    final rowGap = vehicle.top - receipt.bottom;
    expect(rowGap, lessThanOrEqualTo(24), reason: 'gap baris meta=$rowGap');
    expect(
      operator.top - receipt.bottom,
      lessThanOrEqualTo(24),
      reason: 'gap baris meta=${operator.top - receipt.bottom}',
    );

    final name = tester.widget<Text>(find.text('MINYAK TANAH'));
    expect(name.maxLines, 2);
    expect(name.textAlign, TextAlign.center);

    final saveButton = tester.getSize(find.byKey(const Key('save-only')));
    final saveLabel = tester.getSize(find.text('Simpan saja'));
    expect(
      saveButton.width,
      greaterThanOrEqualTo(saveLabel.width + 24),
      reason: 'tombol simpan terlalu sempit',
    );
  });

  testWidgets('menambah produk dari grid dan menghitung total', (tester) async {
    await pumpScreen(tester);

    await tester.tap(find.text('Pertalite'));
    await settle(tester);
    await tester.enterText(find.byKey(const Key('cart-volume')), '1.5');
    await tester.enterText(find.byKey(const Key('cart-total')), '15000');
    await settle(tester);
    expect(
      tester
          .widget<TextFormField>(find.byKey(const Key('cart-volume')))
          .controller!
          .text,
      '1.5',
    );
    expect(
      tester
          .widget<TextFormField>(find.byKey(const Key('cart-total')))
          .controller!
          .text,
      '15000',
    );
    final addButton = tester.widget<FilledButton>(
      find.byKey(const Key('add-to-cart')),
    );
    expect(addButton.onPressed, isNotNull);
    await tester.tap(find.byKey(const Key('add-to-cart')));
                await settle(tester);

                expect(find.textContaining('Pertalite'), findsWidgets);
                expect(find.textContaining('Rp 15.000'), findsWidgets);
  });

  testWidgets(
    'bayar sebagian menampilkan sisa dan memanggil simpan',
    timeout: const Timeout(Duration(seconds: 60)),
    (tester) async {
      var saveCalls = 0;
      await pumpScreen(
        tester,
        saveOverride: (CheckoutForm form, ReceiptCart cart) async {
          saveCalls++;
          expect(cart.total, 15000);
          return 1;
        },
      );

    await tester.tap(find.text('Pertalite'));
    await settle(tester);
    await tester.enterText(find.byKey(const Key('cart-volume')), '1.5');
    await tester.enterText(find.byKey(const Key('cart-total')), '15000');
    await settle(tester);
    expect(
      tester
          .widget<TextFormField>(find.byKey(const Key('cart-volume')))
          .controller!
          .text,
      '1.5',
    );
    expect(
      tester
          .widget<TextFormField>(find.byKey(const Key('cart-total')))
          .controller!
          .text,
      '15000',
    );
    final addButton = tester.widget<FilledButton>(
      find.byKey(const Key('add-to-cart')),
    );
    expect(addButton.onPressed, isNotNull);
    await tester.tap(find.byKey(const Key('add-to-cart')));
                await settle(tester);

                await tester.tap(find.text('Bayar Sebagian'));
                await settle(tester);
                await tester.enterText(find.byKey(const Key('customer-name')), 'Budi');
                await tester.enterText(find.byKey(const Key('amount-paid')), '10000');
                await tester.enterText(find.byKey(const Key('meta-pump')), '1');
                await tester.enterText(
                  find.byKey(const Key('meta-receipt-no')),
                  '0001',
                );
                await settle(tester);
                expect(find.textContaining('Sisa: Rp 5.000'), findsOneWidget);
                final saveButton = tester.widget<OutlinedButton>(
                  find.byKey(const Key('save-only')),
                );
                expect(saveButton.onPressed, isNotNull);

                await tester.tap(find.byKey(const Key('save-only')));
                for (var index = 0; index < 100; index++) {
                  await tester.pump(const Duration(milliseconds: 100));
                  if (find.textContaining('Struk tersimpan').evaluate().isNotEmpty) {
                    break;
                  }
                }

    expect(saveCalls, 1, reason: 'simpan override harus dipanggil');
    expect(
      find.textContaining('Struk tersimpan'),
      findsOneWidget,
      reason: 'snackbar berhasil disimpan',
    );
    await tester.pump(const Duration(seconds: 5));
  });
}