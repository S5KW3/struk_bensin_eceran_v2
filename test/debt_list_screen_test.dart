import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:struk_bensin_eceran/models/receipt.dart';
import 'package:struk_bensin_eceran/screens/debt_list_screen.dart';
import 'package:struk_bensin_eceran/services/debt_repository.dart';

Future<void> _pumpUntil(
  WidgetTester tester,
  bool Function() condition, {
  int maxPumps = 100,
}) async {
  for (var index = 0; index < maxPumps; index++) {
    await tester.pump(const Duration(milliseconds: 50));
    if (condition()) return;
  }
  fail('Timeout menunggu kondisi widget');
}

class _FakeDebtRepository extends DebtRepository {
  _FakeDebtRepository(Database db, this._debts) : super(db);

  final List<Receipt> _debts;

  @override
  Future<List<Receipt>> outstanding() async =>
      _debts.where((receipt) => receipt.paymentStatus != 'paid').toList();

  @override
  Future<void> markPaid(int receiptId) async {
    final index = _debts.indexWhere((receipt) => receipt.id == receiptId);
    if (index == -1) {
      throw StateError('Transaksi tidak ditemukan: $receiptId');
    }
    final old = _debts[index];
    _debts[index] = _receipt(
      id: receiptId,
      receiptNo: old.receiptNo,
      amount: old.amount,
      customerName: old.customerName,
      paymentStatus: 'paid',
      amountPaid: old.amount,
      amountDue: 0,
      createdAt: old.createdAt,
    );
  }
}

void main() {
  setUpAll(sqfliteFfiInit);

  testWidgets('Daftar Utang menandai lunas dan menghilangkan baris',
      (tester) async {
    final db = await databaseFactoryFfi.openDatabase(inMemoryDatabasePath);
    addTearDown(() => db.close());

    final repository = _FakeDebtRepository(db, [
      _receipt(
        id: 1,
        receiptNo: '000001',
        amount: 100000,
        customerName: 'Budi',
        paymentStatus: 'partial',
        amountPaid: 40000,
        amountDue: 60000,
        createdAt: DateTime(2026, 12, 20, 9, 0),
      ),
      _receipt(
        id: 2,
        receiptNo: '000002',
        amount: 70000,
        customerName: 'Ani',
        paymentStatus: 'unpaid',
        amountPaid: 0,
        amountDue: 70000,
        createdAt: DateTime(2026, 12, 20, 10, 0),
      ),
      _receipt(
        id: 3,
        receiptNo: '000003',
        amount: 50000,
        customerName: 'Citra',
        paymentStatus: 'paid',
        amountPaid: 50000,
        amountDue: 0,
        createdAt: DateTime(2026, 12, 20, 11, 0),
      ),
    ]);

    await tester.pumpWidget(
      MaterialApp(home: DebtListScreen(repository: repository)),
    );
    await _pumpUntil(
      tester,
      () => find.byType(CircularProgressIndicator).evaluate().isEmpty,
    );

    expect(find.text('Budi'), findsOneWidget);
    expect(find.text('Ani'), findsOneWidget);
    expect(find.text('Citra'), findsNothing);

    await tester.tap(find.byKey(ValueKey('mark-paid-1')));
    await _pumpUntil(
      tester,
      () => find.text('Budi').evaluate().isEmpty,
    );

    expect(find.text('Budi'), findsNothing);
    expect(find.text('Ani'), findsOneWidget);
  });
}

Receipt _receipt({
  int? id,
  required String receiptNo,
  required int amount,
  required String? customerName,
  required String paymentStatus,
  required int amountPaid,
  required int amountDue,
  required DateTime createdAt,
}) {
  return Receipt(
    id: id,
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