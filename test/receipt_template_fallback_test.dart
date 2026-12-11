import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:struk_bensin_eceran/models/receipt.dart';
import 'package:struk_bensin_eceran/models/receipt_template.dart';
import 'package:struk_bensin_eceran/services/receipt_builder.dart';
import 'package:struk_bensin_eceran/services/receipt_template_resolver.dart';

import 'database_test_utils.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final DebugPrintCallback originalDebugPrint = debugPrint;
  late List<String> debugLogs;
  late Directory tempDir;
  late Database db;

  setUp(() async {
    debugLogs = <String>[];
    debugPrint = (String? message, {int? wrapWidth}) {
      if (message != null) debugLogs.add(message);
    };

    tempDir = await Directory.systemTemp.createTemp('receipt_fallback_');
    db = await openV2Database(tempDir.path);
  });

  tearDown(() async {
    await db.close();
    await tempDir.delete(recursive: true);
    debugPrint = originalDebugPrint;
  });

  Receipt receiptFixture() {
    return Receipt(
      receiptNo: '020123',
      storeName: 'SPBU MINI 47-42100',
      storeAddress: 'Jl. Ahmad Yani km 3\nBalaraja',
      storePhone: '081300005000',
      createdAt: DateTime(2026, 12, 10, 9, 30),
      pumpNo: '01',
      grade: 'PERTALITE',
      volume: 1.54,
      unitPrice: 13000,
      amount: 20000,
      vehicleNo: 'B 1234 XY',
    );
  }

  Future<List<int>> buildWithTemplate(
    Receipt receipt,
    ReceiptTemplate template,
  ) async {
    return ReceiptBuilder.build(receipt, template: template);
  }

  Future<List<int>> buildDefault(Receipt receipt) async {
    return ReceiptBuilder.build(receipt);
  }

  test('3.5 fallback null: bytes default dan debugPrint no active template',
      () async {
    final receipt = receiptFixture();
    final template = await resolveReceiptTemplate(db, receipt);
    final actual = await buildWithTemplate(receipt, template);
    final expected = await buildDefault(receipt);

    expect(actual, expected);
    expect(debugLogs, contains('[receipt] fallback: no active template'));
  });

  test('3.5 fallback exception: bytes default dan debugPrint fallback pesan',
      () async {
    // DB tidak siap di level query: tabel aktif hilang, sehingga
    // getActiveTemplate() melempar exception. Resolver harus menangkap dan
    // kembali ke default in-memory.
    await db.execute('DROP TABLE receipt_templates');

    final receipt = receiptFixture();
    final template = await resolveReceiptTemplate(db, receipt);
    final actual = await buildWithTemplate(receipt, template);
    final expected = await buildDefault(receipt);

    expect(actual, expected);
    expect(
      debugLogs.any((message) => message.startsWith('[receipt] fallback: ')),
      isTrue,
    );
    expect(debugLogs, isNot(contains('[receipt] fallback: no active template')));
  });

  test('3.5 malformed JSON end-to-end: fallback default dan tidak crash',
      () async {
    final now = DateTime.now().millisecondsSinceEpoch;
    await db.insert('receipt_templates', {
      'name': 'Broken',
      'json': '{invalid',
      'is_active': 1,
      'created_at': now,
      'updated_at': now,
    });

    final receipt = receiptFixture();
    final template = await resolveReceiptTemplate(db, receipt);
    final actual = await buildWithTemplate(receipt, template);
    final expected = await buildDefault(receipt);

    expect(actual, expected);
    expect(
      debugLogs.any((message) => message.startsWith('[receipt] fallback: ')),
      isTrue,
    );
    expect(debugLogs, isNot(contains('[receipt] fallback: no active template')));
  });

  test('3.5 DB closed (belum siap): resolver fallback dan tidak crash',
      () async {
    final closedDir = await Directory.systemTemp.createTemp(
      'receipt_fallback_closed_',
    );
    addTearDown(() => closedDir.delete(recursive: true));

    final closedDb = await openV2Database(closedDir.path);
    await closedDb.close();

    final receipt = receiptFixture();
    final template = await resolveReceiptTemplate(closedDb, receipt);
    final actual = await buildWithTemplate(receipt, template);
    final expected = await buildDefault(receipt);

    expect(actual, expected);
    expect(
      debugLogs.any((message) => message.startsWith('[receipt] fallback: ')),
      isTrue,
    );
    expect(debugLogs, isNot(contains('[receipt] fallback: no active template')));
  });
}