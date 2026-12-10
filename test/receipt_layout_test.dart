import 'package:flutter_test/flutter_test.dart';
import 'package:struk_bensin_eceran/models/receipt.dart';
import 'package:struk_bensin_eceran/services/receipt_builder.dart';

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
  group('leftRight', () {
    test('menyusun kiri-kanan dengan spasi tepat sampai width 32', () {
      final line = leftRight('10/12/2026', '09:30', 32);

      expect(line, "10/12/2026${' ' * 17}09:30");
      expect(line.length, 32);
    });

    test('Amount tetap tiga puluh dua karakter', () {
      final line = leftRight('Amount', '20000', 32);

      expect(line, "Amount${' ' * 21}20000");
      expect(line.length, 32);
    });
  });

  group('struktur struk 58 mm', () {
    test('menghasilkan 17 baris sesuai struktur', () {
      final lines = ReceiptBuilder.buildReceiptLines(_receipt());

      expect(lines, hasLength(17));
      expect(lines.map((line) => line.text).toList(), [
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
      ]);
    });

    test('baris 1 dan 13 bold, baris 17 rata tengah', () {
      final lines = ReceiptBuilder.buildReceiptLines(_receipt());

      expect(lines[0].bold, isTrue);
      expect(lines[12].bold, isTrue);
      expect(lines[16].center, isTrue);
      expect(lines[1].bold, isFalse);
      expect(lines[8].bold, isFalse);
    });

    test('tidak ada teks terpotong dan tidak ada garis separator', () {
      final lines = ReceiptBuilder.buildReceiptLines(_receipt());
      final text = lines.map((line) => line.text).join('\n');

      final lengths = lines.map((line) => line.text.length).toList();
      expect(lengths.every((length) => length <= 32), isTrue);
      expect(text, isNot(contains('--------------------------------')));
      expect(text, isNot(contains('|')));
    });

    test('hanya footer center dan Amount satu baris bold', () {
      final lines = ReceiptBuilder.buildReceiptLines(_receipt());

      expect(
        lines.where((line) => line.center).map((line) => line.text).toList(),
        ['Terima kasih dan selamat jalan'],
      );
      expect(lines[12].text.contains('\n'), isFalse);
      expect(lines[12].text.length, 32);
      expect(lines[12].bold, isTrue);
      expect(lines[12].center, isFalse);
    });

    test('vehicle no tampil bila diisi', () {
      final lines = ReceiptBuilder.buildReceiptLines(
        _receipt(vehicleNo: 'B 1234 XY'),
      );

      expect(lines[14].text, leftRight('Vehicle No.', 'B 1234 XY', 32));
    });
  });
}