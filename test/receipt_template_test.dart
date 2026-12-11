import 'package:flutter_test/flutter_test.dart';
import 'package:struk_bensin_eceran/models/receipt_template.dart';

void main() {
  test('JSON round-trip semua tipe elemen', () {
    const template = ReceiptTemplate(
      paperWidth: 32,
      elements: [
        TextElement(
          'Halo {{name}}',
          align: ReceiptAlign.center,
          bold: true,
          size: TextSize.big,
        ),
        const DividerElement('='),
        const SpacerElement('2'),
        QrCodeElement('https://example.com'),
        ImageElement('assets/logo.png'),
        BarcodeElement('12345678'),
      ],
    );

    final json = template.toJson();
    final decoded = ReceiptTemplate.fromJson(json);

    expect(decoded.paperWidth, 32);
    expect(decoded.elements, hasLength(6));
    expect(decoded.toJson(), json);
  });

  test('paperWidth default 32 bila tidak diisi', () {
    final json = <String, dynamic>{
      'elements': <dynamic>[
        <String, dynamic>{'type': 'text', 'content': 'x'},
      ],
    };

    final template = ReceiptTemplate.fromJson(json);

    expect(template.paperWidth, 32);
  });

  test('validasi tipe dan content', () {
    expect(
      () => ReceiptTemplate.fromJson(<String, dynamic>{
        'paperWidth': 32,
        'elements': <dynamic>[
          <String, dynamic>{'type': 'unknown', 'content': 'x'},
        ],
      }),
      throwsFormatException,
    );

    expect(
      () => ReceiptTemplate.fromJson(<String, dynamic>{
        'elements': <dynamic>[
          <String, dynamic>{'type': 'text'},
        ],
      }),
      throwsFormatException,
    );

    expect(
      () => ReceiptTemplate.fromJson(<String, dynamic>{
        'elements': <dynamic>[
          <String, dynamic>{'type': 'qrcode', 'content': '   '},
        ],
      }),
      throwsFormatException,
    );

    expect(
      () => ReceiptTemplate.fromJson(<String, dynamic>{
        'elements': <dynamic>[
          <String, dynamic>{'type': 'spacer', 'content': 'x'},
        ],
      }),
      throwsFormatException,
    );
  });

  test('validasi paperWidth', () {
    expect(
      () => ReceiptTemplate.fromJson(<String, dynamic>{
        'paperWidth': 0,
        'elements': <dynamic>[],
      }),
      throwsFormatException,
    );
  });
}