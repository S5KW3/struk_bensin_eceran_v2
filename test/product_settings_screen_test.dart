import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:struk_bensin_eceran/data/database_helper.dart';
import 'package:struk_bensin_eceran/models/product.dart';
import 'package:struk_bensin_eceran/screens/product_settings_screen.dart';
import 'package:struk_bensin_eceran/services/product_repository.dart';

void main() {
  setUpAll(sqfliteFfiInit);

  late Directory directory;
  late Database db;
  late ProductRepository repository;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('product_ui_');
    db = await databaseFactoryFfi.openDatabase(
      p.join(directory.path, 'test.db'),
      options: OpenDatabaseOptions(
        version: 7,
        onCreate: DatabaseHelper.createSchema,
      ),
    );
    repository = ProductRepository(db);
  });

  tearDown(() async {
    await db.close();
    await directory.delete(recursive: true);
  });

  Future<void> seed() async {
    await repository.insertProduct(
      Product(name: 'Pertalite', price: 10000, unit: 'L'),
    );
    await repository.insertProduct(
      Product(name: 'Solar', price: 13000, unit: 'L'),
    );
  }

  Future<void> settle(WidgetTester tester) async {
      for (var index = 0; index < 80; index++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    Future<void> pressIcon(WidgetTester tester, Finder finder) async {
      final button = tester.widget<IconButton>(finder);
      expect(button.onPressed, isNotNull);
      button.onPressed!();
      await tester.pump();
    }

    Future<void> pressFilled(WidgetTester tester, Finder finder) async {
      final button = tester.widget<FilledButton>(finder);
      expect(button.onPressed, isNotNull);
      button.onPressed!();
      await tester.pump();
    }

    Future<void> pressText(WidgetTester tester, Finder finder) async {
      final button = tester.widget<TextButton>(finder);
      expect(button.onPressed, isNotNull);
      button.onPressed!();
      await tester.pump();
    }

    Future<void> pressSwitch(
      WidgetTester tester,
      Finder finder,
      bool value,
    ) async {
      final switchWidget = tester.widget<Switch>(finder);
      expect(switchWidget.onChanged, isNotNull);
      switchWidget.onChanged!(value);
      await tester.pump();
    }

    Future<void> waitForText(
      WidgetTester tester,
      String text, {
      bool shouldExist = true,
      int maxPumps = 200,
    }) async {
      for (var index = 0; index < maxPumps; index++) {
        await tester.pump(const Duration(milliseconds: 100));
        final exists = find.text(text).evaluate().isNotEmpty;
        if (exists == shouldExist) return;
      }
      fail('Teks "$text" tidak ${shouldExist ? "muncul" : "hilang"}');
    }

  Future<void> pumpScreen(WidgetTester tester) async {
    await tester.runAsync(() async {
      await tester.pumpWidget(
        MaterialApp(
          home: ProductSettingsScreen(
            database: Future<Database>.value(db),
          ),
        ),
      );
      await Future<void>.delayed(const Duration(seconds: 2));
      var loaded = false;
      for (var index = 0; index < 200; index++) {
        await tester.pump(const Duration(milliseconds: 100));
        if (find.byKey(const Key('edit-product')).evaluate().length >= 2) {
          loaded = true;
        }
      }
      if (!loaded) fail('Produk tidak termuat pada widget test');
    });
  }

  testWidgets('tombol CRUD muncul dan Edit membuka nilai produk',
      (tester) async {
    await seed();
    await pumpScreen(tester);

    expect(find.text('Pertalite'), findsOneWidget);
    expect(find.text('Solar'), findsOneWidget);
    expect(find.byKey(const Key('edit-product')), findsNWidgets(2));
    expect(find.byKey(const Key('delete-product')), findsNWidgets(2));
    expect(find.byKey(const Key('add-product')), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('edit-product')).first);
        await pressIcon(tester, find.byKey(const Key('edit-product')).first);
        await settle(tester);

        expect(find.text('Edit Produk'), findsOneWidget);
        final fields = find.byType(TextFormField);
        expect(fields, findsNWidgets(3));
        await tester.enterText(fields.at(0), 'Pertalite Premium');
        await tester.enterText(fields.at(1), '12500');
        await tester.enterText(fields.at(2), 'L');
        await pressFilled(tester, find.widgetWithText(FilledButton, 'Simpan'));
        await waitForText(tester, 'Pertalite Premium');
      });

  testWidgets('Tambah Produk menampilkan form kosong dan menyimpan',
      (tester) async {
    await seed();
    await pumpScreen(tester);

    await tester.ensureVisible(find.byKey(const Key('add-product')));
        await pressIcon(tester, find.byKey(const Key('add-product')));
        await settle(tester);

        expect(find.text('Tambah Produk'), findsOneWidget);
        final fields = find.byType(TextFormField);
        expect(fields, findsNWidgets(3));
        expect(
          tester.widget<TextFormField>(fields.at(0)).controller?.text,
          isEmpty,
        );

        await pressFilled(tester, find.widgetWithText(FilledButton, 'Simpan'));
        await settle(tester);
        expect(find.text('Nama produk wajib diisi'), findsOneWidget);
        expect(
          tester.widget<TextFormField>(fields.at(1)).controller?.text,
          isEmpty,
        );

        await tester.enterText(fields.at(0), 'Bensin Solar');
        await tester.enterText(fields.at(1), '25000');
        await tester.enterText(fields.at(2), 'L');
        await pressFilled(tester, find.widgetWithText(FilledButton, 'Simpan'));
        await waitForText(tester, 'Bensin Solar');
      });

  testWidgets('Simpan menolak nama kosong', (tester) async {
    await seed();
    await pumpScreen(tester);

    await tester.ensureVisible(find.byKey(const Key('add-product')));
        await pressIcon(tester, find.byKey(const Key('add-product')));
        await settle(tester);
        await pressFilled(tester, find.widgetWithText(FilledButton, 'Simpan'));
        await settle(tester);

        expect(find.text('Nama produk wajib diisi'), findsOneWidget);
      });

  testWidgets('Hapus menampilkan konfirmasi dan menghapus produk',
      (tester) async {
    await seed();
    await pumpScreen(tester);

    final deleteButtons = find.byKey(const Key('delete-product'));
    expect(deleteButtons, findsNWidgets(2));
    await tester.ensureVisible(deleteButtons.last);
        await pressIcon(tester, deleteButtons.last);
        await settle(tester);

        expect(find.text('Hapus Produk?'), findsOneWidget);
        await pressText(tester, find.widgetWithText(TextButton, 'Batal'));
        await settle(tester);
        expect(find.text('Solar'), findsOneWidget);

        await pressIcon(tester, deleteButtons.last);
        await settle(tester);
        await pressFilled(tester, find.widgetWithText(FilledButton, 'Hapus'));
        await waitForText(tester, 'Solar', shouldExist: false);
      });

  testWidgets('toggle aktif/nonaktif diperbarui dan daftar tetap ada',
      (tester) async {
    await seed();
    await pumpScreen(tester);

    final switches = find.byType(Switch);
    expect(switches, findsNWidgets(2));
    await pressSwitch(tester, switches.first, false);
        await waitForText(tester, 'Nonaktif');
        expect(find.byKey(const Key('edit-product')), findsNWidgets(2));
      });
}