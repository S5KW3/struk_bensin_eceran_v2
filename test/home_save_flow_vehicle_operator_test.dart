import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:struk_bensin_eceran/data/database_helper.dart';
import 'package:struk_bensin_eceran/models/receipt.dart';
import 'package:struk_bensin_eceran/screens/home_screen.dart';
import 'package:struk_bensin_eceran/services/receipt_item_repository.dart';
import 'package:struk_bensin_eceran/services/transaction_csv.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  Future<void> pumpRepeated(
    WidgetTester tester,
    int count, [
    Duration duration = const Duration(milliseconds: 100),
  ]) async {
    for (var i = 0; i < count; i++) {
      await tester.pump(duration);
    }
  }

  testWidgets(
    'simpan UI menyimpan vehicle dan operator, lalu CSV memuat nilainya',
    (tester) async {
      final tempDir = await Directory.systemTemp.createTemp('home_save_');
      addTearDown(() => tempDir.delete(recursive: true));
      final db = await databaseFactoryFfi.openDatabase(
        p.join(tempDir.path, 'test.db'),
        options: OpenDatabaseOptions(
          version: 5,
          onCreate: DatabaseHelper.createSchema,
        ),
      );
      addTearDown(() => db.close());
      final helper = DatabaseHelper.forDatabase(db);

      await tester.pumpWidget(MaterialApp(home: HomeScreen(db: helper)));
      await pumpRepeated(tester, 40);

      await tester.ensureVisible(find.byKey(const Key('vehicle-no')));
      await tester.enterText(find.byKey(const Key('vehicle-no')), 'A 0000 ZZ');
      await tester.ensureVisible(find.byKey(const Key('operator-field')));
      await tester.enterText(
        find.byKey(const Key('operator-field')),
        'ARYA',
      );
      await tester.ensureVisible(find.byKey(const Key('cart-amount')));
      await tester.enterText(find.byKey(const Key('cart-amount')), '20000');
      await tester.tap(find.text('+ Tambah to Keranjang'));
      await pumpRepeated(tester, 10);

      await tester.ensureVisible(find.text('Simpan saja'));
      await tester.tap(find.text('Simpan saja'));
      await pumpRepeated(tester, 50, const Duration(milliseconds: 200));

      final rows = await db.query('receipts', orderBy: 'id DESC', limit: 1);
      expect(rows, hasLength(1));
      expect(rows.first['vehicle_no'], 'A 0000 ZZ');
      expect(rows.first['operator'], 'ARYA');

      final receipt = Receipt.fromMap(rows.first);
      final items = await ReceiptItemRepository(db)
          .getItemsByReceiptId(receipt.id!);
      expect(items, hasLength(1));

      final csv = TransactionCsv.build([receipt], items);
      expect(csv, contains('ARYA'));
      expect(csv, contains('A 0000 ZZ'));
    },
  );
}