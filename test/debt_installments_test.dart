import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:struk_bensin_eceran/data/database_helper.dart';
import 'package:struk_bensin_eceran/models/receipt.dart';
import 'package:struk_bensin_eceran/models/receipt_item.dart';
import 'package:struk_bensin_eceran/services/debt_repository.dart';
import 'package:struk_bensin_eceran/services/receipt_writer.dart';

void main() {
  setUpAll(sqfliteFfiInit);

  test('recordPayment menambah payment dan mengupdate sisa secara atomik',
      () async {
    final db = await _openDebtDb();
    addTearDown(() => db.close());
    final receiptId = await _insertDebt(db, total: 20000, paid: 0, due: 20000);
    final repository = DebtRepository(db);

    final paymentId = await repository.recordPayment(
      receiptId: receiptId,
      amount: 10000,
      paidAt: DateTime(2026, 12, 23, 10),
    );

    expect(paymentId, isNotNull);
    final row = (await db.query('receipts', where: 'id = ?', whereArgs: [receiptId]))
        .single;
    expect(row['amountPaid'], 10000);
    expect(row['amountDue'], 10000);
    expect(row['paymentStatus'], 'partial');

    final payments = await repository.getPayments(receiptId);
    expect(payments, hasLength(1));
    expect(payments.single.amount, 10000);
  });

  test('pembayaran kedua sampai sisa nol membuat status lunas', () async {
    final db = await _openDebtDb();
    addTearDown(() => db.close());
    final receiptId = await _insertDebt(db, total: 20000, paid: 0, due: 20000);
    final repository = DebtRepository(db);

    await repository.recordPayment(
      receiptId: receiptId,
      amount: 10000,
      paidAt: DateTime(2026, 12, 23, 10),
    );
    await repository.recordPayment(
      receiptId: receiptId,
      amount: 10000,
      paidAt: DateTime(2026, 12, 24, 11),
    );

    final row = (await db.query('receipts', where: 'id = ?', whereArgs: [receiptId]))
        .single;
    expect(row['amountPaid'], 20000);
    expect(row['amountDue'], 0);
    expect(row['paymentStatus'], 'paid');
    expect((await repository.getPayments(receiptId)), hasLength(2));
  });

  test('recordPayment menolak jumlah melebihi sisa tanpa mengubah receipt',
      () async {
    final db = await _openDebtDb();
    addTearDown(() => db.close());
    final receiptId = await _insertDebt(db, total: 20000, paid: 10000, due: 10000);
    final repository = DebtRepository(db);

    await expectLater(
      repository.recordPayment(
        receiptId: receiptId,
        amount: 10001,
        paidAt: DateTime(2026, 12, 23, 10),
      ),
      throwsStateError,
    );

    final row = (await db.query('receipts', where: 'id = ?', whereArgs: [receiptId]))
        .single;
    expect(row['amountPaid'], 10000);
    expect(row['amountDue'], 10000);
    expect(row['paymentStatus'], 'partial');
    expect(await repository.getPayments(receiptId), isEmpty);
  });

  test('recordPayment menolak jumlah nol atau negatif', () async {
    final db = await _openDebtDb();
    addTearDown(() => db.close());
    final receiptId = await _insertDebt(db, total: 20000, paid: 0, due: 20000);
    final repository = DebtRepository(db);

    await expectLater(
      repository.recordPayment(
        receiptId: receiptId,
        amount: 0,
        paidAt: DateTime(2026, 12, 23, 10),
      ),
      throwsStateError,
    );
    await expectLater(
      repository.recordPayment(
        receiptId: receiptId,
        amount: -1,
        paidAt: DateTime(2026, 12, 23, 10),
      ),
      throwsStateError,
    );
  });

  test('gagal insert payment membatalkan update receipt', () async {
    final db = await _openDebtDb();
    addTearDown(() => db.close());
    final receiptId = await _insertDebt(db, total: 20000, paid: 0, due: 20000);
    await db.execute('''
      CREATE TRIGGER abort_boom_payment
      BEFORE INSERT ON payments
      WHEN NEW.note = 'boom'
      BEGIN
        SELECT RAISE(ABORT, 'boom');
      END
    ''');
    final repository = DebtRepository(db);

    await expectLater(
      repository.recordPayment(
        receiptId: receiptId,
        amount: 5000,
        paidAt: DateTime(2026, 12, 23, 10),
        note: 'boom',
      ),
      throwsA(isA<DatabaseException>()),
    );

    final row = (await db.query('receipts', where: 'id = ?', whereArgs: [receiptId]))
        .single;
    expect(row['amountPaid'], 0);
    expect(row['amountDue'], 20000);
    expect(row['paymentStatus'], 'unpaid');
  });
}

Future<Database> _openDebtDb() async {
  final db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
  await DatabaseHelper.createSchema(db, 7);
  return db;
}

Future<int> _insertDebt(
  Database db, {
  required int total,
  required int paid,
  required int due,
}) async {
  return insertReceiptWithItems(
    db,
    Receipt(
      id: 1,
      receiptNo: '000001',
      storeName: 'Toko Test',
      storeAddress: 'Jl. Test 1',
      storePhone: '081234567890',
      createdAt: DateTime(2026, 12, 20, 9, 0),
      pumpNo: '01',
      grade: 'PERTALITE',
      volume: 2,
      unitPrice: 10000,
      amount: total,
      vehicleNo: 'B 1234 XY',
      customerName: 'Budi',
      paymentStatus: paid == 0 ? 'unpaid' : 'partial',
      amountPaid: paid,
      amountDue: due,
    ),
    [
      ReceiptItem(
        receiptId: 0,
        productId: 1,
        productName: 'PERTALITE',
        unit: 'L',
        quantity: 2,
        unitPrice: 10000,
        subtotal: total,
      ),
    ],
  );
}