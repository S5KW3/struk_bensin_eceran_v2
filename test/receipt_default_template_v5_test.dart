import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:struk_bensin_eceran/data/database_helper.dart';
import 'package:struk_bensin_eceran/models/receipt.dart';
import 'package:struk_bensin_eceran/models/receipt_item.dart';
import 'package:struk_bensin_eceran/models/receipt_template.dart';
import 'package:struk_bensin_eceran/services/default_receipt_template.dart';
import 'package:struk_bensin_eceran/services/receipt_template_repository.dart';
import 'package:struk_bensin_eceran/services/template_parser.dart';

import 'database_test_utils.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  Database? db;
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('template_default_v5_');
    db = await openV5Database(tempDir.path);
  });

  tearDown(() async {
    await db?.close();
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('default v5 memakai items_table 2 kolom, dua baris, dan subtotal Rupiah',
      () {
    final template = defaultReceiptTemplate(receiptData(_receipt()));
    final table =
        template.elements.whereType<ItemsTableElement>().single;

    expect(table.columns, hasLength(2));
    expect(table.columns[0].key, 'productName');
    expect(table.columns[0].label, 'Produk / Jumlah');
    expect(table.columns[1].key, 'subtotal');
    expect(table.columns[1].format, 'currency');
    expect(table.showUnitPrice, isTrue);
    expect(table.showHeader, isTrue);
    expect(table.dividerBefore, isTrue);
    expect(table.dividerAfter, isTrue);

    final texts = template.elements
        .whereType<TextElement>()
        .map((element) => element.content);
    expect(texts, contains('Operator/Kasir: {{operator}}'));
    expect(texts, contains('Vehicle/Pembeli: {{vehicle}}'));
    expect(texts, contains('{{total|currency}}'));
  });

  test('default v5 round-trip JSON mempertahankan dua baris dan subtotal Rupiah',
      () {
    final template = defaultReceiptTemplate(receiptData(_receipt()));
    final json = template.toJson();
    final decoded = ReceiptTemplate.fromJson(json);

    expect(decoded.toJson(), json);

    final table = decoded.elements.whereType<ItemsTableElement>().single;
    expect(table.showUnitPrice, isTrue);
    expect(table.columns[1].format, 'currency');
  });

  test('items_table lama tanpa properti format tetap valid dan raw', () {
    final template = ReceiptTemplate.fromJson(<String, dynamic>{
      'paperWidth': 32,
      'elements': [
        {
          'type': 'items_table',
          'columns': [
            {'key': 'productName', 'label': 'Produk', 'weight': 4},
            {'key': 'quantity', 'label': 'Volume', 'weight': 2},
            {'key': 'subtotal', 'label': 'Subtotal', 'weight': 3},
          ],
          'showHeader': true,
          'dividerBefore': true,
          'dividerAfter': true,
        },
      ],
    });

    final table = template.elements.single as ItemsTableElement;
    expect(table.columns[1].showUnit, isFalse);
    expect(table.columns[1].format, 'raw');
    expect(table.columns[2].format, 'raw');
  });

  test('parser default v5 menampilkan dua baris, qty×harga, dan subtotal Rupiah',
      () {
    final receipt = _receipt();
    final data = receiptData(receipt);
    final template = defaultReceiptTemplate(data);
    const parser = TemplateParser();

    final one = parser.parse(template, data, items: [
      _item('PERTALITE', 'L', 1.54, 13000, 20000),
    ]);
    expect(_rowTexts(one), contains('PERTALITE'));
    expect(_rowTexts(one), contains('Rp 20.000'));
    expect(_textTexts(one).any((line) => line.contains('1,54 L × Rp 13.000')), isTrue);

    final three = parser.parse(template, data, items: [
      _item('PERTALITE', 'L', 2, 10000, 20000),
      _item('PERTAMAX', 'L', 3, 8000, 24000),
      _item('GAS LPG 3KG', 'TABUNG', 1, 15000, 15000),
    ]);
    expect(_rowTexts(three), contains('Rp 20.000'));
    expect(_rowTexts(three), contains('Rp 24.000'));
    expect(_rowTexts(three), contains('Rp 15.000'));
    expect(_textTexts(three).any((line) => line.contains('2,00 L × Rp 10.000')), isTrue);
    expect(_textTexts(three).any((line) => line.contains('3,00 L × Rp 8.000')), isTrue);
    expect(_textTexts(three).any((line) => line.contains('1,00 TABUNG × Rp 15.000')), isTrue);
  });

  test('sync mengganti default lama, tidak menyentuh custom, dan idempoten',
      () async {
    final repository = ReceiptTemplateRepository(db!);
    final oldId = await repository.insertTemplate(
      'Default',
      _legacyDefaultTemplate(withTlp: true),
    );
    await repository.setActiveTemplate(oldId);

    const custom = ReceiptTemplate(
      elements: [TextElement('CUSTOM {{storeName}}')],
    );
    final customId = await repository.insertTemplate(
      'Default (Imported)',
      custom,
    );

    await DatabaseHelper.seedDefaultTemplateIfEmpty(db!);

    final records = await repository.getAllTemplates();
    final activeRecord = records.firstWhere((record) => record.isActive);
    final active = activeRecord.template;
    final canonical = canonicalDefaultTemplate();

    expect(activeRecord.id, oldId);
    expect(jsonEncode(active.toJson()), jsonEncode(canonical.toJson()));
    final storedCustom =
        (await repository.getAllTemplates())
            .firstWhere((record) => record.id == customId)
            .template;
    expect(jsonEncode(storedCustom.toJson()), jsonEncode(custom.toJson()));

    final before = jsonEncode(active.toJson());
    await DatabaseHelper.syncDefaultTemplateIfNeeded(db!);
    final after = (await repository.getAllTemplates())
        .firstWhere((record) => record.id == oldId)
        .template;
    expect(jsonEncode(after.toJson()), before);
  });

  test('sync tidak menimpa template custom aktif', () async {
    final repository = ReceiptTemplateRepository(db!);
    const custom = ReceiptTemplate(
      elements: [TextElement('CUSTOM {{storeName}}')],
    );
    final id = await repository.insertTemplate('Custom', custom);
    await repository.setActiveTemplate(id);

    await DatabaseHelper.seedDefaultTemplateIfEmpty(db!);

    final stored = (await repository.getAllTemplates()).single.template;
    expect(stored.elements.single.content, 'CUSTOM {{storeName}}');
  });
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

ReceiptItem _item(
  String name,
  String unit,
  double quantity,
  int price,
  int subtotal,
) {
  return ReceiptItem(
    receiptId: 1,
    productName: name,
    unit: unit,
    quantity: quantity,
    unitPrice: price,
    subtotal: subtotal,
  );
}

List<String> _rowTexts(List<ReceiptOp> ops) => ops
    .whereType<RowOp>()
    .expand((op) => op.columns.map((column) => column.text))
    .toList();

List<String> _textTexts(List<ReceiptOp> ops) => ops
    .whereType<TextOp>()
    .map((op) => op.line.text)
    .toList();

ReceiptTemplate _legacyDefaultTemplate({bool withTlp = true}) {
  final elements = <ReceiptElement>[
    const TextElement('{{storeName}}',
        align: ReceiptAlign.center, bold: true),
    const TextElement('{{storeAddress}}', align: ReceiptAlign.center),
    if (withTlp)
      const TextElement('Tlp {{storePhone}}', align: ReceiptAlign.center),
    const SpacerElement('1'),
    const TextElement('{{dateTime}}', align: ReceiptAlign.left),
    const TextElement('{{receiptNo}}', align: ReceiptAlign.center),
    const SpacerElement('1'),
    const TextElement('{{pump}}', align: ReceiptAlign.left),
    const TextElement('{{grade}}', align: ReceiptAlign.left),
    const TextElement('{{volume}}', align: ReceiptAlign.left),
    const TextElement('{{unitPrice}}', align: ReceiptAlign.left),
    const TextElement(
      '{{amount}}',
      bold: true,
      align: ReceiptAlign.left,
    ),
    const SpacerElement('1'),
    const TextElement('{{vehicle}}', align: ReceiptAlign.left),
    const SpacerElement('1'),
    const TextElement(
      'Terima kasih dan selamat jalan',
      align: ReceiptAlign.center,
    ),
  ];

  return ReceiptTemplate(paperWidth: 32, elements: elements);
}