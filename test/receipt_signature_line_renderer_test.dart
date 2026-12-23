import 'package:flutter_test/flutter_test.dart';
import 'package:struk_bensin_eceran/models/receipt.dart';
import 'package:struk_bensin_eceran/models/receipt_template.dart';
import 'package:struk_bensin_eceran/services/default_receipt_template.dart';
import 'package:struk_bensin_eceran/services/receipt_renderer.dart';
import 'package:struk_bensin_eceran/services/template_parser.dart';
import 'package:struk_bensin_eceran/utils/print_sanitizer.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  const parser = TemplateParser();
  const renderer = ReceiptRenderer();

  Receipt _receipt({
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

  List<int> render(ReceiptTemplate template, Map<String, String> data) =>
      renderer.render(parser.parse(template, data));

  ReceiptTemplate _expected(SignatureLineElement element, int paperWidth) {
    final width = element.width.clamp(1, paperWidth);
    final subtitle = element.subtitle?.trim() ?? '';
    final label = subtitle.isEmpty
        ? element.label
        : '(${element.label} $subtitle)';
    return ReceiptTemplate(
      paperWidth: paperWidth,
      elements: [
        SpacerElement('1'),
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
      () {
    final data = receiptData(_receipt());
    final withSignature = ReceiptTemplate(
      elements: [
        SignatureLineElement('Tanda Tangan', showOnlyWhenUnpaid: true),
      ],
    );
    final withoutSignature = const ReceiptTemplate(elements: []);

    expect(
      render(withSignature, data),
      equals(render(withoutSignature, data)),
    );
  });

  test('golden bytes: paid tanpa showOnlyWhenUnpaid menghasilkan garis dan label',
      () {
    final data = receiptData(_receipt());
    final element = const SignatureLineElement(
      'Tanda Tangan',
      subtitle: 'Pelanggan',
      width: 24,
    );

    expect(
      render(ReceiptTemplate(elements: [element]), data),
      equals(render(_expected(element, 32), data)),
    );
  });

  test('golden bytes: partial dan unpaid memunculkan signature', () {
    for (final status in ['partial', 'unpaid']) {
      final data = receiptData(_receipt(paymentStatus: status));
      final element = const SignatureLineElement(
        'Tanda Tangan',
        subtitle: 'Pelanggan',
        width: 20,
        showOnlyWhenUnpaid: true,
      );

      expect(
        render(ReceiptTemplate(elements: [element]), data),
        equals(render(_expected(element, 32), data)),
        reason: status,
      );
    }
  });

  test('sanitasi label Unicode aneh sebelum render', () {
    final data = receiptData(_receipt());
    final element = const SignatureLineElement(
      'Tanda × Tangan — Pelanggan',
      width: 24,
    );

    final actual = render(ReceiptTemplate(elements: [element]), data);
    final expected = render(
      _expected(
        SignatureLineElement(
          sanitizePrintText('Tanda × Tangan — Pelanggan'),
          width: 24,
        ),
        32,
      ),
      data,
    );

    expect(actual, equals(expected));
  });
}