import 'package:flutter_test/flutter_test.dart';
import 'package:struk_bensin_eceran/models/receipt.dart';
import 'package:struk_bensin_eceran/models/receipt_template.dart';
import 'package:struk_bensin_eceran/services/default_receipt_template.dart';
import 'package:struk_bensin_eceran/services/template_parser.dart';

Receipt _receipt({
  String paymentStatus = 'paid',
  String? customerName,
  int amountDue = 50000,
}) {
  const total = 50000;
  return Receipt(
    receiptNo: '000200',
    storeName: 'Toko Test',
    storeAddress: 'Jl. Test 1',
    storePhone: '081234567890',
    createdAt: DateTime(2026, 12, 20, 10, 0),
    pumpNo: '01',
    grade: 'PERTALITE',
    volume: 1,
    unitPrice: 50000,
    amount: total,
    vehicleNo: 'B 1234 XY',
    customerName: customerName,
    paymentStatus: paymentStatus,
    amountPaid: paymentStatus == 'paid' ? total : 0,
    amountDue: amountDue,
  );
}

void main() {
  const parser = TemplateParser();

  group('signature_line parser', () {
    test('showOnlyWhenUnpaid true dan status paid melewati elemen', () {
      final ops = parser.parse(
        const ReceiptTemplate(
          elements: [
            SignatureLineElement('Tanda Tangan', showOnlyWhenUnpaid: true),
          ],
        ),
        receiptData(_receipt()),
      );

      expect(ops, isEmpty);
    });

    test('showOnlyWhenUnpaid false dan status paid menampilkan spacer, garis, dan label',
        () {
      final ops = parser.parse(
        const ReceiptTemplate(
          elements: [
            SignatureLineElement(
              'Tanda Tangan',
              subtitle: 'Pelanggan',
              width: 20,
            ),
          ],
        ),
        receiptData(_receipt()),
      );

      expect(ops, hasLength(3));
      expect(ops[0], isA<SpacerOp>());
      expect((ops[0] as SpacerOp).lines, 1);
      expect((ops[1] as TextOp).line.text, '-' * 20);
      expect((ops[2] as TextOp).line.text, '(Tanda Tangan Pelanggan)');
    });

    test('partial dan unpaid menampilkan signature lengkap', () {
      for (final status in ['partial', 'unpaid']) {
        final ops = parser.parse(
          const ReceiptTemplate(
            elements: [
              SignatureLineElement(
                'Tanda Tangan',
                subtitle: 'Pelanggan',
                width: 16,
                showOnlyWhenUnpaid: true,
              ),
            ],
          ),
          receiptData(_receipt(paymentStatus: status)),
        );

        expect(ops, hasLength(3), reason: status);
        expect((ops[1] as TextOp).line.text, '-' * 16, reason: status);
        expect((ops[2] as TextOp).line.text,
            '(Tanda Tangan Pelanggan)', reason: status);
      }
    });

    test('width melebihi lebar kertas dipotong ke lebar kertas', () {
      final ops = parser.parse(
        const ReceiptTemplate(
          paperWidth: 20,
          elements: [
            SignatureLineElement('Tanda Tangan', width: 80),
          ],
        ),
        receiptData(_receipt()),
      );

      expect((ops[1] as TextOp).line.text, '-' * 20);
    });

    test('label tanpa subtitle memakai label apa adanya', () {
      final ops = parser.parse(
        const ReceiptTemplate(
          elements: [SignatureLineElement('Tanda Tangan Piutang')],
        ),
        receiptData(_receipt()),
      );

      expect((ops[2] as TextOp).line.text, 'Tanda Tangan Piutang');
    });
  });
}