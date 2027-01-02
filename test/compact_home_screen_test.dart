import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:struk_bensin_eceran/data/database_helper.dart';
import 'package:struk_bensin_eceran/models/cart.dart';
import 'package:struk_bensin_eceran/models/product.dart';
import 'package:struk_bensin_eceran/models/payment_status.dart';
import 'package:struk_bensin_eceran/screens/compact_home_screen.dart';
import 'package:struk_bensin_eceran/services/checkout_submission.dart';
import 'package:struk_bensin_eceran/services/product_repository.dart';
import 'package:struk_bensin_eceran/screens/store_settings_screen.dart';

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
        version: 8,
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
        await repository.insertProduct(
          Product(name: 'MINYAK TANAH', price: 12000, unit: 'L'),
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

    Future<void> pumpBrief(WidgetTester tester) async {
      for (var index = 0; index < 4; index++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

  Future<void> pumpScreen(
      WidgetTester tester, {
      Future<int> Function(CheckoutForm form, ReceiptCart cart)? saveOverride,
      double width = 800,
    }) async {
      tester.view.physicalSize = Size(width, 5000);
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
        for (var index = 0; index < 200; index++) {
          if (find.byKey(const Key('product-grid-item')).evaluate().isNotEmpty ||
              find.byKey(const Key('product-list-item')).evaluate().isNotEmpty ||
              find.text('Tidak ada produk yang cocok').evaluate().isNotEmpty) {
            break;
          }
          await tester.pump(const Duration(milliseconds: 100));
        }
      });
      await tester.pumpAndSettle();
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
      await tester.enterText(find.byKey(const Key('meta-operator')), 'Kasir');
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

  testWidgets('beranda compact menampilkan header, meta 3 kolom, dan form',
        (tester) async {
      await pumpScreen(tester);

      expect(find.byKey(const Key('app-bar-store')), findsOneWidget);
      expect(find.byKey(const Key('app-bar-store-avatar')), findsOneWidget);
      expect(find.text('SPBU MINI 47-42100'), findsOneWidget);
      expect(find.textContaining('Ahmad Yani'), findsOneWidget);

      expect(find.byKey(const Key('meta-grid')), findsOneWidget);
      expect(find.byKey(const Key('meta-receipt-no')), findsOneWidget);
      expect(find.byKey(const Key('meta-pump')), findsOneWidget);
      expect(find.byKey(const Key('meta-operator')), findsOneWidget);

      final receipt = tester.getRect(find.byKey(const Key('meta-receipt-no')));
      final pump = tester.getRect(find.byKey(const Key('meta-pump')));
      final operator = tester.getRect(find.byKey(const Key('meta-operator')));
      expect(receipt.top, closeTo(pump.top, 1));
      expect(pump.top, closeTo(operator.top, 1));
      expect(receipt.left, lessThan(pump.left));
      expect(pump.left, lessThan(operator.left));
      expect(receipt.width, closeTo(pump.width, 1));
      expect(pump.width, closeTo(operator.width, 1));

      final meta = tester.getRect(find.byKey(const Key('meta-grid')));
      final productTitle = tester.getRect(find.text('Pilih produk'));
      expect(meta.bottom, lessThan(productTitle.top));

      expect(find.descendant(of: find.byKey(const Key('meta-grid')),
          matching: find.byKey(const Key('vehicle-field'))), findsNothing);
      expect(find.byKey(const Key('vehicle-field')), findsOneWidget);
      expect(find.text('Nopol/Pembeli'), findsOneWidget);

      expect(find.text('Tambah ke Keranjang'), findsOneWidget);
      expect(find.text('+ Tambah ke Keranjang'), findsNothing);

      expect(find.text('MINYAK TANAH'), findsOneWidget);
      final longName = tester.widget<Text>(find.text('MINYAK TANAH'));
      expect(longName.maxLines, 2);
      expect(longName.textAlign, TextAlign.center);

      expect(find.text('Pilih produk'), findsOneWidget);
      expect(find.text('Total Belanja'), findsOneWidget);
      expect(find.text('Pembayaran'), findsOneWidget);
      expect(find.text('Simpan saja'), findsOneWidget);
      expect(find.text('Cetak'), findsOneWidget);
      expect(find.text('Preview'), findsOneWidget);

      final saveButton = tester.getSize(find.byKey(const Key('save-only')));
      final saveLabel = tester.getSize(find.text('Simpan saja'));
      expect(
        saveButton.width,
        greaterThanOrEqualTo(saveLabel.width + 24),
        reason: 'tombol simpan terlalu sempit',
      );
    });

    testWidgets('header AppBar tap membuka layar Toko', (tester) async {
      await pumpScreen(tester);
      expect(find.byType(StoreSettingsScreen), findsNothing);

      await tester.tap(find.byKey(const Key('app-bar-store')));
          for (var index = 0; index < 60; index++) {
            await tester.pump(const Duration(milliseconds: 100));
            if (find.byType(StoreSettingsScreen).evaluate().isNotEmpty) {
              return;
            }
          }
          fail('Tap header tidak membuka layar Toko');
    });

    testWidgets('tombol tambah tidak memakai plus ganda', (tester) async {
      await pumpScreen(tester);

      expect(find.text('Tambah ke Keranjang'), findsOneWidget);
      expect(find.text('+ Tambah ke Keranjang'), findsNothing);
      expect(
              find.descendant(
                of: find.byKey(const Key('add-to-cart')),
                matching: find.byIcon(Icons.add),
              ),
              findsOneWidget,
            );
    });

    testWidgets('nama produk panjang memakai dua baris di grid sempit',
            (tester) async {
          await pumpScreen(tester, width: 360);

          final longName = tester.widget<Text>(find.text('MINYAK TANAH'));
          expect(longName.maxLines, 2);
          expect(longName.textAlign, TextAlign.center);
        });

        testWidgets('header keranjang menaruh Kosongkan di kanan pada grid sempit',
            (tester) async {
          await pumpScreen(tester, width: 360);
          await addItem(tester);

          final titleWidget = tester.widget<Text>(find.text('Keranjang'));
                expect(titleWidget.maxLines, 1);
                expect(titleWidget.softWrap, false);

                final title = tester.getRect(find.text('Keranjang'));
                final clear = tester.getRect(find.text('Kosongkan'));
                expect(tester.getSize(find.text('Keranjang')).height, lessThanOrEqualTo(32));
                expect(clear.left, greaterThan(title.right));
                expect(clear.top, closeTo(title.top, 4));
        });

        testWidgets('baru action row tidak terpotong di grid sempit',
            (tester) async {
          await pumpScreen(tester, width: 360);

          final cases = <List<String>>[
            ['preview', 'Preview'],
            ['save-only', 'Simpan saja'],
            ['print', 'Cetak'],
          ];
          for (final caseItem in cases) {
            final button = tester.getSize(find.byKey(Key(caseItem[0])));
            final label = tester.getSize(find.text(caseItem[1]));
            expect(
              button.width,
              greaterThanOrEqualTo(label.width + 24),
              reason: 'tombol ${caseItem[0]} terlalu sempit',
            );
          }
        });

        testWidgets('info status pembayaran dinamis', (tester) async {
          await pumpScreen(tester);
          await addItem(tester);
          expect(find.text('Status: Lunas — sisa Rp 0'), findsOneWidget);

          await tester.tap(find.text('Bayar Sebagian'));
          await settle(tester);
          await tester.enterText(find.byKey(const Key('amount-paid')), '4000');
          await settle(tester);

          expect(find.textContaining('Status: Bayar Sebagian'), findsOneWidget);
          expect(find.textContaining('sisa Rp 6.000'), findsOneWidget);
        });

  testWidgets('segmented control opsi utuh pada grid sempit',
        (tester) async {
      await pumpScreen(tester, width: 360);

      final label = tester.widget<Text>(find.text('Bayar Sebagian'));
      expect(label.maxLines, 1);
      expect(label.softWrap, false);
      expect(
              tester.getSize(find.text('Bayar Sebagian')).height,
              lessThanOrEqualTo(24),
              reason: 'label Bayar Sebagian terpotong/wrap',
            );
            final segmented = tester.getSize(find.byType(SegmentedButton<PaymentStatus>));
            expect(segmented.height, greaterThanOrEqualTo(38));
            expect(segmented.width, greaterThan(300));
            expect(find.text('Lunas'), findsOneWidget);
            expect(find.text('Bayar Nanti'), findsOneWidget);
    });

    testWidgets('label floating meta konsisten pada grid sempit',
        (tester) async {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'label_pump': 'Meja',
        'label_operator': 'Kasir/Operator',
      });
      await pumpScreen(tester, width: 360);

      expect(find.text('Nomor Resi'), findsOneWidget);
      expect(find.text('Meja'), findsOneWidget);
      expect(find.text('Kasir/Operator'), findsOneWidget);
    });

    testWidgets('validasi kasir kosong menolak simpan/preview/cetak',
        (tester) async {
      var saves = 0;
      await pumpScreen(
        tester,
        saveOverride: (form, cart) async {
          saves++;
          return 1;
        },
      );
      await addItem(tester);
      await tester.enterText(find.byKey(const Key('meta-operator')), '');
      await settle(tester);

      for (final key in ['save-only', 'preview', 'print']) {
        saves = 0;
        await tester.tap(find.byKey(Key(key)));
                await pumpBrief(tester);
                expect(saves, 0, reason: 'tombol $key tidak boleh menyimpan');
        expect(
                  find.textContaining('Kasir/Operator wajib diisi'),
                  findsWidgets,
                );
      }
    });

    testWidgets('validasi meja kosong menolak simpan/preview/cetak',
        (tester) async {
      var saves = 0;
      await pumpScreen(
        tester,
        saveOverride: (form, cart) async {
          saves++;
          return 1;
        },
      );
      await addItem(tester);
      await tester.enterText(find.byKey(const Key('meta-pump')), '');
      await settle(tester);

      for (final key in ['save-only', 'preview', 'print']) {
        saves = 0;
        await tester.tap(find.byKey(Key(key)));
                await pumpBrief(tester);
                expect(saves, 0, reason: 'tombol $key tidak boleh menyimpan');
        expect(find.textContaining('Meja wajib diisi'), findsWidgets);
      }
    });

    testWidgets('validasi nomor resi huruf menolak simpan/preview/cetak',
        (tester) async {
      var saves = 0;
      await pumpScreen(
        tester,
        saveOverride: (form, cart) async {
          saves++;
          return 1;
        },
      );
      await addItem(tester);
      await tester.enterText(find.byKey(const Key('meta-receipt-no')), 'ABC');
      await settle(tester);

      for (final key in ['save-only', 'preview', 'print']) {
        saves = 0;
        await tester.tap(find.byKey(Key(key)));
                await pumpBrief(tester);
                expect(saves, 0, reason: 'tombol $key tidak boleh menyimpan');
        expect(
          find.textContaining('Nomor resi harus angka'),
          findsWidgets,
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

  testWidgets('katalog: search memfilter dan kosongkan', (tester) async {
    await pumpScreen(tester);

    await tester.enterText(find.byKey(const Key('product-search')), 'pertalite');
    await tester.pumpAndSettle();

    expect(find.text('Pertalite'), findsOneWidget);
    expect(find.text('Solar'), findsNothing);

    await tester.tap(find.byKey(const Key('product-search-clear')));
    await tester.pumpAndSettle();

    expect(find.text('Pertalite'), findsOneWidget);
    expect(find.text('Solar'), findsOneWidget);
  });

  testWidgets('katalog: chip kategori memfilter produk', (tester) async {
    await repository.insertProduct(
      Product(name: 'Aditif Ceria', price: 5000, unit: 'L', category: 'Aditif'),
    );
    await pumpScreen(tester);

    await tester.tap(find.widgetWithText(FilterChip, 'Aditif'));
    await tester.pumpAndSettle();

    expect(find.text('Aditif Ceria'), findsOneWidget);
    expect(find.text('Pertalite'), findsNothing);
  });

  testWidgets('katalog: chip Favorit memfilter produk favorit', (tester) async {
    await repository.insertProduct(
      Product(
        name: 'Favorit Bulanan',
        price: 5000,
        unit: 'L',
        isFavorite: true,
      ),
    );
    await pumpScreen(tester);

    await tester.tap(find.widgetWithText(FilterChip, '★ Favorit'));
    await tester.pumpAndSettle();

    expect(find.text('Favorit Bulanan'), findsOneWidget);
    expect(find.text('Pertalite'), findsNothing);
  });

  testWidgets('katalog: toggle ke List menampilkan satu baris per produk',
      (tester) async {
    await pumpScreen(tester);

    await tester.tap(find.text('List'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('product-list-item')), findsNWidgets(3));
    expect(find.byKey(const Key('product-grid-item')), findsNothing);
  });

  testWidgets('katalog: sort Termurah mengurutkan dari harga terendah',
      (tester) async {
    await repository.insertProduct(
      Product(name: 'Zeta Murah', price: 5000, unit: 'L'),
    );
    await pumpScreen(tester);

    await tester.tap(find.byKey(const Key('product-sort')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Termurah'));
    await tester.pumpAndSettle();

    final zetaTop = tester.getTopLeft(find.text('Zeta Murah')).dy;
    final solarTop = tester.getTopLeft(find.text('Solar')).dy;
    expect(zetaTop, lessThan(solarTop));
  });

  testWidgets('katalog: toggle favorit tersimpan ke database', (tester) async {
    await repository.insertProduct(
      Product(name: 'Favorit Baru', price: 1000, unit: 'L'),
    );
    await pumpScreen(tester);

    await tester.tap(find.byTooltip('Favoritkan').first);
    await tester.pumpAndSettle();

    final products = await repository.getAllProducts();
    expect(products.any((product) => product.isFavorite), isTrue);
    expect(find.byIcon(Icons.star), findsOneWidget);
  });

  testWidgets('katalog: search tanpa hasil menampilkan empty state',
      (tester) async {
    await pumpScreen(tester);

    await tester.enterText(find.byKey(const Key('product-search')), 'xyz');
    await tester.pumpAndSettle();

    expect(find.text('Tidak ada produk yang cocok.'), findsOneWidget);
    expect(find.text('Pertalite'), findsNothing);
  });
}
