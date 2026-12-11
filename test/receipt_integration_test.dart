import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:struk_bensin_eceran/data/database_helper.dart';
import 'package:struk_bensin_eceran/models/app_settings.dart';
import 'package:struk_bensin_eceran/models/receipt.dart';
import 'package:struk_bensin_eceran/models/receipt_template.dart';
import 'package:struk_bensin_eceran/services/default_receipt_template.dart';
import 'package:struk_bensin_eceran/services/receipt_builder.dart';
import 'package:struk_bensin_eceran/services/receipt_renderer.dart';
import 'package:struk_bensin_eceran/services/receipt_template_resolver.dart';
import 'package:struk_bensin_eceran/services/template_parser.dart';

import 'database_test_utils.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(sqfliteFfiInit);

  late Directory tempDir;
  late Database db;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('receipt_integration_');
    db = await openV2Database(tempDir.path);
    await DatabaseHelper.seedDefaultTemplateIfEmpty(db);
  });

  tearDown(() async {
    await db.close();
    await tempDir.delete(recursive: true);
  });

  Receipt receiptFixture({required String storePhone}) {
    return Receipt(
      receiptNo: '020123',
      storeName: 'SPBU MINI 47-42100',
      storeAddress: 'Jl. Ahmad Yani km 3\nBalaraja',
      storePhone: storePhone,
      createdAt: DateTime(2026, 12, 10, 9, 30),
      pumpNo: '01',
      grade: 'PERTALITE',
      volume: 1.54,
      unitPrice: 13000,
      amount: 20000,
      vehicleNo: 'B 1234 XY',
    );
  }

  Map<String, String> seedData() {
    const settings = AppSettings();
    return {
      'storeName': settings.storeName,
      'storeAddress': settings.storeAddress,
      'storePhone': settings.storePhone,
    };
  }

  Future<List<int>> renderTemplate(ReceiptTemplate template, Receipt receipt) async {
    final data = receiptData(receipt);
    final ops = const TemplateParser().parse(template, data);
    return await const ReceiptRenderer().render(
      ops,
      paperWidth: template.paperWidth,
    );
  }

  Future<List<int>> runDbPipeline(Receipt receipt) async {
    final template = await resolveReceiptTemplate(db, receipt);
    return ReceiptBuilder.build(receipt, template: template);
  }

  test('3.4 storePhone terisi: bytes alur DB identik default in-memory per-receipt',
      () async {
    final receipt = receiptFixture(storePhone: '081300005000');
    final actual = await runDbPipeline(receipt);
    final expected = await renderTemplate(
      defaultReceiptTemplate(receiptData(receipt)),
      receipt,
    );

    expect(actual, expected);
  });

  test('3.4 storePhone kosong: bytes alur DB identik template default hasil seed '
      '(known limitation Tlp kosong)', () async {
    final receipt = receiptFixture(storePhone: '');
    final actual = await runDbPipeline(receipt);
    final seeded = await renderTemplate(defaultReceiptTemplate(seedData()), receipt);
    final legacyPerReceipt = await renderTemplate(
      defaultReceiptTemplate(receiptData(receipt)),
      receipt,
    );

    // Template default hasil seed memakai AppSettings default, sehingga memuat
    // elemen "Tlp {{storePhone}}" dengan nilai kosong. Ini konsekuensi yang
    // diakui opsi (a) dan harus dibedakan dari jalur lama yang bersifat
    // kondisional.
    expect(actual, seeded);
    expect(actual, isNot(legacyPerReceipt));
  });
}