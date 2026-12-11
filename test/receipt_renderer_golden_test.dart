import 'package:esc_pos_utils_plus/esc_pos_utils_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:struk_bensin_eceran/models/receipt.dart';
import 'package:struk_bensin_eceran/models/receipt_line.dart';
import 'package:struk_bensin_eceran/models/receipt_template.dart';
import 'package:struk_bensin_eceran/services/default_receipt_template.dart';
import 'package:struk_bensin_eceran/services/receipt_renderer.dart';
import 'package:struk_bensin_eceran/services/template_parser.dart';
import 'package:struk_bensin_eceran/utils/format.dart';

/// Referensi freeze dari implementasi lama. Jangan diganti dengan
/// ReceiptBuilder.build() agar tes tidak tautologis.
List<ReceiptLine> _legacyBuildReceiptLines(
  Receipt receipt, {
  DateTime? printedAt,
}) {
  final now = printedAt ?? receipt.createdAt;
  final lines = <ReceiptLine>[
    ReceiptLine(receipt.storeName, bold: true, center: false),
    ..._legacyAddressLines(receipt.storeAddress),
    if (receipt.storePhone.trim().isNotEmpty)
      ReceiptLine('Tlp ${receipt.storePhone}', center: false),
    const ReceiptLine('', center: false),
    ReceiptLine(
      leftRight(
        '${_legacyTwo(now.day)}/${_legacyTwo(now.month)}/${now.year}',
        '${_legacyTwo(now.hour)}:${_legacyTwo(now.minute)}',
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

List<ReceiptLine> _legacyAddressLines(String address) {
  final lines = <ReceiptLine>[];
  for (final raw in address.split('\n')) {
    final line = raw.endsWith('\r') ? raw.substring(0, raw.length - 1) : raw;
    if (line.trim().isEmpty) continue;
    lines.add(ReceiptLine(line, center: false));
  }
  return lines;
}

String _legacyTwo(int value) => value.toString().padLeft(2, '0');

List<int> _legacyPrintLine(Generator generator, ReceiptLine line) {
  final styles = PosStyles(
    align: line.center ? PosAlign.center : PosAlign.left,
    bold: line.bold,
  );
  final bytes = <int>[];
  final parts = line.text.length <= receiptWidth
      ? <String>[line.text]
      : wrapReceiptLine(line.text);
  for (final part in parts) {
    bytes.addAll(generator.text(part, styles: styles));
  }
  return bytes;
}

Future<List<int>> _legacyBuildBytes(
  Receipt receipt, {
  DateTime? printedAt,
}) async {
  final profile = await CapabilityProfile.load(name: 'default');
  final generator = Generator(PaperSize.mm58, profile);
  final bytes = <int>[];
  for (final line in _legacyBuildReceiptLines(receipt, printedAt: printedAt)) {
    bytes.addAll(_legacyPrintLine(generator, line));
  }
  bytes.addAll(generator.cut());
  return bytes;
}

Future<List<int>> _renderTemplate(
  ReceiptTemplate template,
  Map<String, String> data,
) async {
  final ops = const TemplateParser().parse(template, data);
  return const ReceiptRenderer().render(
    ops,
    paperWidth: template.paperWidth,
  );
}

bool _containsSequence(List<int> bytes, List<int> sequence) {
  if (sequence.isEmpty) return true;
  for (var i = 0; i <= bytes.length - sequence.length; i++) {
    var matched = true;
    for (var j = 0; j < sequence.length; j++) {
      if (bytes[i + j] != sequence[j]) {
        matched = false;
        break;
      }
    }
    if (matched) return true;
  }
  return false;
}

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
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('renderer default identik bytes dengan referensi legacy', () async {
    final receipts = <Receipt>[
      _receipt(),
      _receipt(storeAddress: 'Jl. Contoh', storePhone: ''),
      _receipt(
        storeAddress: 'Jl. Ahmad Yani km 3\nBalaraja\n',
        storePhone: '081234567890',
      ),
      _receipt(
        storeAddress:
            'Jl. Contoh yang cukup panjang untuk melewati batas 32 karakter',
        storePhone: '081234567890',
      ),
    ];

    for (final receipt in receipts) {
      final data = receiptData(receipt);
      final template = defaultReceiptTemplate(data);
      final ops = const TemplateParser().parse(template, data);
      final newBytes = await const ReceiptRenderer().render(
        ops,
        paperWidth: template.paperWidth,
      );
      final legacyBytes = await _legacyBuildBytes(receipt);

      expect(newBytes, legacyBytes, reason: 'bytes berbeda untuk $receipt');
    }
  });

  test('size wide/big memakai bytes style berbeda', () async {
    final normal = await const ReceiptRenderer().render(
      [const TextOp(ReceiptLine('X'), TextSize.normal)],
    );
    final wide = await const ReceiptRenderer().render(
      [const TextOp(ReceiptLine('X'), TextSize.wide)],
    );
    final big = await const ReceiptRenderer().render(
      [const TextOp(ReceiptLine('X'), TextSize.big)],
    );

    expect(wide, isNot(equals(normal)));
    expect(big, isNot(equals(normal)));
  });

  test('size wide memakai GS ! 0x10 dan big 0x11', () async {
    // Catatan: esc_pos_utils_plus 2.0.4 memakai GS ! (0x1D 0x21), bukan
    // ESC ! (0x1B 0x21), untuk perintah ukuran karakter.
    final wideBytes = await _renderTemplate(
      const ReceiptTemplate(
        paperWidth: 32,
        elements: [TextElement('WIDE', size: TextSize.wide)],
      ),
      const <String, String>{},
    );
    expect(
      _containsSequence(wideBytes, [0x1D, 0x21, 0x10]),
      isTrue,
      reason: 'wide harus memakai GS ! 0x10',
    );

    final bigBytes = await _renderTemplate(
      const ReceiptTemplate(
        paperWidth: 32,
        elements: [TextElement('BIG', size: TextSize.big)],
      ),
      const <String, String>{},
    );
    expect(
      _containsSequence(bigBytes, [0x1D, 0x21, 0x11]),
      isTrue,
      reason: 'big harus memakai GS ! 0x11',
    );
  });

  test('storePhone kosong: tanpa baris Tlp dan bytes identik legacy',
      () async {
    final receipt = _receipt(storeAddress: 'Jl. Contoh', storePhone: '');
    expect(
      _legacyBuildReceiptLines(receipt)
          .any((line) => line.text.startsWith('Tlp ')),
      isFalse,
    );

    final data = receiptData(receipt);
    final newBytes = await _renderTemplate(defaultReceiptTemplate(data), data);
    expect(newBytes, await _legacyBuildBytes(receipt));
  });

  test('teks panjang memicu wrapReceiptLine dan bytes identik legacy',
      () async {
    // Receipt tidak punya field item name; storeName adalah teks terpanjang
    // yang memakai jalur wrapReceiptLine yang sama.
    final receipt = _receipt(
      storeName:
          'SPBU MINI 47-42100 NAMA TOKO PANJANG DICETAK DENGAN WRAP',
    );
    expect(receipt.storeName.length, greaterThan(receiptWidth));

    final data = receiptData(receipt);
    final newBytes = await _renderTemplate(defaultReceiptTemplate(data), data);
    expect(newBytes, await _legacyBuildBytes(receipt));
  });

  test('nama toko non-ASCII "Toko É" bytes identik legacy', () async {
      final receipt = _receipt(storeName: 'Toko É');
      final data = receiptData(receipt);
      expect(data['storeName'], 'Toko É');

      final newBytes = await _renderTemplate(defaultReceiptTemplate(data), data);
      expect(newBytes, await _legacyBuildBytes(receipt));
    });

    test('golden empty: header/receiptNo left, tanpa Tlp, bytes legacy',
        () async {
      final receipt = _receipt(storeAddress: 'Jl. Contoh', storePhone: '');
      final data = receiptData(receipt);
      final template = defaultReceiptTemplate(data);

      final header = template.elements.firstWhere(
        (element) =>
            element is TextElement && element.content == '{{storeName}}',
      ) as TextElement;
      final receiptNo = template.elements.firstWhere(
        (element) =>
            element is TextElement && element.content == '{{receiptNo}}',
      ) as TextElement;

      expect(header.align, ReceiptAlign.left);
      expect(receiptNo.align, ReceiptAlign.left);
      expect(
        template.elements,
        isNot(contains(
          isA<TextElement>()
              .having((element) => element.content, 'content', 'Tlp {{storePhone}}'),
        )),
      );

      expect(await _renderTemplate(template, data), await _legacyBuildBytes(receipt));
    });

    test('golden filled: header/receiptNo left, ada Tlp left, bytes legacy',
        () async {
      final receipt = _receipt(storePhone: '081300005000');
      final data = receiptData(receipt);
      final template = defaultReceiptTemplate(data);

      final header = template.elements.firstWhere(
        (element) =>
            element is TextElement && element.content == '{{storeName}}',
      ) as TextElement;
      final receiptNo = template.elements.firstWhere(
        (element) =>
            element is TextElement && element.content == '{{receiptNo}}',
      ) as TextElement;
      final phone = template.elements.firstWhere(
        (element) =>
            element is TextElement && element.content == 'Tlp {{storePhone}}',
      ) as TextElement;

      expect(header.align, ReceiptAlign.left);
          expect(receiptNo.align, ReceiptAlign.left);
          expect(phone.align, ReceiptAlign.left);
          expect(phone.content, 'Tlp {{storePhone}}');

      expect(await _renderTemplate(template, data), await _legacyBuildBytes(receipt));
    });
  }
