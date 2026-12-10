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
    TextElement('{{storeName}}', bold: true),
    TextElement('{{storeAddress}}'),
    if ((data['storePhone'] ?? '').trim().isNotEmpty)
      TextElement('Tlp {{storePhone}}'),
    const SpacerElement('1'),
    TextElement('{{dateTime}}'),
    TextElement('{{receiptNo}}'),
    const SpacerElement('1'),
    TextElement('{{pump}}'),
    TextElement('{{grade}}'),
    TextElement('{{volume}}'),
    TextElement('{{unitPrice}}'),
    TextElement('{{amount}}', bold: true),
    const SpacerElement('1'),
    TextElement('{{vehicle}}'),
    const SpacerElement('1'),
    const TextElement(
      'Terima kasih dan selamat jalan',
      align: ReceiptAlign.center,
    ),
  ];

  return ReceiptTemplate(paperWidth: receiptWidth, elements: elements);
}

String _two(int value) => value.toString().padLeft(2, '0');