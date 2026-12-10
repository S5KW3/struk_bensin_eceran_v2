import 'package:flutter_test/flutter_test.dart';
import 'package:struk_bensin_eceran/models/receipt.dart';
import 'package:struk_bensin_eceran/services/receipt_builder.dart';
import 'package:struk_bensin_eceran/utils/receipt_text.dart';

Receipt _receipt({String vehicleNo = ''}) {
  return Receipt(
    receiptNo: '020123',
    storeName: 'SPBU MINI 47-42100',
    storeAddress: 'Jl. Ahmad Yani km 3\nBalaraja',
    storePhone: '081300005000',
    createdAt: DateTime(2026, 12, 10, 9, 30),
    pumpNo: '01',
    grade: 'PERTALITE',
    volume: 1.54,
    unitPrice: 13000,
    amount: 20000,
    vehicleNo: vehicleNo,
  );
}

void main() {
  test('membuat teks struk sesuai struktur 58 mm', () {
    final text = buildReceiptText(_receipt());
    final expected = [
      'SPBU MINI 47-42100',
      'Jl. Ahmad Yani km 3',
      'Balaraja',
      'Tlp 081300005000',
      '',
      leftRight('10/12/2026', '09:30', 32),
      'Receipt No. :020123',
      '',
      leftRight('Pump No.', '01', 32),
      leftRight('Grade', 'PERTALITE', 32),
      leftRight('Volume', '1,54', 32),
      leftRight('Unit Price', '13000', 32),
      leftRight('Amount', '20000', 32),
      '',
      leftRight('Vehicle No.', 'Not Entered', 32),
      '',
      'Terima kasih dan selamat jalan',
    ].join('\n');

    expect(text.trimRight(), expected);
    expect(text, isNot(contains('--------------------------------')));
    expect(text, isNot(contains('|')));
  });

  test('menampilkan vehicle no bila diisi', () {
    final text = buildReceiptText(_receipt(vehicleNo: 'B 1234 XY'));

    expect(text, contains(leftRight('Vehicle No.', 'B 1234 XY', 32)));
  });
}
