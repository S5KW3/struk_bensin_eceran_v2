import 'package:flutter_test/flutter_test.dart';
import 'package:struk_bensin_eceran/models/receipt.dart';
import 'package:struk_bensin_eceran/models/receipt_template.dart';
import 'package:struk_bensin_eceran/services/default_receipt_template.dart';
import 'package:struk_bensin_eceran/services/template_parser.dart';
import 'package:struk_bensin_eceran/utils/placeholder_formatter.dart';

void main() {
  group('PlaceholderFormatter pembayaran', () {
    test('{{customerName}} memakai customerName', () {
      expect(
        PlaceholderFormatter.resolve(
          key: 'customerName',
          data: {'customerName': 'Budi', 'vehicle': 'B 1234 XY'},
        ),
        'Budi',
      );
    });

    test('{{customer}} memakai vehicle, bukan customerName', () {
          expect(
            PlaceholderFormatter.resolve(
              key: 'customer',
              data: {'customerName': 'Budi', 'vehicle': 'B 1234 XY'},
            ),
            'B 1234 XY',
          );
        });

        test('{{customerName}} tidak fallback ke vehicle', () {
          expect(
            PlaceholderFormatter.resolve(
              key: 'customerName',
              data: {'customerName': '', 'vehicle': 'B 1234 XY'},
            ),
            '',
          );
          expect(
            PlaceholderFormatter.resolve(
              key: 'customerName',
              data: {'vehicle': 'B 1234 XY'},
            ),
            isNull,
          );
        });

    test('{{customer}} fallback ke vehicle untuk template lama', () {
      expect(
        PlaceholderFormatter.resolve(
          key: 'customer',
          data: {'vehicle': 'B 1234 XY'},
        ),
        'B 1234 XY',
      );
    });

    test('placeholder customer/vehicle/customerName sesuai status', () {
      final paid = Receipt(
        receiptNo: '000001',
        storeName: 'Toko Test',
        storeAddress: 'Jl. Test 1',
        storePhone: '081234567890',
        createdAt: DateTime(2026, 12, 20, 10, 0),
        pumpNo: '01',
        grade: 'PERTALITE',
        volume: 2,
        unitPrice: 50000,
        amount: 100000,
        vehicleNo: 'Inah',
        customerName: '',
        paymentStatus: 'paid',
        amountPaid: 100000,
        amountDue: 0,
      );
      final paidData = receiptData(paid);
      expect(
        PlaceholderFormatter.resolve(key: 'vehicle', data: paidData),
        'Inah',
      );
      expect(
        PlaceholderFormatter.resolve(key: 'customer', data: paidData),
        'Inah',
      );
      expect(
        PlaceholderFormatter.resolve(key: 'customerName', data: paidData),
        '',
      );
      expect(
        PlaceholderFormatter.resolve(key: 'paymentNote', data: paidData),
        '',
      );

      final partial = Receipt(
        receiptNo: '000002',
        storeName: 'Toko Test',
        storeAddress: 'Jl. Test 1',
        storePhone: '081234567890',
        createdAt: DateTime(2026, 12, 20, 11, 0),
        pumpNo: '01',
        grade: 'PERTALITE',
        volume: 2,
        unitPrice: 50000,
        amount: 100000,
        vehicleNo: 'Budi',
        customerName: 'Budi',
        paymentStatus: 'partial',
        amountPaid: 40000,
        amountDue: 60000,
      );
      final partialData = receiptData(partial);
      expect(
        PlaceholderFormatter.resolve(key: 'vehicle', data: partialData),
        'Budi',
      );
      expect(
        PlaceholderFormatter.resolve(key: 'customer', data: partialData),
        'Budi',
      );
      expect(
        PlaceholderFormatter.resolve(key: 'customerName', data: partialData),
        'Budi',
      );
      expect(
        PlaceholderFormatter.resolve(key: 'paymentNote', data: partialData),
        'Pelanggan: Budi, Sisa: Rp 60.000',
      );
    });

    test('{{paymentStatus}} menghasilkan label Indonesia', () {
      expect(
        PlaceholderFormatter.resolve(
          key: 'paymentStatus',
          data: {'paymentStatus': 'partial'},
        ),
        'Bayar Sebagian',
      );
      expect(
        PlaceholderFormatter.resolve(
          key: 'paymentStatus',
          data: {'paymentStatus': 'unpaid'},
        ),
        'Bayar Nanti',
      );
      expect(
        PlaceholderFormatter.resolve(
          key: 'paymentStatus',
          data: {'paymentStatus': 'paid'},
        ),
        'Lunas',
      );
    });

    test('{{amountPaid|currency}} dan {{amountDue|currency}} format Rupiah',
        () {
      expect(
        PlaceholderFormatter.resolve(
          key: 'amountPaid',
          format: 'currency',
          data: {'amountPaid': '40000'},
        ),
        'Rp 40.000',
      );
      expect(
        PlaceholderFormatter.resolve(
          key: 'amountDue',
          format: 'currency',
          data: {'amountDue': '60000'},
        ),
        'Rp 60.000',
      );
    });
  });

  test('{{cashReceived|currency}} dan {{change|currency}} format Rupiah',
      () {
      final receipt = Receipt(
        receiptNo: '000001',
        storeName: 'Toko Test',
        storeAddress: 'Jl. Test 1',
        storePhone: '081234567890',
        createdAt: DateTime(2026, 12, 20, 10, 0),
        pumpNo: '01',
        grade: 'PERTALITE',
        volume: 2,
        unitPrice: 10000,
        amount: 100000,
        vehicleNo: 'B 1234 XY',
        paymentStatus: 'paid',
        amountPaid: 100000,
        amountDue: 0,
        cashReceived: 150000,
      );

      final ops = const TemplateParser().parse(
        const ReceiptTemplate(
          elements: [
            TextElement('{{cashReceived|currency}}|{{change|currency}}'),
          ],
        ),
        receiptData(receipt),
      );

      expect((ops.single as TextOp).line.text, 'Rp 150.000|Rp 50.000');
    });

    test('placeholder kembalian nol untuk partial dan uang diterima kosong',
        () {
      final partial = Receipt(
        receiptNo: '000001',
        storeName: 'Toko Test',
        storeAddress: 'Jl. Test 1',
        storePhone: '081234567890',
        createdAt: DateTime(2026, 12, 20, 10, 0),
        pumpNo: '01',
        grade: 'PERTALITE',
        volume: 2,
        unitPrice: 10000,
        amount: 100000,
        vehicleNo: 'B 1234 XY',
        paymentStatus: 'partial',
        amountPaid: 40000,
        amountDue: 60000,
      );
      final emptyPaid = Receipt(
        receiptNo: '000002',
        storeName: 'Toko Test',
        storeAddress: 'Jl. Test 1',
        storePhone: '081234567890',
        createdAt: DateTime(2026, 12, 20, 10, 0),
        pumpNo: '01',
        grade: 'PERTALITE',
        volume: 2,
        unitPrice: 10000,
        amount: 100000,
        vehicleNo: 'B 1234 XY',
        paymentStatus: 'paid',
        amountPaid: 100000,
        amountDue: 0,
      );

      final partialOps = const TemplateParser().parse(
        const ReceiptTemplate(
          elements: [
            TextElement('{{cashReceived|currency}}|{{change|currency}}'),
          ],
        ),
        receiptData(partial),
      );
      expect((partialOps.single as TextOp).line.text, 'Rp 0|Rp 0');
      final emptyOps = const TemplateParser().parse(
        const ReceiptTemplate(
          elements: [
            TextElement('{{cashReceived|currency}}|{{change|currency}}'),
          ],
        ),
        receiptData(emptyPaid),
      );
      expect((emptyOps.single as TextOp).line.text, 'Rp 0|Rp 0');
    });

    test('parser memrender placeholder pembayaran dari receipt', () {
    const parser = TemplateParser();
    final receipt = Receipt(
      receiptNo: '000001',
      storeName: 'Toko Test',
      storeAddress: 'Jl. Test 1',
      storePhone: '081234567890',
      createdAt: DateTime(2026, 12, 20, 10, 0),
      pumpNo: '01',
      grade: 'PERTALITE',
      volume: 2,
      unitPrice: 10000,
      amount: 100000,
      vehicleNo: 'B 1234 XY',
      customerName: 'Budi',
      paymentStatus: 'partial',
      amountPaid: 40000,
      amountDue: 60000,
    );

    final ops = parser.parse(
      const ReceiptTemplate(
        elements: [
          TextElement(
            '{{customerName}}|{{paymentStatus}}|{{amountPaid|currency}}|'
            '{{amountDue|currency}}|{{customer}}',
          ),
        ],
      ),
      receiptData(receipt),
    );

    expect((ops.single as TextOp).line.text,
            'Budi|Bayar Sebagian|Rp 40.000|Rp 60.000|B 1234 XY');
  });

  test('{{customer}} di template lama fallback ke vehicle', () {
    const parser = TemplateParser();
    final receipt = Receipt(
      receiptNo: '000001',
      storeName: 'Toko Test',
      storeAddress: 'Jl. Test 1',
      storePhone: '081234567890',
      createdAt: DateTime(2026, 12, 20, 10, 0),
      pumpNo: '01',
      grade: 'PERTALITE',
      volume: 2,
      unitPrice: 10000,
      amount: 100000,
      vehicleNo: 'B 1234 XY',
    );

    final ops = parser.parse(
      const ReceiptTemplate(
        elements: [TextElement('{{customer}}|{{paymentStatus}}|{{amountDue|currency}}')],
      ),
      receiptData(receipt),
    );

    expect((ops.single as TextOp).line.text,
        'B 1234 XY|Lunas|Rp 0');
  });
}