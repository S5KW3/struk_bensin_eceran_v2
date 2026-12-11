import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:struk_bensin_eceran/data/database_helper.dart';

import 'database_test_utils.dart';

void main() {
  setUpAll(sqfliteFfiInit);

  test(
    'migrasi v1 -> v2 menambah receipt_templates dan mempertahankan receipts',
    () async {
      final directory = await Directory.systemTemp.createTemp('receipt_migration_');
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

      expect(await tableExists(v2, 'receipt_templates'), isTrue);
      expect(await indexExists(v2, 'idx_receipt_templates_active'), isTrue);
      expect(await countRows(v2, 'receipt_templates'), 0);
      expect(
        await columnNames(v2, 'receipt_templates'),
        ['id', 'name', 'json', 'is_active', 'created_at', 'updated_at'],
      );
      expect(
        await columnNames(v2, 'receipts'),
        [
          'id',
          'receipt_no',
          'store_name',
          'store_address',
          'store_phone',
          'created_at',
          'pump_no',
          'grade',
          'volume',
          'unit_price',
          'amount',
          'vehicle_no',
        ],
      );

      final rows = await v2.query('receipts');
      expect(rows, hasLength(1));
      final row = rows.single;
      expect(row['id'], 1);
      expect(row['receipt_no'], '000001');
      expect(row['store_name'], 'Toko Lama');
      expect(row['store_address'], 'Jl. Lama 1');
      expect(row['store_phone'], '081234567890');
      expect(row['created_at'], DateTime.utc(2026, 1, 2, 3, 4, 5).toIso8601String());
      expect(row['pump_no'], '1');
      expect(row['grade'], 'Pertalite');
      expect(row['volume'], 5.5);
      expect(row['unit_price'], 10000);
      expect(row['amount'], 55000);
      expect(row['vehicle_no'], 'B 1234 CD');
    },
  );

  test('onUpgrade v1 -> v2 idempotent', () async {
    final directory = await Directory.systemTemp.createTemp('receipt_migration_idem_');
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
      'volume': 1,
      'unit_price': 10000,
      'amount': 10000,
      'vehicle_no': '',
    });
    await v1.close();

    final v2 = await openV2Database(directory.path);
    addTearDown(() => v2.close());

    await DatabaseHelper.onUpgrade(v2, 1, 2);

    expect(await countRows(v2, 'receipt_templates'), 0);
    expect(await countRows(v2, 'receipts'), 1);
  });
}