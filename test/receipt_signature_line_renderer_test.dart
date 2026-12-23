import 'package:flutter_test/flutter_test.dart';
import 'package:struk_bensin_eceran/models/receipt.dart';
import 'package:struk_bensin_eceran/models/receipt_template.dart';
import 'package:struk_bensin_eceran/services/default_receipt_template.dart';
import 'package:struk_bensin_eceran/services/receipt_renderer.dart';
import 'package:struk_bensin_eceran/services/template_parser.dart';
import 'package:struk_bensin_eceran/utils/print_sanitizer.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const parser = TemplateParser();
  const renderer = ReceiptRenderer();

  Receipt receipt({
    String paymentStatus = 'paid',
    String? customerName,
    int amountDue = 50000,
  }) {
    const total = 50000;
    return Receipt(
      receiptNo: '000300',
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

  Future<List<int>> render(ReceiptTemplate template, Map<String, String> data) =>
      renderer.render(parser.parse(template, data));

  ReceiptTemplate expected(SignatureLineElement element, int paperWidth) {
    final width = element.width.clamp(1, paperWidth);
    final subtitle = element.subtitle?.trim() ?? '';
    final label = subtitle.isEmpty
        ? element.label
        : '(${element.label} $subtitle)';
    return ReceiptTemplate(
      paperWidth: paperWidth,
      elements: [
        const SpacerElement('1'),
        TextElement(
          '-' * width,
          align: element.align,
          bold: element.bold,
          size: element.size,
        ),
        TextElement(
          sanitizePrintText(label),
          align: element.align,
          bold: element.bold,
          size: element.size,
        ),
      ],
    );
  }

  test('golden bytes: paid dengan showOnlyWhenUnpaid sama tanpa elemen',
      () async {
    final data = receiptData(receipt());
    final withSignature = ReceiptTemplate(
      elements: [
        SignatureLineElement('Tanda Tangan', showOnlyWhenUnpaid: true),
      ],
    );
    const withoutSignature = ReceiptTemplate(elements: []);

    expect(
      await render(withSignature, data),
      equals(await render(withoutSignature, data)),
    );
  });

  test('golden bytes: paid tanpa showOnlyWhenUnpaid menghasilkan garis dan label',
      () async {
    final data = receiptData(receipt());
    final element = SignatureLineElement(
      'Tanda Tangan',
      subtitle: 'Pelanggan',
      width: 24,
    );

    expect(
      await render(ReceiptTemplate(elements: [element]), data),
      equals(await render(expected(element, 32), data)),
    );
  });

  test('golden bytes: partial dan unpaid memunculkan signature', () async {
    for (final status in ['partial', 'unpaid']) {
      final data = receiptData(receipt(paymentStatus: status));
      final element = SignatureLineElement(
        'Tanda Tangan',
        subtitle: 'Pelanggan',
        width: 20,
        showOnlyWhenUnpaid: true,
      );

      expect(
        await render(ReceiptTemplate(elements: [element]), data),
        equals(await render(expected(element, 32), data)),
        reason: status,
      );
    }
  });

  test('sanitasi label Unicode aneh sebelum render', () async {
    final data = receiptData(receipt());
    final element = SignatureLineElement(
      'Tanda × Tangan — Pelanggan',
      width: 24,
    );

    final actual = await render(ReceiptTemplate(elements: [element]), data);
    final expectedBytes = await render(
      expected(
        SignatureLineElement(
          sanitizePrintText('Tanda × Tangan — Pelanggan'),
          width: 24,
        ),
        32,
      ),
      data,
    );

    expect(actual, equals(expectedBytes));
  });
}