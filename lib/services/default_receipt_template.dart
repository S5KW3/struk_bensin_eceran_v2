import '../models/receipt.dart';
import '../models/receipt_line.dart';
import '../models/receipt_template.dart';

Map<String, String> receiptData(Receipt receipt, {DateTime? printedAt}) {
  final now = printedAt ?? receipt.createdAt;

  return {
    'storeName': receipt.storeName,
    'storeAddress': receipt.storeAddress,
    'storePhone': receipt.storePhone,
    'dateTime': leftRight(
      '${_two(now.day)}/${_two(now.month)}/${now.year}',
      '${_two(now.hour)}:${_two(now.minute)}',
      receiptWidth,
    ),
    'receiptNo': 'Receipt No. :${receipt.receiptNo}',
    'pump': leftRight('Pump No.', receipt.pumpNo, receiptWidth),
    'grade': leftRight('Grade', receipt.grade, receiptWidth),
    'volume': leftRight('Volume', receipt.formattedVolume, receiptWidth),
    'unitPrice': leftRight('Unit Price', '${receipt.unitPrice}', receiptWidth),
    'amount': leftRight('Amount', '${receipt.amount}', receiptWidth),
    'vehicle': leftRight('Vehicle No.', receipt.vehicleDisplay, receiptWidth),
  };
}

ReceiptTemplate defaultReceiptTemplate(Map<String, String> data) {
  final elements = <ReceiptElement>[
    const TextElement('{{storeName}}', bold: true),
    const TextElement('{{storeAddress}}'),
    if ((data['storePhone'] ?? '').trim().isNotEmpty)
      const TextElement('Tlp {{storePhone}}'),
    const SpacerElement('1'),
    const TextElement('{{dateTime}}'),
    const TextElement('{{receiptNo}}'),
    const SpacerElement('1'),
    const TextElement('{{pump}}'),
    const TextElement('{{grade}}'),
    const TextElement('{{volume}}'),
    const TextElement('{{unitPrice}}'),
    const TextElement('{{amount}}', bold: true),
    const SpacerElement('1'),
    const TextElement('{{vehicle}}'),
    const SpacerElement('1'),
    const TextElement(
      'Terima kasih dan selamat jalan',
      align: ReceiptAlign.center,
    ),
  ];

  return ReceiptTemplate(paperWidth: receiptWidth, elements: elements);
}

String _two(int value) => value.toString().padLeft(2, '0');