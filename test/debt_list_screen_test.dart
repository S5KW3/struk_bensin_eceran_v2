import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:struk_bensin_eceran/data/database_helper.dart';
import 'package:struk_bensin_eceran/models/receipt.dart';
import 'package:struk_bensin_eceran/models/receipt_item.dart';
import 'package:struk_bensin_eceran/screens/debt_list_screen.dart';
import 'package:struk_bensin_eceran/services/debt_repository.dart';
import 'package:struk_bensin_eceran/services/receipt_writer.dart';

Future<void> _pumpUntil(
  WidgetTester tester,
  bool Function() condition, {
  Duration timeout = const Duration(seconds: 5),
}) async {
  final deadline = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(deadline)) {
    await tester.pump(const Duration(milliseconds: 100));
    if (condition()) return;
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
  fail('Timeout menunggu kondisi widget');
}

void main() {
  setUpAll(sqfliteFfiInit);

  testWidgets('Daftar Utang menandai lunas dan menghilangkan baris',
      (tester) async {
    final directory = await Directory.systemTemp.createTemp('debt_ui_');
    addTearDown(() => directory.delete(recursive: true));

    final db = await databaseFactoryFfi.openDatabase(
      p.join(directory.path, 'test.db'),
      options: OpenDatabaseOptions(
        version: 6,
        onCreate: DatabaseHelper.createSchema,
      ),
    );
    addTearDown(() => db.close());

    final partialId = await insertReceiptWithItems(
      db,
      _receipt(
        receiptNo: '000001',
        amount: 100000,
        customerName: 'Budi',
        paymentStatus: 'partial',
        amountPaid: 40000,
        amountDue: 60000,
        createdAt: DateTime(2026, 12, 20, 9, 0),
      ),
      [_item(receiptId: 0, subtotal: 100000)],
    );
    await insertReceiptWithItems(
      db,
      _receipt(
        receiptNo: '000002',
        amount: 70000,
        customerName: 'Ani',
        paymentStatus: 'unpaid',
        amountPaid: 0,
        amountDue: 70000,
        createdAt: DateTime(2026, 12, 20, 10, 0),
      ),
      [_item(receiptId: 0, subtotal: 70000)],
    );
    await insertReceiptWithItems(
      db,
      _receipt(
        receiptNo: '000003',
        amount: 50000,
        customerName: 'Citra',
        paymentStatus: 'paid',
        amountPaid: 50000,
        amountDue: 0,
        createdAt: DateTime(2026, 12, 20, 11, 0),
      ),
      [_item(receiptId: 0, subtotal: 50000)],
    );

    await tester.runAsync(() async {
      await tester.pumpWidget(
        MaterialApp(home: DebtListScreen(repository: DebtRepository(db))),
      );
      await _pumpUntil(
        tester,
        () => find.byType(CircularProgressIndicator).evaluate().isEmpty,
      );

      expect(find.text('Budi'), findsOneWidget);
      expect(find.text('Ani'), findsOneWidget);
      expect(find.text('Citra'), findsNothing);

      await tester.tap(find.byKey(ValueKey('mark-paid-$partialId')));
      await _pumpUntil(
        tester,
        () => find.text('Budi').evaluate().isEmpty,
      );

      expect(find.text('Budi'), findsNothing);
      expect(find.text('Ani'), findsOneWidget);

      final row = (await db.query(
        'receipts',
        where: 'id = ?',
        whereArgs: [partialId],
      ))
          .single;
      expect(row['paymentStatus'], 'paid');
      expect(row['amountPaid'], 100000);
      expect(row['amountDue'], 0);
    });
  });
}

Receipt _receipt({
  required String receiptNo,
  required int amount,
  required String? customerName,
  required String paymentStatus,
  required int amountPaid,
  required int amountDue,
  required DateTime createdAt,
}) {
  return Receipt(
    id: null,
    receiptNo: receiptNo,
    storeName: 'Toko Test',
    storeAddress: 'Jl. Test 1',
    storePhone: '081234567890',
    createdAt: createdAt,
    pumpNo: '01',
    grade: 'PERTALITE',
    volume: 2,
    unitPrice: 10000,
    amount: amount,
    vehicleNo: 'B 1234 XY',
    customerName: customerName,
    paymentStatus: paymentStatus,
    amountPaid: amountPaid,
    amountDue: amountDue,
  );
}

ReceiptItem _item({
  required int receiptId,
  required int subtotal,
}) {
  return ReceiptItem(
    receiptId: receiptId,
    productId: 1,
    productName: 'PERTALITE',
    unit: 'L',
    quantity: 2,
    unitPrice: 10000,
    subtotal: subtotal,
  );
}