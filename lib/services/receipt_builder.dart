import 'package:esc_pos_utils_plus/esc_pos_utils_plus.dart';

import '../models/receipt.dart';
import '../utils/format.dart';

const int receiptWidth = 32;

class ReceiptLine {
  const ReceiptLine(
    this.text, {
    this.bold = false,
    this.center = false,
  });

  final String text;
  final bool bold;
  final bool center;
}

class ReceiptBuilder {
  const ReceiptBuilder._();

  static Future<List<int>> build(Receipt receipt, {DateTime? printedAt}) async {
    final profile = await CapabilityProfile.load();
    final generator = Generator(PaperSize.mm58, profile);
    final bytes = <int>[];

    void add(List<int> data) => bytes.addAll(data);

    for (final line in buildReceiptLines(receipt, printedAt: printedAt)) {
      add(_printLine(generator, line));
    }
    add(generator.cut());

    return bytes;
  }

  static List<int> _printLine(Generator generator, ReceiptLine line) {
    final styles = PosStyles(
      align: line.center ? PosAlign.center : PosAlign.left,
      bold: line.bold,
    );
    final bytes = <int>[];
    // Satu baris struk = satu panggilan generator.text. Untuk baris normal
    // (<= 32 karakter) tidak ada loop yang bisa melakukan cetak ganda.
    final parts = line.text.length <= receiptWidth
        ? <String>[line.text]
        : wrapReceiptLine(line.text);
    for (final part in parts) {
      bytes.addAll(generator.text(part, styles: styles));
    }
    return bytes;
  }

  static List<ReceiptLine> buildReceiptLines(
    Receipt receipt, {
    DateTime? printedAt,
  }) {
    final now = printedAt ?? receipt.createdAt;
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
          receiptWidth,
        ),
        center: false,
      ),
      ReceiptLine('Receipt No. :${receipt.receiptNo}', center: false),
      const ReceiptLine('', center: false),
      ReceiptLine(
        leftRight('Pump No.', receipt.pumpNo, receiptWidth),
        center: false,
      ),
      ReceiptLine(
        leftRight('Grade', receipt.grade, receiptWidth),
        center: false,
      ),
      ReceiptLine(
        leftRight('Volume', formatVolume(receipt.volume), receiptWidth),
        center: false,
      ),
      ReceiptLine(
        leftRight('Unit Price', '${receipt.unitPrice}', receiptWidth),
        center: false,
      ),
      ReceiptLine(
        leftRight('Amount', '${receipt.amount}', receiptWidth),
        bold: true,
        center: false,
      ),
      const ReceiptLine('', center: false),
      ReceiptLine(
        leftRight('Vehicle No.', receipt.vehicleDisplay, receiptWidth),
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

  static List<ReceiptLine> _addressLines(String address) {
    final lines = <ReceiptLine>[];
    for (final raw in address.split('\n')) {
      final line = raw.endsWith('\r') ? raw.substring(0, raw.length - 1) : raw;
      if (line.trim().isEmpty) continue;
      lines.add(ReceiptLine(line, center: false));
    }
    return lines;
  }

  static String _two(int value) => value.toString().padLeft(2, '0');
}

String leftRight(String left, String right, int width) {
  final remaining = width - left.length - right.length;
  if (remaining < 0) return left + right;
  return left + (' ' * remaining) + right;
}

List<String> wrapReceiptLine(String text, {int maxChars = receiptWidth}) {
  if (maxChars <= 0) return [text];

  final lines = <String>[];
  for (final paragraph in text.split('\n')) {
    if (paragraph.isEmpty) {
      lines.add('');
      continue;
    }

    final buffer = StringBuffer();
    var count = 0;
    for (final rune in paragraph.runes) {
      if (count == maxChars) {
        lines.add(buffer.toString());
        buffer.clear();
        count = 0;
      }
      buffer.writeCharCode(rune);
      count++;
    }
    lines.add(buffer.toString());
  }
  return lines;
}
