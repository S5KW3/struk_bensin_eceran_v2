import 'package:esc_pos_utils_plus/esc_pos_utils_plus.dart';
import 'package:struk_bensin_eceran/models/receipt.dart';
import 'package:struk_bensin_eceran/models/receipt_line.dart';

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
    ReceiptLine(receipt.pumpNo, center: false),
    ReceiptLine(receipt.grade, center: false),
    ReceiptLine(receipt.formattedVolume, center: false),
    ReceiptLine('${receipt.unitPrice}', center: false),
    ReceiptLine('${receipt.amount}', bold: true, center: false),
    const ReceiptLine('', center: false),
    ReceiptLine(receipt.vehicleDisplay, center: false),
    const ReceiptLine('', center: false),
    const ReceiptLine(
      'Terima kasih dan selamat jalan',
      center: true,
    ),
  ];
  return lines;
}

Future<List<int>> defaultReceiptBytes(Receipt receipt) async {
  final profile = await CapabilityProfile.load(name: 'default');
  final generator = Generator(PaperSize.mm58, profile);
  final bytes = <int>[];
  for (final line in defaultReceiptLines(receipt)) {
    final styles = PosStyles(
      align: line.center ? PosAlign.center : PosAlign.left,
      bold: line.bold,
    );
    final parts = line.text.length <= 32
        ? <String>[line.text]
        : wrapReceiptLine(line.text);
    for (final part in parts) {
      bytes.addAll(generator.text(part, styles: styles));
    }
  }
  bytes.addAll(generator.cut());
  return bytes;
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