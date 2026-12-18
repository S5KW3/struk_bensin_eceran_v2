import 'package:struk_bensin_eceran/models/receipt.dart';
import 'package:struk_bensin_eceran/models/receipt_line.dart';
import 'package:struk_bensin_eceran/models/receipt_template.dart';
import 'package:struk_bensin_eceran/services/receipt_renderer.dart';
import 'package:struk_bensin_eceran/services/template_parser.dart';

import 'package:struk_bensin_eceran/services/default_receipt_template.dart';

/// Template fixture untuk golden test default. Tidak memakai
/// [defaultReceiptTemplate] agar tes tetap bisa mendeteksi perubahan struktur.
ReceiptTemplate _expectedDefaultTemplate(Receipt receipt) {
  return ReceiptTemplate(
    paperWidth: 32,
    elements: [
      const TextElement('{{storeName}}',
          bold: true, align: ReceiptAlign.left),
      const TextElement('{{storeAddress}}', align: ReceiptAlign.left),
      if (receipt.storePhone.trim().isNotEmpty)
        const TextElement(
          'Tlp {{storePhone}}',
          align: ReceiptAlign.left,
        ),
      const SpacerElement('1'),
      const TextElement('{{dateTime}}', align: ReceiptAlign.left),
      const TextElement('{{receiptNo}}', align: ReceiptAlign.left),
      const SpacerElement('1'),
      const TextElement('Pompa/Meja: {{pump}}', align: ReceiptAlign.left),
      const TextElement(
        'Operator/Kasir: {{operator}}',
        align: ReceiptAlign.left,
      ),
      const TextElement(
        'Vehicle/Pembeli: {{vehicle}}',
        align: ReceiptAlign.left,
      ),
      const SpacerElement('1'),
      ItemsTableElement(
        columns: [
          ItemsTableColumn(
                      key: 'productName',
                      label: 'Produk',
                      weight: 5,
                      align: ReceiptAlign.left,
                    ),
                    ItemsTableColumn(
                      key: 'quantity',
                      label: 'Qty',
                      weight: 3,
                      align: ReceiptAlign.right,
                      showUnit: true,
                    ),
                    ItemsTableColumn(
                      key: 'subtotal',
                      label: 'Subtotal',
                      weight: 4,
                      align: ReceiptAlign.right,
                      format: 'currency',
                    ),
        ],
        showHeader: true,
        dividerBefore: true,
        dividerAfter: true,
      ),
      const TextElement(
        '{{total|currency}}',
        bold: true,
        align: ReceiptAlign.left,
      ),
      const SpacerElement('1'),
      const TextElement(
        'Terima kasih dan selamat jalan',
        align: ReceiptAlign.center,
      ),
    ],
  );
}

Future<List<int>> defaultReceiptBytes(Receipt receipt) async {
  final template = _expectedDefaultTemplate(receipt);
  final ops = const TemplateParser().parse(
    template,
    receiptData(receipt),
  );
  return const ReceiptRenderer().render(ops, paperWidth: 32);
}

/// Helper teks untuk tes parser. Baris tabel tidak dimasukkan sebagai
/// [ReceiptLine] karena bentuknya [RowOp].
List<ReceiptLine> defaultReceiptLines(Receipt receipt) {
  final now = receipt.createdAt;
  final lines = <ReceiptLine>[
    ReceiptLine(receipt.storeName, bold: true, center: false),
    ..._addressLines(receipt.storeAddress),
    if (receipt.storePhone.trim().isNotEmpty)
      ReceiptLine('Tlp ${receipt.storePhone}', center: false),
    const ReceiptLine('', center: false),
    ReceiptLine(
      leftRight(
        '${_two(now.day)}/${_two(now.month)}/${now.year}',
        '${_two(now.hour)}:${_two(now.minute)}',
        32,
      ),
      center: false,
    ),
    ReceiptLine(receipt.receiptNo, center: false),
    const ReceiptLine('', center: false),
    ReceiptLine('Pompa/Meja: ${receipt.pumpNo}', center: false),
    if (receipt.operator.trim().isNotEmpty)
      ReceiptLine('Operator/Kasir: ${receipt.operator}', center: false),
    ReceiptLine(
      'Vehicle/Pembeli: ${receipt.vehicleDisplay}',
      center: false,
    ),
    const ReceiptLine('', center: false),
    ReceiptLine('-' * 32, center: false),
        ReceiptLine(
          '${receipt.grade} ${receipt.formattedVolume} L '
          '${_formatRupiah(receipt.amount)}',
          center: false,
        ),
        ReceiptLine('-' * 32, center: false),
    ReceiptLine(
      _formatRupiah(receipt.amount),
      bold: true,
      center: false,
    ),
    const ReceiptLine('', center: false),
    const ReceiptLine(
      'Terima kasih dan selamat jalan',
      center: true,
    ),
  ];
  return lines;
}

List<ReceiptLine> _addressLines(String address) {
  final lines = <ReceiptLine>[];
  for (final raw in address.split('\n')) {
    final line = raw.endsWith('\r') ? raw.substring(0, raw.length - 1) : raw;
    if (line.trim().isEmpty) continue;
    lines.add(ReceiptLine(line, center: false));
  }
  return lines;
}

String _two(int value) => value.toString().padLeft(2, '0');

String _formatRupiah(int value) {
  final digits = value.toString();
  final buffer = StringBuffer();
  for (var index = 0; index < digits.length; index++) {
    if (index > 0 && (digits.length - index) % 3 == 0) {
      buffer.write('.');
    }
    buffer.write(digits[index]);
  }
  return 'Rp $buffer';
}