import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:struk_bensin_eceran/data/database_helper.dart';
import 'package:struk_bensin_eceran/models/receipt.dart';
import 'package:struk_bensin_eceran/models/receipt_item.dart';
import 'package:struk_bensin_eceran/models/user_labels.dart';
import 'package:struk_bensin_eceran/services/database_backup_service.dart';
import 'package:struk_bensin_eceran/services/receipt_writer.dart';

void main() {
  setUpAll(sqfliteFfiInit);

  test('backup v6 memulihkan utang, nama pelanggan, dan nominal', () async {
    final sourceDir = await Directory.systemTemp.createTemp('debt_backup_src_');
    addTearDown(() => sourceDir.delete(recursive: true));
    final docsDir = await Directory.systemTemp.createTemp('debt_docs_');
    addTearDown(() => docsDir.delete(recursive: true));
    final restoreDir = await Directory.systemTemp.createTemp('debt_restore_');
    addTearDown(() => restoreDir.delete(recursive: true));

    final source = await _openV6(sourceDir.path);
    addTearDown(() => source.close());
    await _insertDebt(
      source,
      receiptNo: '000001',
      amount: 100000,
      customerName: 'Budi',
      paymentStatus: 'partial',
      amountPaid: 40000,
      amountDue: 60000,
      createdAt: DateTime(2026, 12, 20, 9, 0),
      itemSubtotal: 100000,
    );
    await _insertDebt(
      source,
      receiptNo: '000002',
      amount: 70000,
      customerName: 'Ani',
      paymentStatus: 'unpaid',
      amountPaid: 0,
      amountDue: 70000,
      createdAt: DateTime(2026, 12, 20, 10, 0),
      itemSubtotal: 70000,
    );

    final zipPath = p.join(sourceDir.path, 'backup.zip');
    await const DatabaseBackupService().writeBackup(
      db: source,
      filePath: zipPath,
      appVersion: '1.0.0',
      buildNumber: '2',
            appDocumentsPath: docsDir.path,
            labels: const UserLabels(),
          );

    final restoreDb = await _openV6(restoreDir.path);
    addTearDown(() => restoreDb.close());
    await const DatabaseBackupService().restoreBackup(
      db: restoreDb,
      zipPath: zipPath,
      appDocumentsPath: docsDir.path,
      applyLabels: (labels) async {},
    );

    final rows = await restoreDb.query('receipts', orderBy: 'id ASC');
    expect(rows, hasLength(2));
    final partial = rows.first;
    expect(partial['receipt_no'], '000001');
    expect(partial['customerName'], 'Budi');
    expect(partial['paymentStatus'], 'partial');
    expect(partial['amountPaid'], 40000);
    expect(partial['amountDue'], 60000);

    final unpaid = rows[1];
    expect(unpaid['receipt_no'], '000002');
    expect(unpaid['customerName'], 'Ani');
    expect(unpaid['paymentStatus'], 'unpaid');
    expect(unpaid['amountPaid'], 0);
    expect(unpaid['amountDue'], 70000);

    final items = await restoreDb.query('receipt_items', orderBy: 'id ASC');
    expect(items, hasLength(2));
  });

  test('backup v7 memuat payments dan restore memulihkan cicilan', () async {
    final sourceDir = await Directory.systemTemp.createTemp('debt_v7_src_');
    addTearDown(() => sourceDir.delete(recursive: true));
    final docsDir = await Directory.systemTemp.createTemp('debt_v7_docs_');
    addTearDown(() => docsDir.delete(recursive: true));
    final restoreDir = await Directory.systemTemp.createTemp('debt_v7_restore_');
    addTearDown(() => restoreDir.delete(recursive: true));

    final source = await _openV7(sourceDir.path);
    addTearDown(() => source.close());
    final receiptId = await _insertDebt(
      source,
      receiptNo: '000001',
      amount: 100000,
      customerName: 'Budi',
      paymentStatus: 'partial',
      amountPaid: 40000,
      amountDue: 60000,
      createdAt: DateTime(2026, 12, 20, 9, 0),
      itemSubtotal: 100000,
    );
    await source.insert('payments', {
      'receipt_id': receiptId,
      'amount': 10000,
      'paid_at': DateTime(2026, 12, 21, 10).millisecondsSinceEpoch,
      'note': 'Cicilan minggu 1',
      'created_at': DateTime(2026, 12, 21, 10).millisecondsSinceEpoch,
    });

    final zipPath = p.join(sourceDir.path, 'backup.zip');
    await const DatabaseBackupService().writeBackup(
      db: source,
      filePath: zipPath,
      appVersion: '1.0.0',
      buildNumber: '2',
      appDocumentsPath: docsDir.path,
      labels: const UserLabels(),
    );

    final restoreDb = await _openV7(restoreDir.path);
    addTearDown(() => restoreDb.close());
    final summary = await const DatabaseBackupService().restoreBackup(
      db: restoreDb,
      zipPath: zipPath,
      appDocumentsPath: docsDir.path,
      applyLabels: (labels) async {},
    );

    expect(summary.payments, 1);
    final payments = await restoreDb.query(
      'payments',
      where: 'receipt_id = ?',
      whereArgs: [receiptId],
    );
    expect(payments, hasLength(1));
    expect(payments.single['amount'], 10000);
    expect(payments.single['note'], 'Cicilan minggu 1');
  });

  test('restore backup schema 5 memakai default pembayaran dan total', () async {
    final sourceDir = await Directory.systemTemp.createTemp('debt_v5_src_');
    addTearDown(() => sourceDir.delete(recursive: true));
    final docsDir = await Directory.systemTemp.createTemp('debt_v5_docs_');
    addTearDown(() => docsDir.delete(recursive: true));
    final restoreDir = await Directory.systemTemp.createTemp('debt_v5_restore_');
    addTearDown(() => restoreDir.delete(recursive: true));

    final restoreDb = await _openV6(restoreDir.path);
    addTearDown(() => restoreDb.close());

    final oldReceipt = _receiptRow(
      receiptNo: '000001',
      amount: 50000,
      customerName: null,
      paymentStatus: 'paid',
      amountPaid: 0,
      amountDue: 0,
    );
    for (final key in const [
      'customerName',
      'paymentStatus',
      'amountPaid',
      'amountDue',
    ]) {
      oldReceipt.remove(key);
    }

    final data = <String, Object?>{
      'receipts': [oldReceipt],
      'receipt_items': [
        {
          'id': 1,
          'receipt_id': 1,
          'product_id': 1,
          'product_name': 'PERTALITE',
          'unit': 'L',
          'quantity': 2,
          'unit_price': 10000,
          'subtotal': 50000,
        },
      ],
      'receipt_templates': <Map<String, dynamic>>[],
      'products': <Map<String, dynamic>>[],
      'preferences': {
        'storeName': 'Toko Test',
        'storeAddress': 'Jl. Test 1',
        'storePhone': '081234567890',
        'printerMac': '',
        'printerName': '',
        'lastReceiptNo': '000001',
      },
    };

    final zip = _zipEntries({
      'manifest.json': utf8.encode(jsonEncode({
        'backupFormat': 1,
        'schemaVersion': 5,
        'createdAt': DateTime.utc(2026, 12, 20).toIso8601String(),
        'counts': {
          'receipts': 1,
          'receipt_items': 1,
          'receipt_templates': 0,
          'products': 0,
        },
        'images': <String>[],
        'missingImages': <String>[],
        'deviceInfo': <String, Object?>{},
      })),
      'data.json': utf8.encode(jsonEncode(data)),
    });

    await const DatabaseBackupService().restoreBytes(
      db: restoreDb,
      zipBytes: zip,
      appDocumentsPath: docsDir.path,
      applyLabels: (labels) async {},
    );

    final row = (await restoreDb.query('receipts')).single;
    expect(row['customerName'], isNull);
    expect(row['paymentStatus'], 'paid');
    expect(row['amountPaid'], 50000);
    expect(row['amountDue'], 0);
    expect(await restoreDb.query('receipt_items'), hasLength(1));
  });
}

Future<Database> _openV6(String directoryPath) async {
  return databaseFactoryFfi.openDatabase(
    p.join(directoryPath, 'test.db'),
    options: OpenDatabaseOptions(
      version: 6,
      onCreate: DatabaseHelper.createSchema,
    ),
  );
}

Future<Database> _openV7(String directoryPath) async {
  return databaseFactoryFfi.openDatabase(
    p.join(directoryPath, 'test.db'),
    options: OpenDatabaseOptions(
      version: 7,
      onCreate: DatabaseHelper.createSchema,
    ),
  );
}

Future<int> _insertDebt(
  Database db, {
  required String receiptNo,
  required int amount,
  required String? customerName,
  required String paymentStatus,
  required int amountPaid,
  required int amountDue,
  required DateTime createdAt,
  required int itemSubtotal,
}) async {
  final receiptId = await insertReceiptWithItems(
    db,
    Receipt(
      receiptNo: receiptNo,
      storeName: 'Toko Test',
      storeAddress: 'Jl. Test 1',
      storePhone: '081234567890',
      createdAt: createdAt,
      pumpNo: '01',
      grade: 'PERTALITE',
      volume: 2,
      unitPrice: 10000,
      amount: amount,
      vehicleNo: 'B 1234 XY',
      customerName: customerName,
      paymentStatus: paymentStatus,
      amountPaid: amountPaid,
      amountDue: amountDue,
    ),
    [
      ReceiptItem(
        receiptId: 0,
        productId: 1,
        productName: 'PERTALITE',
        unit: 'L',
        quantity: 2,
        unitPrice: 10000,
        subtotal: itemSubtotal,
      ),
    ],
  );
  return receiptId;
}

Map<String, Object?> _receiptRow({
  required String receiptNo,
  required int amount,
  String? customerName,
  String paymentStatus = 'paid',
  int amountPaid = 0,
  int amountDue = 0,
}) {
  return {
    'id': 1,
    'receipt_no': receiptNo,
    'store_name': 'Toko Test',
    'store_address': 'Jl. Test 1',
    'store_phone': '081234567890',
    'created_at': DateTime.utc(2026, 12, 20, 9, 0).toIso8601String(),
    'pump_no': '01',
    'grade': 'PERTALITE',
    'volume': 2,
    'unit_price': 10000,
    'amount': amount,
    'vehicle_no': 'B 1234 XY',
    'customerName': customerName,
    'paymentStatus': paymentStatus,
    'amountPaid': amountPaid,
    'amountDue': amountDue,
  };
}

Uint8List _zipEntries(Map<String, Uint8List> entries) {
  final archive = Archive();
  for (final entry in entries.entries) {
    archive.addFile(
      ArchiveFile(entry.key, entry.value.length, entry.value),
    );
  }
  final encoded = ZipEncoder().encode(archive);
  return Uint8List.fromList(encoded!);
}