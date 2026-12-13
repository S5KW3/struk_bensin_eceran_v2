import 'package:flutter_test/flutter_test.dart';
import 'package:struk_bensin_eceran/models/receipt_template.dart';
import 'package:struk_bensin_eceran/services/template_parser.dart';

void main() {
  const parser = TemplateParser();
  const data = <String, String>{
    'dateTimeIso': '2026-12-10T09:30:00',
    'dateTime': '10/12/2026 09:30',
    'amount': '20000',
    'unitPrice': '13000',
    'total': '20000',
  };

  test('placeholder dengan format pipa memakai formatter', () {
    final ops = parser.parse(
      const ReceiptTemplate(
        elements: [
          TextElement(
            '{{amount|currency}} | {{unitPrice|currency}} | {{total|currency}} '
            '| {{dateTime|dd/MM/yyyy}} | {{dateTime|dd/MM/yy}} '
            '| {{dateTime|HH:mm}} | {{dateTime|HH:mm:ss}}',
          ),
        ],
      ),
      data,
    );

    expect(
      (ops.single as TextOp).line.text,
      'Rp 20.000 | Rp 13.000 | Rp 20.000 | 10/12/2026 | 10/12/26 '
      '| 09:30 | 09:30:00',
    );
  });

  test('placeholder tanpa format mempertahankan nilai mentah', () {
    final ops = parser.parse(
      const ReceiptTemplate(
        elements: [TextElement('{{amount}} | {{dateTime}}')],
      ),
      data,
    );

    expect((ops.single as TextOp).line.text, '20000 | 10/12/2026 09:30');
  });
}