import 'package:flutter_test/flutter_test.dart';
import 'package:struk_bensin_eceran/models/payment.dart';

void main() {
  test('Payment serialisasi dan deserialisasi dengan catatan opsional', () {
    final paidAt = DateTime.utc(2026, 12, 23, 10, 30);
    final createdAt = DateTime.utc(2026, 12, 23, 10, 31);
    final payment = Payment(
      id: 7,
      receiptId: 42,
      amount: 15000,
      paidAt: paidAt,
      note: 'Bayar minggu ini',
      createdAt: createdAt,
    );

    final decoded = Payment.fromMap(payment.toMap());

    expect(decoded.id, 7);
    expect(decoded.receiptId, 42);
    expect(decoded.amount, 15000);
    expect(decoded.paidAt.isAtSameMomentAs(paidAt), isTrue);
    expect(decoded.note, 'Bayar minggu ini');
    expect(decoded.createdAt.isAtSameMomentAs(createdAt), isTrue);
  });

  test('copyWith mengganti nilai yang diminta dan mempertahankan sisanya', () {
    final payment = Payment(
      receiptId: 1,
      amount: 10000,
      paidAt: DateTime.utc(2026, 1, 1),
      createdAt: DateTime.utc(2026, 1, 1),
    );

    final updated = payment.copyWith(amount: 20000, note: 'Tambahan');

    expect(updated.id, payment.id);
    expect(updated.receiptId, payment.receiptId);
    expect(updated.amount, 20000);
    expect(updated.note, 'Tambahan');
    expect(updated.paidAt, payment.paidAt);
    expect(updated.createdAt, payment.createdAt);
  });
}