import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:struk_bensin_eceran/models/payment.dart';
import 'package:struk_bensin_eceran/models/receipt.dart';
import 'package:struk_bensin_eceran/screens/debt_list_screen.dart';
import 'package:struk_bensin_eceran/services/debt_repository.dart';

class _FakeDebtRepository implements DebtDataSource {
  _FakeDebtRepository(this._debts);

  final List<Receipt> _debts;
  final Map<int, List<Payment>> _payments = {};

  @override
  Future<List<Receipt>> outstanding() async => _debts
      .where((receipt) => receipt.paymentStatus != 'paid')
      .toList();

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

  @override
  Future<List<Payment>> getPayments(int receiptId) async =>
      List<Payment>.unmodifiable(_payments[receiptId] ?? const []);

  @override
  Future<int> recordPayment({
    required int receiptId,
    required int amount,
    required DateTime paidAt,
    String? note,
  }) async {
    final index = _debts.indexWhere((receipt) => receipt.id == receiptId);
    if (index == -1) {
      throw StateError('Transaksi tidak ditemukan: $receiptId');
    }
    final old = _debts[index];
    if (amount <= 0 || amount > old.amountDue) {
      throw StateError('Jumlah pembayaran tidak valid.');
    }
    final payments = [...(_payments[receiptId] ?? const <Payment>[])];
    final payment = Payment(
      id: payments.length + 1,
      receiptId: receiptId,
      amount: amount,
      paidAt: paidAt,
      note: note,
      createdAt: paidAt,
    );
    payments.add(payment);
    _payments[receiptId] = payments;

    final newPaid = old.amountPaid + amount;
    final newDue = old.amount - newPaid;
    _debts[index] = _receipt(
      id: receiptId,
      receiptNo: old.receiptNo,
      amount: old.amount,
      customerName: old.customerName,
      paymentStatus: newDue <= 0 ? 'paid' : 'partial',
      amountPaid: newPaid,
      amountDue: newDue <= 0 ? 0 : newDue,
      createdAt: old.createdAt,
    );
    return payment.id!;
  }
}

void main() {
  testWidgets('Daftar Utang menandai lunas dan menghilangkan baris',
        (tester) async {
      final budi = _receipt(
        id: 1,
        receiptNo: '000001',
        amount: 100000,
        customerName: 'Budi',
        paymentStatus: 'partial',
        amountPaid: 40000,
        amountDue: 60000,
        createdAt: DateTime(2026, 12, 20, 9, 0),
      );
      final ani = _receipt(
        id: 2,
        receiptNo: '000002',
        amount: 70000,
        customerName: 'Ani',
        paymentStatus: 'unpaid',
        amountPaid: 0,
        amountDue: 70000,
        createdAt: DateTime(2026, 12, 20, 10, 0),
      );
      final citra = _receipt(
        id: 3,
        receiptNo: '000003',
        amount: 50000,
        customerName: 'Citra',
        paymentStatus: 'paid',
        amountPaid: 50000,
        amountDue: 0,
        createdAt: DateTime(2026, 12, 20, 11, 0),
      );

      final repository = _FakeDebtRepository([budi, ani, citra]);
      final initial = [budi, ani];

      await tester.pumpWidget(
        MaterialApp(
          home: DebtListScreen(
            repository: repository,
            initialDebts: initial,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Budi'), findsOneWidget);
      expect(find.text('Ani'), findsOneWidget);
      expect(find.text('Citra'), findsNothing);

      await tester.tap(find.byKey(const ValueKey('mark-paid-1')));
      await tester.pumpAndSettle();

      expect(find.text('Budi'), findsNothing);
      expect(find.text('Ani'), findsOneWidget);
    });

    testWidgets('Cicil valid menambah pembayaran dan memuat riwayat', (
      tester,
    ) async {
      final budi = _receipt(
        id: 1,
        receiptNo: '000001',
        amount: 100000,
        customerName: 'Budi',
        paymentStatus: 'partial',
        amountPaid: 40000,
        amountDue: 60000,
        createdAt: DateTime(2026, 12, 20, 9, 0),
      );
      final repository = _FakeDebtRepository([budi]);

      await tester.pumpWidget(
        MaterialApp(
          home: DebtListScreen(
            repository: repository,
            initialDebts: [budi],
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('cicil-1')));
      await tester.pumpAndSettle();
      expect(find.text('Catat Pembayaran Cicilan'), findsOneWidget);

      await tester.enterText(find.byType(TextFormField).first, '10000');
      await tester.tap(find.widgetWithText(FilledButton, 'Simpan'));
      await tester.pumpAndSettle();

      expect(find.textContaining('dicatat'), findsOneWidget);
      expect(find.text('Budi'), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('history-1')));
      await tester.pumpAndSettle();
      expect(find.text('Riwayat Pembayaran 000001'), findsOneWidget);
          expect(find.textContaining('10.000'), findsWidgets);

      await tester.tap(find.widgetWithText(TextButton, 'Tutup'));
      await tester.pumpAndSettle();
    });

    testWidgets('Cicil menolak jumlah melebihi sisa', (tester) async {
      final budi = _receipt(
        id: 1,
        receiptNo: '000001',
        amount: 100000,
        customerName: 'Budi',
        paymentStatus: 'partial',
        amountPaid: 40000,
        amountDue: 60000,
        createdAt: DateTime(2026, 12, 20, 9, 0),
      );
      final repository = _FakeDebtRepository([budi]);

      await tester.pumpWidget(
        MaterialApp(
          home: DebtListScreen(
            repository: repository,
            initialDebts: [budi],
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const ValueKey('cicil-1')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).first, '60001');
      await tester.tap(find.widgetWithText(FilledButton, 'Simpan'));
      await tester.pumpAndSettle();

      expect(find.text('Jumlah melebihi sisa utang'), findsOneWidget);
      expect(find.text('Budi'), findsOneWidget);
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