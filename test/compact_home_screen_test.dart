import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:struk_bensin_eceran/data/database_helper.dart';
import 'package:struk_bensin_eceran/models/product.dart';
import 'package:struk_bensin_eceran/screens/compact_home_screen.dart';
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


  Future<void> scrollTo(WidgetTester tester, Finder target) async {
    final listView = find.byType(ListView).first;
    final viewport = tester.getSize(listView);
    for (var index = 0; index < 100; index++) {
      final widgets = target.evaluate();
      if (widgets.isEmpty) {
        await tester.drag(listView, const Offset(0, 400));
        await tester.pump();
        continue;
      }
      final box = widgets.first.renderObject as RenderBox?;
      if (box == null) {
        await tester.drag(listView, const Offset(0, 400));
        await tester.pump();
        continue;
      }
      final center = box.localToGlobal(box.size.center(Offset.zero));
      if (center.dy >= 0 && center.dy <= viewport.height) return;
      final offset = center.dy > viewport.height
          ? const Offset(0, -400)
          : const Offset(0, 400);
      await tester.drag(listView, offset);
      await tester.pump();
    }
    fail('Gagal menggulir ke target');
  }

  Future<void> pumpScreen(WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 3000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await tester.runAsync(() async {
      await tester.pumpWidget(
        MaterialApp(
          home: CompactHomeScreen(helper: DatabaseHelper.forTesting(db)),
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
    expect(find.textContaining('Keranjang'), findsOneWidget);
    await scrollTo(tester, find.byKey(const Key('total-belanja')));
        expect(find.text('Total Belanja'), findsOneWidget);
        await scrollTo(tester, find.byKey(const Key('payment-card')));
        expect(find.text('Pembayaran'), findsOneWidget);
        await scrollTo(tester, find.byKey(const Key('save-only')));
        expect(find.text('Simpan saja'), findsOneWidget);
        expect(find.text('Cetak'), findsOneWidget);
        expect(find.text('Preview'), findsOneWidget);
  });

  testWidgets('menambah produk dari grid dan menghitung total', (tester) async {
    await pumpScreen(tester);

    await tester.tap(find.text('Pertalite'));
    await settle(tester);
    await tester.enterText(find.byKey(const Key('cart-volume')), '1.5');
    await tester.enterText(find.byKey(const Key('cart-total')), '15000');
        await scrollTo(tester, find.byKey(const Key('add-to-cart')));
                await tester.tap(find.byKey(const Key('add-to-cart')));
                await settle(tester);
                await scrollTo(tester, find.byKey(const Key('save-only')));

                expect(find.textContaining('Pertalite'), findsWidgets);
                expect(find.textContaining('Rp 15.000'), findsWidgets);
  });

  testWidgets('bayar sebagian menampilkan sisa dan menyimpan transaksi',
      (tester) async {
    await pumpScreen(tester);

    await tester.tap(find.text('Pertalite'));
    await settle(tester);
    await tester.enterText(find.byKey(const Key('cart-volume')), '1.5');
    await tester.enterText(find.byKey(const Key('cart-total')), '15000');
        await scrollTo(tester, find.byKey(const Key('add-to-cart')));
                await tester.tap(find.byKey(const Key('add-to-cart')));
                await settle(tester);

                await scrollTo(tester, find.text('Bayar Sebagian'));
                await tester.tap(find.text('Bayar Sebagian'));
                await settle(tester);
                await tester.enterText(find.byKey(const Key('customer-name')), 'Budi');
                await tester.enterText(find.byKey(const Key('amount-paid')), '10000');
                await settle(tester);
                await scrollTo(tester, find.textContaining('Sisa: Rp 5.000'));
                expect(find.textContaining('Sisa: Rp 5.000'), findsOneWidget);

                await scrollTo(tester, find.byKey(const Key('save-only')));
                await tester.tap(find.byKey(const Key('save-only')));
            await settle(tester);
    expect(find.textContaining('Struk tersimpan'), findsOneWidget);

    final rows = await db.query('receipts', orderBy: 'id DESC', limit: 1);
    expect(rows, isNotEmpty);
    expect(rows.first['paymentStatus'], 'partial');
    expect(rows.first['amountPaid'], 10000);
    expect(rows.first['amountDue'], 5000);
  });
}