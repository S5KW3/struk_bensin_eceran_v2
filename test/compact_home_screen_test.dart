import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:struk_bensin_eceran/data/database_helper.dart';
import 'package:struk_bensin_eceran/models/cart.dart';
import 'package:struk_bensin_eceran/models/product.dart';
import 'package:struk_bensin_eceran/screens/compact_home_screen.dart';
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
    for (var index = 0; index < 80; index++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> pumpScreen(
    WidgetTester tester, {
    Future<int> Function(CheckoutForm form, ReceiptCart cart)? saveOverride,
    Size screenSize = const Size(800, 5000),
  }) async {
    tester.view.physicalSize = screenSize;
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
    fail('Beranda compact tidak termuat');
  }

  Future<void> addItem(WidgetTester tester) async {
    await tester.tap(find.text('Pertalite'));
    await settle(tester);
    await tester.enterText(find.byKey(const Key('cart-volume')), '1');
    await tester.enterText(find.byKey(const Key('cart-total')), '10000');
    await settle(tester);
    await tester.tap(find.byKey(const Key('add-to-cart')));
    await settle(tester);
  }

  Future<void> fillMeta(WidgetTester tester) async {
    await tester.enterText(find.byKey(const Key('meta-pump')), '1');
    await tester.enterText(find.byKey(const Key('meta-receipt-no')), '0001');
    await settle(tester);
  }

  Future<void> tapSave(WidgetTester tester) async {
    final button = tester.widget<OutlinedButton>(
      find.byKey(const Key('save-only')),
    );
    expect(button.onPressed, isNotNull);
    await tester.tap(find.byKey(const Key('save-only')));
    for (var index = 0; index < 100; index++) {
      await tester.pump(const Duration(milliseconds: 100));
      if (find.textContaining('Struk tersimpan').evaluate().isNotEmpty) return;
    }
    fail('Snackbar Struk tersimpan tidak muncul');
  }

  testWidgets('beranda compact menampilkan field pelanggan dan meta rapat',
      (tester) async {
    await pumpScreen(tester);

    expect(find.byKey(const Key('vehicle-field')), findsOneWidget);
    expect(find.byKey(const Key('customer-name')), findsNothing);
    expect(find.text('Pilih produk'), findsOneWidget);
    expect(find.text('Pertalite'), findsOneWidget);
    expect(find.text('Solar'), findsOneWidget);
    expect(find.text('Total Belanja'), findsOneWidget);
    expect(find.text('Pembayaran'), findsOneWidget);
    expect(find.text('Simpan saja'), findsOneWidget);
    expect(find.text('Cetak'), findsOneWidget);
    expect(find.text('Preview'), findsOneWidget);

    final receipt = tester.getRect(find.byKey(const Key('meta-receipt-no')));
    final operator = tester.getRect(find.byKey(const Key('meta-operator')));
    final rowGap = operator.top - receipt.bottom;
    expect(rowGap, lessThanOrEqualTo(24), reason: 'gap baris meta=$rowGap');
    expect(
      operator.width,
      greaterThan(receipt.width),
      reason: 'Kasir harus full width',
    );

    final name = tester.widget<Text>(find.text('Pertalite'));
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

  testWidgets('tombol aksi tidak terpotong di lebar sempit', (tester) async {
    await pumpScreen(tester, screenSize: const Size(360, 5000));

    final cases = <Map<String, Object>>[
      {'key': const Key('preview'), 'label': 'Preview'},
      {'key': const Key('save-only'), 'label': 'Simpan saja'},
      {'key': const Key('print'), 'label': 'Cetak'},
    ];
    for (final testCase in cases) {
      final button = tester.getSize(find.byKey(testCase['key'] as Key));
      final label = tester.getSize(find.text(testCase['label'] as String));
      expect(
        button.width,
        greaterThanOrEqualTo(label.width + 24),
        reason:
            '${testCase['label']} terpotong: tombol ${button.width}, '
            'label ${label.width}',
      );
    }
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

  testWidgets('lunas tanpa nama tersimpan dengan customerName kosong',
      (tester) async {
    CheckoutForm? saved;
    await pumpScreen(
      tester,
      saveOverride: (form, cart) async {
        saved = form;
        return 1;
      },
    );

    await addItem(tester);
    await fillMeta(tester);
    await tapSave(tester);

    expect(saved, isNotNull);
    expect(saved!.vehicleNo, isEmpty);
    expect(saved!.customerName, isEmpty);
    expect(saved!.paymentStatus, 'paid');
  });

  testWidgets('lunas dengan Inah menyimpan vehicle dan customerName kosong',
      (tester) async {
    CheckoutForm? saved;
    await pumpScreen(
      tester,
      saveOverride: (form, cart) async {
        saved = form;
        return 1;
      },
    );

    await addItem(tester);
    await fillMeta(tester);
    await tester.enterText(find.byKey(const Key('vehicle-field')), 'Inah');
    await settle(tester);
    await tapSave(tester);

    expect(saved, isNotNull);
    expect(saved!.vehicleNo, 'Inah');
    expect(saved!.customerName, isEmpty);
    expect(saved!.paymentStatus, 'paid');
  });

  testWidgets('partial tanpa nama diblokir dan tidak menyimpan',
      (tester) async {
    var saveCalls = 0;
    await pumpScreen(
      tester,
      saveOverride: (form, cart) async {
        saveCalls++;
        return 1;
      },
    );

    await addItem(tester);
    await fillMeta(tester);
    await tester.tap(find.text('Bayar Sebagian'));
    await settle(tester);
    await tester.enterText(find.byKey(const Key('amount-paid')), '10000');
    await settle(tester);

    final saveButton = tester.widget<OutlinedButton>(
      find.byKey(const Key('save-only')),
    );
    expect(saveButton.onPressed, isNull);
    expect(saveCalls, 0);
  });

  testWidgets('partial dengan Budi menyimpan vehicle dan customerName sama',
      (tester) async {
    CheckoutForm? saved;
    await pumpScreen(
      tester,
      saveOverride: (form, cart) async {
        saved = form;
        return 1;
      },
    );

    await addItem(tester);
    await fillMeta(tester);
    await tester.tap(find.text('Bayar Sebagian'));
    await settle(tester);
    await tester.enterText(find.byKey(const Key('vehicle-field')), 'Budi');
    await tester.enterText(find.byKey(const Key('amount-paid')), '4000');
    await settle(tester);
    await tapSave(tester);

    expect(saved, isNotNull);
    expect(saved!.vehicleNo, 'Budi');
    expect(saved!.customerName, 'Budi');
    expect(saved!.paymentStatus, 'partial');
    expect(saved!.amountPaid, 4000);
  });

  testWidgets('bayar nanti dengan Inah menyimpan kedua field', (tester) async {
    CheckoutForm? saved;
    await pumpScreen(
      tester,
      saveOverride: (form, cart) async {
        saved = form;
        return 1;
      },
    );

    await addItem(tester);
    await fillMeta(tester);
    await tester.tap(find.text('Bayar Nanti'));
    await settle(tester);
    await tester.enterText(find.byKey(const Key('vehicle-field')), 'Inah');
    await settle(tester);
    await tapSave(tester);

    expect(saved, isNotNull);
    expect(saved!.vehicleNo, 'Inah');
    expect(saved!.customerName, 'Inah');
    expect(saved!.paymentStatus, 'unpaid');
    expect(saved!.amountPaid, isNull);
  });
}
