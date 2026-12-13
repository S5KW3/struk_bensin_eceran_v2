import '../models/app_settings.dart';
import '../models/receipt.dart';
import '../models/receipt_line.dart';
import '../models/receipt_template.dart';

Map<String, String> receiptData(Receipt receipt, {DateTime? printedAt}) {
  final now = printedAt ?? receipt.createdAt;

  return {
    'storeName': receipt.storeName,
    'storeAddress': receipt.storeAddress,
    'storePhone': receipt.storePhone,
    'dateTimeIso': now.toIso8601String(),
    'total': '${receipt.amount}',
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
    // Semua baris non-footer default rata kiri secara eksplisit, bukan
    // bergantung pada nilai default konstruktor, agar template baru dan
    // template hasil seeding tidak pernah ter-center.
    const TextElement('{{storeName}}',
        bold: true, align: ReceiptAlign.left),
    const TextElement('{{storeAddress}}', align: ReceiptAlign.left),
    if ((data['storePhone'] ?? '').trim().isNotEmpty)
      const TextElement(
        'Tlp {{storePhone}}',
        align: ReceiptAlign.left,
      ),
    const SpacerElement('1'),
    const TextElement('{{dateTime}}', align: ReceiptAlign.left),
    const TextElement('{{receiptNo}}', align: ReceiptAlign.left),
    const SpacerElement('1'),
    const TextElement('{{pump}}', align: ReceiptAlign.left),
    const TextElement('{{grade}}', align: ReceiptAlign.left),
    const TextElement('{{volume}}', align: ReceiptAlign.left),
    const TextElement('{{unitPrice}}', align: ReceiptAlign.left),
    const TextElement('{{amount}}',
        bold: true, align: ReceiptAlign.left),
    const SpacerElement('1'),
    const TextElement('{{vehicle}}', align: ReceiptAlign.left),
    const SpacerElement('1'),
    const TextElement(
      'Terima kasih dan selamat jalan',
      align: ReceiptAlign.center,
    ),
  ];

  return ReceiptTemplate(paperWidth: receiptWidth, elements: elements);
}

/// Template default kanonik memakai [AppSettings] default.
ReceiptTemplate canonicalDefaultTemplate() {
  const settings = AppSettings();
  return _defaultTemplateForPhone(settings.storePhone);
}

/// True bila struktur elemen sama dengan default, mengabaikan align.
///
/// Dipakai untuk menormalkan template default hasil seed yang masih rusak
/// (mis. header/receiptNo center). Template dengan isi/format berbeda dianggap
/// custom dan tidak ditimpa.
bool isDefaultTemplateStructure(ReceiptTemplate template) {
  if (template.paperWidth != receiptWidth) return false;
  return _sameStructure(template, _defaultTemplateForPhone('0')) ||
      _sameStructure(template, _defaultTemplateForPhone(''));
}

bool _sameStructure(ReceiptTemplate a, ReceiptTemplate b) {
  if (a.elements.length != b.elements.length) return false;
  for (var i = 0; i < a.elements.length; i++) {
    final x = a.elements[i];
    final y = b.elements[i];
    if (x.type != y.type ||
        x.content != y.content ||
        x.bold != y.bold ||
        x.size != y.size) {
      return false;
    }
  }
  return true;
}

ReceiptTemplate _defaultTemplateForPhone(String phone) {
  return defaultReceiptTemplate({
    'storeName': '{{storeName}}',
    'storeAddress': '{{storeAddress}}',
    'storePhone': phone,
  });
}

String _two(int value) => value.toString().padLeft(2, '0');
