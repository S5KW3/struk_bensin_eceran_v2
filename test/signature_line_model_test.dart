import 'package:flutter_test/flutter_test.dart';
import 'package:struk_bensin_eceran/models/receipt_template.dart';

void main() {
  test('signature_line default memakai label, width, dan align yang aman',
      () {
    final element = SignatureLineElement('Tanda Tangan');

    expect(element.label, 'Tanda Tangan');
    expect(element.subtitle, isNull);
    expect(element.showOnlyWhenUnpaid, isFalse);
    expect(element.width, 24);
    expect(element.align, ReceiptAlign.left);
    expect(element.bold, isFalse);
    expect(element.size, TextSize.normal);
    expect(element.type, 'signature_line');
  });

  test('signature_line JSON round-trip dengan properti override', () {
    final element = SignatureLineElement(
      'Tanda Tangan Utang',
      subtitle: 'Pelanggan',
      showOnlyWhenUnpaid: true,
      width: 30,
      align: ReceiptAlign.center,
      bold: true,
      size: TextSize.big,
    );

    final json = element.toJson();
    final decoded = SignatureLineElement.fromJson(json);

    expect(decoded.label, 'Tanda Tangan Utang');
    expect(decoded.subtitle, 'Pelanggan');
    expect(decoded.showOnlyWhenUnpaid, isTrue);
    expect(decoded.width, 30);
    expect(decoded.align, ReceiptAlign.center);
    expect(decoded.bold, isTrue);
    expect(decoded.size, TextSize.big);
    expect(decoded.toJson(), json);
  });

  test('signature_line JSON tanpa field opsional memakai default', () {
    final decoded = SignatureLineElement.fromJson(<String, dynamic>{
      'type': 'signature_line',
      'content': 'Tanda Tangan',
      'align': 'left',
      'bold': false,
      'size': 'normal',
    });

    expect(decoded.label, 'Tanda Tangan');
    expect(decoded.subtitle, isNull);
    expect(decoded.showOnlyWhenUnpaid, isFalse);
    expect(decoded.width, 24);
  });

  test('signature_line menolak label kosong dan width tidak valid', () {
    expect(
      () => SignatureLineElement.fromJson(<String, dynamic>{
        'type': 'signature_line',
        'content': '   ',
      }),
      throwsFormatException,
    );

    expect(
      () => SignatureLineElement.fromJson(<String, dynamic>{
        'type': 'signature_line',
        'content': 'Tanda Tangan',
        'width': 0,
      }),
      throwsFormatException,
    );

    expect(
      () => SignatureLineElement.fromJson(<String, dynamic>{
        'type': 'signature_line',
        'content': 'Tanda Tangan',
        'width': 'bukan-angka',
      }),
      throwsFormatException,
    );
  });

  test('signature_line menjadi bagian dari template dan round-trip', () {
    final template = ReceiptTemplate(
      paperWidth: 32,
      elements: [
        const TextElement('Total {{total|currency}}'),
        SignatureLineElement(
          'Tanda Tangan',
          subtitle: 'Pelanggan',
          showOnlyWhenUnpaid: true,
          width: 20,
        ),
      ],
    );

    final decoded = ReceiptTemplate.fromJson(template.toJson());

    expect(decoded.elements, hasLength(2));
    expect(decoded.elements.last, isA<SignatureLineElement>());
    expect((decoded.elements.last as SignatureLineElement).width, 20);
    expect(decoded.toJson(), template.toJson());
  });
}