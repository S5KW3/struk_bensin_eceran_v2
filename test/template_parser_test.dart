import 'package:flutter_test/flutter_test.dart';
import 'package:struk_bensin_eceran/models/multi_column.dart';
import 'package:struk_bensin_eceran/models/receipt.dart';
import 'package:struk_bensin_eceran/models/receipt_line.dart';
import 'package:struk_bensin_eceran/models/receipt_template.dart';
import 'package:struk_bensin_eceran/services/default_receipt_template.dart';
import 'package:struk_bensin_eceran/services/template_parser.dart';

import 'default_template_expected.dart';

Receipt _receipt({
  String storeName = 'SPBU MINI 47-42100',
  String storeAddress = 'Jl. Ahmad Yani km 3\nBalaraja',
  String storePhone = '081300005000',
  String receiptNo = '020123',
  String pumpNo = '01',
  String grade = 'PERTALITE',
  double volume = 1.54,
  int unitPrice = 13000,
    int amount = 20000,
    String vehicleNo = 'B 1234 XY',
    String operator = '',
  }) {
    return Receipt(
      id: 1,
      receiptNo: receiptNo,
      storeName: storeName,
      storeAddress: storeAddress,
      storePhone: storePhone,
      createdAt: DateTime(2026, 12, 10, 9, 30),
      pumpNo: pumpNo,
      grade: grade,
      volume: volume,
      unitPrice: unitPrice,
      amount: amount,
      vehicleNo: vehicleNo,
      operator: operator,
    );
  }

List<(String, bool, bool)> _describe(List<ReceiptLine> lines) =>
    [for (final line in lines) (line.text, line.bold, line.center)];

List<ReceiptLine> _opsToLines(List<ReceiptOp> ops) {
  final result = <ReceiptLine>[];
  for (final op in ops) {
    switch (op) {
      case TextOp(:final line):
        result.add(line);
      case SpacerOp(:final lines):
        for (var i = 0; i < lines; i++) {
          result.add(const ReceiptLine(''));
        }
      case QrOp():
              fail('Template default tidak boleh memuat QR.');
            case ImageOp():
                          fail('Template default tidak boleh memuat gambar.');
                      case RowOp():
                        fail('Template default tidak boleh memuat baris multi-kolom.');
                      }
  }
  return result;
}

void main() {
  const parser = TemplateParser();

  test('default: baris TextOp identik dengan buildReceiptLines lama', () {
    final receipt = _receipt();
    final data = receiptData(receipt);
    final template = defaultReceiptTemplate(data);
    final ops = parser.parse(template, data);

    final parsedLines = _opsToLines(ops);
    final legacyLines = defaultReceiptLines(receipt);

    expect(parsedLines, hasLength(17));
    expect(_describe(parsedLines), _describe(legacyLines));
    expect(
      ops.whereType<TextOp>().every((op) => op.size == TextSize.normal),
      isTrue,
    );
  });

  test('default: tanpa telepon dan alamat satu baris tetap identik', () {
    final receipt = _receipt(storeAddress: 'Jl. Contoh', storePhone: '');
    final data = receiptData(receipt);
    final ops = parser.parse(defaultReceiptTemplate(data), data);

    final parsedLines = _opsToLines(ops);
    final legacyLines = defaultReceiptLines(receipt);

    expect(parsedLines, hasLength(15));
    expect(_describe(parsedLines), _describe(legacyLines));
  });

  test('default: alamat CRLF dan spasi diabaikan sama dengan legacy', () {
    final receipt = _receipt(
      storeAddress: 'Baris 1\r\n\r\nBaris 2\r\n',
      storePhone: '081234567890',
    );
    final data = receiptData(receipt);
    final ops = parser.parse(defaultReceiptTemplate(data), data);

    final parsedLines = _opsToLines(ops);
    final legacyLines = defaultReceiptLines(receipt);

    expect(_describe(parsedLines), _describe(legacyLines));
  });

  test('placeholder dan alamat multiline', () {
    final ops = parser.parse(
      const ReceiptTemplate(
        elements: [
          TextElement('Halo {{name}}'),
          TextElement('Baris 1\nBaris 2'),
          TextElement('CRLF\r\nBaris 3'),
        ],
      ),
      {'name': 'Ana'},
    );

    expect(ops.whereType<TextOp>().map((op) => op.line.text).toList(), [
      'Halo Ana',
      'Baris 1',
      'Baris 2',
      'CRLF',
      'Baris 3',
    ]);
  });

  test('placeholder di RowOp diganti dan diformat per kolom', () {
    final data = receiptData(_receipt());
    final ops = parser.parse(
      const ReceiptTemplate(
        elements: [
          MultiColumnElement(
            [
              RowColumn('Total', weight: 2, align: ReceiptAlign.left),
              RowColumn(
                '{{total|currency}}',
                weight: 1,
                align: ReceiptAlign.right,
              ),
            ],
          ),
        ],
      ),
      data,
    );

    final row = ops.single as RowOp;
    expect(row.columns.map((column) => column.text).toList(), [
      'Total',
      'Rp 20.000',
    ]);
    expect(row.columns[1].align, ReceiptAlign.right);
  });

  test('placeholder transaksi mengembalikan nilai mentah tanpa label', () {
    final data = receiptData(_receipt());
    final ops = parser.parse(
      const ReceiptTemplate(
        elements: [
          TextElement(
            '{{receiptNo}}|{{pump}}|{{grade}}|{{volume}}|{{unitPrice}}|'
            '{{amount}}|{{total}}|{{vehicle}}|{{operator}}',
          ),
        ],
      ),
      data,
    );

    final line = (ops.single as TextOp).line.text;
    expect(line, contains('020123'));
    expect(line, isNot(contains('Receipt No.')));
    expect(line, isNot(contains('Pump No.')));
    expect(line, isNot(contains('Unit Price')));
    expect(line, isNot(contains('Amount')));
  });

  test('placeholder operator memakai receipt.operator', () {
    final data = receiptData(_receipt(operator: 'ARYA'));
    final ops = parser.parse(
      const ReceiptTemplate(elements: [TextElement('{{operator}}')]),
      data,
    );

    expect((ops.single as TextOp).line.text, 'ARYA');
  });

  test('placeholder tidak dikenal dipertahankan', () {
    final ops = parser.parse(
      const ReceiptTemplate(elements: [TextElement('Toko {{missing}}')]),
      {},
    );

    expect((ops.single as TextOp).line.text, 'Toko {{missing}}');
  });

  test('align right memakai leading padding 32 karakter', () {
    final ops = parser.parse(
      const ReceiptTemplate(elements: [TextElement('01', align: ReceiptAlign.right)]),
      {},
    );

    final line = (ops.single as TextOp).line;
    expect(line.text, ' ' * 30 + '01');
    expect(line.center, isFalse);
  });

  test('size disimpan di TextOp', () {
    final ops = parser.parse(
      const ReceiptTemplate(
        elements: [
          TextElement('x', size: TextSize.wide),
          TextElement('y', size: TextSize.big),
        ],
      ),
      {},
    );

    expect((ops[0] as TextOp).size, TextSize.wide);
    expect((ops[1] as TextOp).size, TextSize.big);
  });

  test('divider memakai tanda - sampai lebar kertas', () {
    final ops = parser.parse(
      const ReceiptTemplate(elements: [DividerElement('')]),
      {},
    );

    expect((ops.single as TextOp).line.text, '-' * 32);
  });

  test('spacer memakai jumlah baris dari content', () {
    final ops = parser.parse(
      const ReceiptTemplate(elements: [SpacerElement('2')]),
      {},
    );

    expect((ops.single as SpacerOp).lines, 2);
  });

  test('qrcode memproduksi QrOp dengan payload', () {
    final ops = parser.parse(
      const ReceiptTemplate(elements: [QrCodeElement('ABC123')]),
      {},
    );

    expect(ops.single, isA<QrOp>());
    expect((ops.single as QrOp).payload, 'ABC123');
  });

  test('image memproduksi ImageOp dengan path, width, dan align', () {
      final ops = parser.parse(
        const ReceiptTemplate(
          elements: [
            ImageElement('assets/logo.png', width: 300, align: ReceiptAlign.center),
          ],
        ),
        {},
      );

      expect(ops.single, isA<ImageOp>());
      expect((ops.single as ImageOp).path, 'assets/logo.png');
      expect((ops.single as ImageOp).width, 300);
      expect((ops.single as ImageOp).align, ReceiptAlign.center);
    });

    test('barcode tetap ditolak dengan pesan jelas', () {
      expect(
        () => parser.parse(
          const ReceiptTemplate(elements: [BarcodeElement('12345')]),
          {},
        ),
        throwsA(
          isA<UnsupportedElementException>().having(
            (error) => error.type,
            'type',
            'barcode',
          ),
        ),
      );
    });

    test('baris Tlp di-skip bila storePhone kosong atau hanya spasi', () {
      const template = ReceiptTemplate(
        elements: [TextElement('Tlp {{storePhone}}')],
      );

      expect(parser.parse(template, {'storePhone': ''}), isEmpty);
      expect(parser.parse(template, {'storePhone': '   '}), isEmpty);
    });

    test('baris Tlp tetap muncul dan left bila storePhone terisi', () {
      final ops = parser.parse(
        const ReceiptTemplate(elements: [TextElement('Tlp {{storePhone}}')]),
        {'storePhone': '081300005000'},
      );

      expect(ops, hasLength(1));
      final line = (ops.single as TextOp).line;
      expect(line.text, 'Tlp 081300005000');
      expect(line.center, isFalse);
    });

    test('hanya baris dengan semua placeholder kosong yang di-skip', () {
      final ops = parser.parse(
        const ReceiptTemplate(
          elements: [
            TextElement('Tlp {{storePhone}}\nHalo {{storeName}}'),
          ],
        ),
        {'storePhone': '', 'storeName': 'Toko'},
      );

      expect(ops.whereType<TextOp>().map((op) => op.line.text).toList(), [
              'Halo Toko',
            ]);
          });

          test('placeholder kosong tidak meng-skip baris bila ada placeholder terisi',
              () {
            final ops = parser.parse(
              const ReceiptTemplate(
                elements: [TextElement('Tlp {{storePhone}} {{storeName}}')],
              ),
              {'storePhone': '', 'storeName': 'Toko'},
            );

            expect(ops, hasLength(1));
            expect((ops.single as TextOp).line.text, 'Tlp  Toko');
          });
        }
