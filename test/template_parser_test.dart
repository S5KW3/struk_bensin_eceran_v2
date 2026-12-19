import 'package:flutter_test/flutter_test.dart';
import 'package:struk_bensin_eceran/models/multi_column.dart';
import 'package:struk_bensin_eceran/models/receipt.dart';
import 'package:struk_bensin_eceran/models/receipt_template.dart';
import 'package:struk_bensin_eceran/services/default_receipt_template.dart';
import 'package:struk_bensin_eceran/services/template_parser.dart';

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

void main() {
  const parser = TemplateParser();

  test('default: memuat items_table, qty dengan satuan, dan subtotal Rupiah',
        () {
      final receipt = _receipt();
      final data = receiptData(receipt);
      final ops = parser.parse(defaultReceiptTemplate(data), data);

      final header = ops.whereType<RowOp>().first.columns;
            expect(header.map((column) => column.text), [
              'Produk / Jumlah',
              'Subtotal',
            ]);

            final itemRows = ops
                .whereType<RowOp>()
                .where((op) => op.columns.any((column) => column.text == 'PERTALITE'));
            expect(itemRows, hasLength(1));
            expect(
              itemRows.single.columns.map((column) => column.text),
              ['PERTALITE', 'Rp 20.000'],
            );

            final detailTexts = ops
                .whereType<TextOp>()
                .map((op) => op.line.text)
                .toList();
            expect(
              detailTexts.any((line) => line.contains('1,54 L × Rp 13.000')),
              isTrue,
            );

      final totalText = ops
          .whereType<TextOp>()
          .map((op) => op.line.text)
          .where((text) => text == 'Rp 20.000');
      expect(totalText, isNotEmpty);
    });

    test('default: tanpa telepon tidak memuat baris Tlp dan tetap tabel',
        () {
      final receipt = _receipt(storeAddress: 'Jl. Contoh', storePhone: '');
      final data = receiptData(receipt);
      final ops = parser.parse(defaultReceiptTemplate(data), data);

      expect(
        ops.whereType<TextOp>().map((op) => op.line.text),
        isNot(contains('Tlp ')),
      );
      expect(
              ops.whereType<RowOp>().expand((op) => op.columns.map((c) => c.text)),
              contains('Rp 20.000'),
            );
            expect(
                          ops.whereType<TextOp>().any((op) =>
                              op.line.text.contains('1,54 L × Rp 13.000')),
                          isTrue,
                        );
    });

    test('default: alamat CRLF dan spasi diabaikan', () {
    final receipt = _receipt(
      storeAddress: 'Baris 1\r\n\r\nBaris 2\r\n',
      storePhone: '081234567890',
    );
    final data = receiptData(receipt);
    final ops = parser.parse(defaultReceiptTemplate(data), data);

    final texts = ops
        .whereType<TextOp>()
        .expand((op) => op.line.text.split('\n'))
        .where((text) => text.isNotEmpty)
        .toList();
    expect(texts, contains('Baris 1'));
    expect(texts, contains('Baris 2'));
    expect(texts.where((text) => text == 'Baris 1'), hasLength(1));
    expect(texts.where((text) => text == 'Baris 2'), hasLength(1));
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
