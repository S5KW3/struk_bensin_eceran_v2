import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:struk_bensin_eceran/services/debt_repository.dart';

void main() {
  setUpAll(sqfliteFfiInit);

  test('DebtRepository menyaring utang dan menandai lunas', () async {
    final db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
    addTearDown(() => db.close());

    await db.execute('''
      CREATE TABLE receipts (
        id INTEGER PRIMARY KEY,
        receipt_no TEXT NOT NULL,
        amount INTEGER NOT NULL,
        customerName TEXT,
        paymentStatus TEXT NOT NULL DEFAULT 'paid',
        amountPaid INTEGER NOT NULL DEFAULT 0,
        amountDue INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE receipt_items (
        id INTEGER PRIMARY KEY,
        receipt_id INTEGER NOT NULL,
        subtotal INTEGER NOT NULL
      )
    ''');

    await db.insert('receipts', {
      'id': 1,
      'receipt_no': '000001',
      'amount': 100000,
      'customerName': 'Budi',
      'paymentStatus': 'partial',
      'amountPaid': 40000,
      'amountDue': 60000,
      'created_at': '2026-12-20T09:00:00',
    });
    await db.insert('receipt_items', {
      'id': 1,
      'receipt_id': 1,
      'subtotal': 100000,
    });

    final repository = DebtRepository(db);
    final debts = await repository.outstanding();

    expect(debts, hasLength(1));
    expect(debts.single.customerName, 'Budi');
    expect(debts.single.amountDue, 60000);

    await repository.markPaid(1);

    final rows = await db.query('receipts', where: 'id = ?', whereArgs: [1]);
    expect(rows.single['paymentStatus'], 'paid');
    expect(rows.single['amountPaid'], 100000);
    expect(rows.single['amountDue'], 0);
    expect(await repository.outstanding(), isEmpty);
  });
}