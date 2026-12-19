import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:struk_bensin_eceran/data/database_helper.dart';
import 'package:struk_bensin_eceran/models/receipt.dart';
import 'package:struk_bensin_eceran/models/receipt_template.dart';
import 'package:struk_bensin_eceran/services/default_receipt_template.dart';
import 'package:struk_bensin_eceran/services/receipt_builder.dart';
import 'package:struk_bensin_eceran/services/receipt_template_repository.dart';
import 'package:struk_bensin_eceran/services/receipt_template_resolver.dart';

import 'database_test_utils.dart';
import 'default_template_expected.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();

  Database? db;
  late Directory tempDir;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('receipt_sync_');
    db = await openV2Database(tempDir.path);
  });

  tearDown(() async {
    await db?.close();
    if (tempDir.existsSync()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('defaultReceiptTemplate memakai left dan Tlp sesuai storePhone', () {
    final empty = defaultReceiptTemplate(
      receiptData(_receipt(storePhone: '')),
    );
    final filled = defaultReceiptTemplate(
      receiptData(_receipt(storePhone: '081300005000')),
    );

    final emptyHeader = _text(empty, '{{storeName}}');
    final emptyReceiptNo = _text(empty, '{{receiptNo}}');
    expect(emptyHeader.align, ReceiptAlign.left);
    expect(emptyReceiptNo.align, ReceiptAlign.left);
    expect(
      empty.elements.whereType<TextElement>().map((element) => element.content),
      isNot(contains('Tlp {{storePhone}}')),
    );

    final filledHeader = _text(filled, '{{storeName}}');
    final filledReceiptNo = _text(filled, '{{receiptNo}}');
    final filledPhone = _text(filled, 'Tlp {{storePhone}}');
    expect(filledHeader.align, ReceiptAlign.left);
    expect(filledReceiptNo.align, ReceiptAlign.left);
    expect(filledPhone.align, ReceiptAlign.left);
  });

  test('default template menaruh semua baris non-footer di kiri', () {
    for (final phone in <String>['', '081300005000']) {
      final template = defaultReceiptTemplate(
        receiptData(_receipt(storePhone: phone)),
      );
      for (final element in template.elements) {
        if (element is TextElement &&
            element.content == 'Terima kasih dan selamat jalan') {
          expect(element.align, ReceiptAlign.center);
        } else {
          expect(
            element.align,
            ReceiptAlign.left,
            reason: 'baris ${element.content} harus kiri',
          );
        }
      }
    }
  });


  test('sync memperbaiki default center tanpa baris Tlp', () async {
    final repository = ReceiptTemplateRepository(db!);
    final id = await repository.insertTemplate(
      'Default',
      _legacyDefaultTemplate(withTlp: false),
    );
    await repository.setActiveTemplate(id);

    await DatabaseHelper.seedDefaultTemplateIfEmpty(db!);

    final repaired = (await repository.getAllTemplates()).single.template;
    final centered = repaired
        .elements
        .where((element) => element.align == ReceiptAlign.center)
        .toList();
    expect(centered, hasLength(1));
    expect((centered.single as TextElement).content,
        'Terima kasih dan selamat jalan');

    expect(_text(repaired, '{{storeName}}').align, ReceiptAlign.left);
    expect(_text(repaired, '{{storeAddress}}').align, ReceiptAlign.left);
    expect(_text(repaired, '{{receiptNo}}').align, ReceiptAlign.left);
  });

  test('default center tanpa Tlp setelah sync render kiri dan bytes legacy',
      () async {
    final repository = ReceiptTemplateRepository(db!);
    final id = await repository.insertTemplate(
      'Default',
      _legacyDefaultTemplate(withTlp: false),
    );
    await repository.setActiveTemplate(id);

    await DatabaseHelper.seedDefaultTemplateIfEmpty(db!);

    final receipt = _receipt(storeAddress: 'Jl. Contoh', storePhone: '');
    final template = await resolveReceiptTemplate(db!, receipt);
    expect(_text(template, '{{storeName}}').align, ReceiptAlign.left);
    expect(_text(template, '{{receiptNo}}').align, ReceiptAlign.left);
    expect(
      await ReceiptBuilder.build(receipt, template: template),
      await defaultReceiptBytes(receipt),
    );
  });

  test('sync memperbaiki default center di DB', () async {
    final repository = ReceiptTemplateRepository(db!);
    final id = await repository.insertTemplate('Default', _legacyDefaultTemplate());
    await repository.setActiveTemplate(id);

    await DatabaseHelper.seedDefaultTemplateIfEmpty(db!);

    final repaired = (await repository.getAllTemplates()).single.template;
    final centered = repaired
        .elements
        .where((element) => element.align == ReceiptAlign.center)
        .toList();
    expect(centered, hasLength(1));
    expect((centered.single as TextElement).content,
        'Terima kasih dan selamat jalan');

    expect(_text(repaired, '{{storeName}}').align, ReceiptAlign.left);
    expect(_text(repaired, '{{receiptNo}}').align, ReceiptAlign.left);
    expect(_text(repaired, 'Tlp {{storePhone}}').align, ReceiptAlign.left);
  });

  test('sync tidak menimpa template custom', () async {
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

  test('setelah sync, bytes empty/filled identik legacy', () async {
    final repository = ReceiptTemplateRepository(db!);
    final id = await repository.insertTemplate('Default', _legacyDefaultTemplate());
    await repository.setActiveTemplate(id);
    await DatabaseHelper.seedDefaultTemplateIfEmpty(db!);

    final emptyReceipt = _receipt(storePhone: '');
    final emptyTemplate = await resolveReceiptTemplate(db!, emptyReceipt);
    expect(
      await ReceiptBuilder.build(emptyReceipt, template: emptyTemplate),
      await defaultReceiptBytes(emptyReceipt),
    );

    final filledReceipt = _receipt(storePhone: '081300005000');
    final filledTemplate = await resolveReceiptTemplate(db!, filledReceipt);
    expect(
      await ReceiptBuilder.build(filledReceipt, template: filledTemplate),
      await defaultReceiptBytes(filledReceipt),
    );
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

TextElement _text(ReceiptTemplate template, String content) {
  return template.elements.whereType<TextElement>().firstWhere(
    (element) => element.content == content,
  );
}

/// Template default lama dengan header/address/receiptNo (dan opsional Tlp)
/// center.
ReceiptTemplate _legacyDefaultTemplate({bool withTlp = true}) {
  final elements = <ReceiptElement>[
    const TextElement(
          '{{storeName}}',
          align: ReceiptAlign.center,
          bold: true,
        ),
        const TextElement('{{storeAddress}}', align: ReceiptAlign.center),
        if (withTlp)
          const TextElement(
            'Tlp {{storePhone}}',
            align: ReceiptAlign.center,
          ),
        const SpacerElement('1'),
        const TextElement('{{dateTime}}', align: ReceiptAlign.left),
        const TextElement(
          '{{receiptNo}}',
          align: ReceiptAlign.center,
        ),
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
