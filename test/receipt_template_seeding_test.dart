import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:struk_bensin_eceran/data/database_helper.dart';
import 'package:struk_bensin_eceran/models/receipt_template.dart';
import 'package:struk_bensin_eceran/services/receipt_template_repository.dart';

import 'database_test_utils.dart';

void main() {
  setUpAll(sqfliteFfiInit);

  test('menyisipkan default aktif bila tabel kosong', () async {
    final directory = await Directory.systemTemp.createTemp('receipt_seed_');
    addTearDown(() => directory.delete(recursive: true));

    final db = await openV2Database(directory.path);
    addTearDown(() => db.close());

    expect(await countRows(db, 'receipt_templates'), 0);

    await DatabaseHelper.seedDefaultTemplateIfEmpty(db);

    final activeRows = await db.query(
      'receipt_templates',
      where: 'is_active = ?',
      whereArgs: [1],
    );
    expect(activeRows, hasLength(1));
    expect(activeRows.single['name'], 'Default');

    final template = ReceiptTemplate.fromJson(
      jsonDecode(activeRows.single['json'] as String),
    );
    expect(template.paperWidth, 32);
    expect(
      template.elements.any(
        (element) =>
            element is TextElement && element.content == 'Tlp {{storePhone}}',
      ),
      isTrue,
    );
  });

  test('seeding idempoten saat DB dibuka ulang', () async {
    final directory = await Directory.systemTemp.createTemp('receipt_seed_idem_');
    addTearDown(() => directory.delete(recursive: true));

    var db = await openV2Database(directory.path);
    addTearDown(() => db.close());
    await DatabaseHelper.seedDefaultTemplateIfEmpty(db);
    expect(await countRows(db, 'receipt_templates'), 1);
    await db.close();

    db = await openV2Database(directory.path);
    addTearDown(() => db.close());
    await DatabaseHelper.seedDefaultTemplateIfEmpty(db);

    expect(await countRows(db, 'receipt_templates'), 1);
    final activeRows = await db.query(
      'receipt_templates',
      where: 'is_active = ?',
      whereArgs: [1],
    );
    expect(activeRows, hasLength(1));
    expect(activeRows.single['name'], 'Default');
  });

  test('seeding tidak menimpa template yang sudah ada', () async {
    final directory = await Directory.systemTemp.createTemp('receipt_seed_existing_');
    addTearDown(() => directory.delete(recursive: true));

    final db = await openV2Database(directory.path);
    addTearDown(() => db.close());
    final repository = ReceiptTemplateRepository(db);
    final id = await repository.insertTemplate('Custom', _template('{{storeName}}'));
    await repository.setActiveTemplate(id);

    await DatabaseHelper.seedDefaultTemplateIfEmpty(db);

    final rows = await db.query('receipt_templates');
    expect(rows, hasLength(1));
    expect(rows.single['name'], 'Custom');
    expect(rows.single['is_active'], 1);
  });

  test('setelah upgrade v1 dengan receipts, seeding membuat default dan receipts utuh',
      () async {
    final directory = await Directory.systemTemp.createTemp('receipt_seed_data_');
    addTearDown(() => directory.delete(recursive: true));

    final path = p.join(directory.path, 'test.db');
    final v1 = await databaseFactoryFfi.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: createV1Schema,
      ),
    );
    await v1.insert('receipts', {
      'receipt_no': '000001',
      'store_name': 'Toko Lama',
      'store_address': 'Jl. Lama 1',
      'store_phone': '081234567890',
      'created_at': DateTime.utc(2026, 1, 2, 3, 4, 5).toIso8601String(),
      'pump_no': '1',
      'grade': 'Pertalite',
      'volume': 5.5,
      'unit_price': 10000,
      'amount': 55000,
      'vehicle_no': 'B 1234 CD',
    });
    await v1.close();

    final v2 = await openV2Database(directory.path);
    addTearDown(() => v2.close());
    await DatabaseHelper.seedDefaultTemplateIfEmpty(v2);

    expect(await countRows(v2, 'receipt_templates'), 1);
    final activeRows = await v2.query(
      'receipt_templates',
      where: 'is_active = ?',
      whereArgs: [1],
    );
    expect(activeRows, hasLength(1));
    expect(activeRows.single['name'], 'Default');

    final receipts = await v2.query('receipts');
    expect(receipts, hasLength(1));
    expect(receipts.single['receipt_no'], '000001');
    expect(receipts.single['store_name'], 'Toko Lama');
    expect(receipts.single['volume'], 5.5);
    expect(receipts.single['amount'], 55000);
  });
}

ReceiptTemplate _template(String content) {
  return ReceiptTemplate(elements: [TextElement(content)]);
}