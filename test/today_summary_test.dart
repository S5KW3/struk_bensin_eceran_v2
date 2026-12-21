import 'package:flutter_test/flutter_test.dart';
import 'package:struk_bensin_eceran/models/receipt.dart';
import 'package:struk_bensin_eceran/utils/today_summary.dart';

void main() {
  test('computeTodaySummary memisahkan penjualan hari ini dan utang seluruh periode', () {
    final now = DateTime(2026, 12, 21, 12);
    final receipts = [
      _receipt(
        id: 1,
        receiptNo: '000001',
        createdAt: DateTime(2026, 12, 21, 9),
        paymentStatus: 'paid',
        amountPaid: 50000,
        amountDue: 0,
      ),
      _receipt(
        id: 2,
        receiptNo: '000002',
        createdAt: DateTime(2026, 12, 21, 10),
        paymentStatus: 'partial',
        amountPaid: 20000,
        amountDue: 30000,
      ),
      _receipt(
        id: 3,
        receiptNo: '000003',
        createdAt: DateTime(2026, 12, 20, 11),
        paymentStatus: 'unpaid',
        amountPaid: 0,
        amountDue: 70000,
      ),
      _receipt(
        id: 4,
        receiptNo: '000004',
        createdAt: DateTime(2026, 12, 22, 0, 1),
        paymentStatus: 'paid',
        amountPaid: 99999,
        amountDue: 0,
      ),
    ];

    final summary = computeTodaySummary(receipts, now);

    expect(summary.salesTotal, 70000);
    expect(summary.transactionCount, 2);
    expect(summary.totalDebt, 100000);
  });

  test('computeTodaySummary mengembalikan nol untuk data kosong', () {
    final summary = computeTodaySummary(const <Receipt>[], DateTime(2026, 12, 21));

    expect(summary.salesTotal, 0);
    expect(summary.transactionCount, 0);
    expect(summary.totalDebt, 0);
  });
}

Receipt _receipt({
  required int id,
  required String receiptNo,
  required DateTime createdAt,
  required String paymentStatus,
  required int amountPaid,
  required int amountDue,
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
    volume: 1,
    unitPrice: 10000,
    amount: amountPaid + amountDue,
    vehicleNo: '',
    paymentStatus: paymentStatus,
    amountPaid: amountPaid,
    amountDue: amountDue,
  );
}