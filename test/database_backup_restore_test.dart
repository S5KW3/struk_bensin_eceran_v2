import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:struk_bensin_eceran/data/database_helper.dart';
import 'package:struk_bensin_eceran/models/receipt.dart';
import 'package:struk_bensin_eceran/models/receipt_template.dart';
import 'package:struk_bensin_eceran/models/user_labels.dart';
import 'package:struk_bensin_eceran/services/database_backup_service.dart';
import 'package:struk_bensin_eceran/services/receipt_item_repository.dart';
import 'package:struk_bensin_eceran/services/receipt_template_repository.dart';
import 'package:struk_bensin_eceran/services/receipt_renderer.dart';
import 'package:struk_bensin_eceran/services/template_parser.dart';

const _customLabels = UserLabels(
  pump: 'Pompa Mewah',
  operator: 'Kasir Umum',
  vehicle: 'BPKB ABC 123',
);

Future<void> _ignoreLabels(UserLabels labels) async {}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(sqfliteFfiInit);

  test('backup dan restore memulihkan seluruh data serta logo', () async {
    final db = await _openTestDatabase();
    final backupDocs = await _tempDirectory('backup_docs_');
    await _seedDatabase(db, backupDocs.path);
    final originalLogoBytes =
        await File(p.join(backupDocs.path, 'logo.png')).readAsBytes();
    const service = DatabaseBackupService();
    final zipDir = await _tempDirectory('backup_zip_');
    final zipPath = p.join(zipDir.path, 'backup.zip');
    final written = await service.writeBackup(
      db: db,
      filePath: zipPath,
      appVersion: '1.0.0',
      buildNumber: '2',
            appDocumentsPath: backupDocs.path,
            labels: _customLabels,
          );
    expect(written.path, zipPath);

    final zipBytes = await written.readAsBytes();
    final zipArchive = ZipDecoder().decodeBytes(zipBytes);
    final imageEntry = zipArchive.findFile('images/logo.png');
    expect(imageEntry, isNotNull);
    final imageEntryBytes = imageEntry!.content is Uint8List
        ? imageEntry.content as Uint8List
        : Uint8List.fromList(imageEntry.content as List<int>);
    expect(imageEntryBytes, originalLogoBytes);
    final manifest = _readJson(zipBytes, 'manifest.json');
    final data = _readJson(zipBytes, 'data.json');

    expect(manifest['backupFormat'], 1);
        expect(manifest['schemaVersion'], 7);
        expect(manifest['counts'], {
          'receipts': 2,
          'receipt_items': 3,
          'receipt_templates': 2,
          'products': 3,
          'payments': 0,
        });
    expect((manifest['images'] as List).contains('logo.png'), isTrue);
        expect(manifest['missingImages'] as List, isEmpty);
        expect(data.containsKey('labels'), isFalse);
        expect(_readJson(zipBytes, 'labels.json'), _customLabels.toMap());

        final restoreDocs = await _tempDirectory('restore_docs_');
        final emptyDb = await _openTestDatabase();
        UserLabels? restoredLabels;
        final summary = await service.restoreBackup(
          db: emptyDb,
          zipPath: zipPath,
          appDocumentsPath: restoreDocs.path,
          applyLabels: (labels) async {
            restoredLabels = labels;
          },
        );

        expect(summary.receipts, 2);
        expect(summary.receiptItems, 3);
        expect(summary.receiptTemplates, 2);
        expect(summary.products, 3);
        expect(summary.imagesRestored, 1);
        expect(summary.imagesMissing, 0);
        expect(summary.labelsRestored, isTrue);
        expect(restoredLabels, _customLabels);

    expect(
      await _rows(emptyDb, 'receipts'),
      data['receipts'],
    );
    expect(
      await _rows(emptyDb, 'receipt_items'),
      data['receipt_items'],
    );
    expect(
      await _rows(emptyDb, 'products'),
      data['products'],
    );

    final restoredTemplates = await emptyDb.query(
      'receipt_templates',
      orderBy: 'id ASC',
    );
    expect(restoredTemplates, hasLength(2));
    final restoredLogo = restoredTemplates.singleWhere(
      (row) => row['name'] == 'Dengan Logo',
    );
    final restoredTemplate = ReceiptTemplate.fromJson(
      jsonDecode(restoredLogo['json'] as String) as Map<String, dynamic>,
    );
    final image = restoredTemplate.elements.whereType<ImageElement>().single;
    expect(image.path, p.join(restoreDocs.path, 'logo.png'));
    expect(File(image.path).existsSync(), isTrue);
    expect(await File(image.path).readAsBytes(), originalLogoBytes);
    expect(
      restoredTemplates.where((row) => row['is_active'] == 1).single['id'],
      restoredLogo['id'],
    );

    final items = await ReceiptItemRepository(emptyDb).getItemsByReceiptId(1);
    final ops = const TemplateParser().parse(
      restoredTemplate,
      {'storeName': 'SPBU TEST'},
      items: items,
    );
    final bytes = await const ReceiptRenderer().render(ops);
    expect(bytes, isNotEmpty);

    final settings = <String, String>{
      for (final row in await emptyDb.query('settings'))
        row['key'] as String: row['value'] as String,
    };
    expect(settings['store_name'], 'SPBU TEST');
    expect(settings['store_address'], 'Jl. Test 1');
    expect(settings['store_phone'], '081234567890');
    expect(settings['printer_mac'], 'AA:BB:CC');
    expect(settings['printer_name'], 'Printer');
    expect(settings['last_receipt_no'], '000002');
  });

  test('restore backup v7 ke v8 memuat produk dengan kolom baru default', () async {
    final source = await _openTestDatabase();
    final backupDocs = await _tempDirectory('backup_v7_docs_');
    await _seedDatabase(source, backupDocs.path);

    final zipDir = await _tempDirectory('backup_v7_zip_');
    final zipPath = p.join(zipDir.path, 'backup.zip');
    await const DatabaseBackupService().writeBackup(
      db: source,
      filePath: zipPath,
      appVersion: '1.1.0-beta',
      buildNumber: '4',
      appDocumentsPath: backupDocs.path,
      labels: const UserLabels(),
    );

    final targetDir = await _tempDirectory('restore_v8_db_');
    final target = await databaseFactoryFfi.openDatabase(
      p.join(targetDir.path, 'target.db'),
      options: OpenDatabaseOptions(
        version: 8,
        onCreate: DatabaseHelper.createSchema,
      ),
    );
    addTearDown(() => target.close());

    final restoreDocs = await _tempDirectory('restore_v8_docs_');
    final summary = await const DatabaseBackupService().restoreBackup(
      db: target,
      zipPath: zipPath,
      appDocumentsPath: restoreDocs.path,
      applyLabels: (_) async {},
    );

    expect(summary.products, 3);
    final rows = await target.query('products', orderBy: 'id ASC');
    expect(rows, hasLength(3));
    for (final row in rows) {
      expect(row['category'], isNull);
      expect(row['is_favorite'], 0);
    }
  });

  test('backup v8 restore v8 memulihkan category dan isFavorite', () async {
    final sourceDir = await _tempDirectory('backup_v8_source_');
    final source = await databaseFactoryFfi.openDatabase(
      p.join(sourceDir.path, 'source.db'),
      options: OpenDatabaseOptions(
        version: 8,
        onCreate: DatabaseHelper.createSchema,
      ),
    );
    addTearDown(() => source.close());
    await source.insert('products', {
      'id': 1,
      'name': 'Aditif',
      'price': 5000,
      'unit': 'L',
      'is_active': 1,
      'sort_order': 0,
      'category': 'Aditif',
      'is_favorite': 1,
      'created_at': DateTime.utc(2026, 1, 1).millisecondsSinceEpoch,
      'updated_at': DateTime.utc(2026, 1, 1).millisecondsSinceEpoch,
    });

    final zipDir = await _tempDirectory('backup_v8_zip_');
    final zipPath = p.join(zipDir.path, 'backup.zip');
    await const DatabaseBackupService().writeBackup(
      db: source,
      filePath: zipPath,
      appVersion: '1.2.0-beta',
      buildNumber: '5',
      appDocumentsPath: sourceDir.path,
      labels: const UserLabels(),
    );

    final targetDir = await _tempDirectory('restore_v8_target_');
    final target = await databaseFactoryFfi.openDatabase(
      p.join(targetDir.path, 'target.db'),
      options: OpenDatabaseOptions(
        version: 8,
        onCreate: DatabaseHelper.createSchema,
      ),
    );
    addTearDown(() => target.close());

    final restoreDocs = await _tempDirectory('restore_v8_docs2_');
    final summary = await const DatabaseBackupService().restoreBackup(
      db: target,
      zipPath: zipPath,
      appDocumentsPath: restoreDocs.path,
      applyLabels: (_) async {},
    );

    expect(summary.products, 1);
    final row = (await target.query('products')).single;
    expect(row['category'], 'Aditif');
    expect(row['is_favorite'], 1);
  });

  test('manifest counts dan images sesuai isi backup', () async {
    final db = await _openTestDatabase();
    final docs = await _tempDirectory('manifest_docs_');
    await _seedDatabase(db, docs.path);

    final zipDir = await _tempDirectory('manifest_zip_');
    final zipPath = p.join(zipDir.path, 'backup.zip');
    await const DatabaseBackupService().writeBackup(
      db: db,
      filePath: zipPath,
      appVersion: '1.0.0',
      buildNumber: '2',
            appDocumentsPath: docs.path,
            labels: const UserLabels(),
          );

    final manifest = _readJson(
      await File(zipPath).readAsBytes(),
      'manifest.json',
    );
    final data = _readJson(
      await File(zipPath).readAsBytes(),
      'data.json',
    );

    expect(manifest['counts'], {
      'receipts': (data['receipts'] as List).length,
      'receipt_items': (data['receipt_items'] as List).length,
      'receipt_templates': (data['receipt_templates'] as List).length,
      'products': (data['products'] as List).length,
            'payments': (data['payments'] as List).length,
          });
    expect((manifest['images'] as List), contains('logo.png'));
  });

  test('restore menolak schemaVersion di bawah 3', () async {
      final db = await _openTestDatabase();
      final docs = await _tempDirectory('schema2_docs_');
      final zip = _zipEntries({
        'manifest.json': utf8.encode(jsonEncode({
          'backupFormat': 1,
          'schemaVersion': 2,
        'counts': {
          'receipts': 1,
          'receipt_items': 0,
          'receipt_templates': 0,
          'products': 0,
        },
      })),
      'data.json': utf8.encode(jsonEncode(_minimalData())),
    });

    await expectLater(
      const DatabaseBackupService().restoreBytes(
              db: db,
              zipBytes: zip,
              appDocumentsPath: docs.path,
              applyLabels: _ignoreLabels,
            ),
            throwsFormatException,
    );
    expect(await _rowCount(db, 'receipts'), 0);
  });

  test('restore schema 3 memigrasi item dari field receipt lama', () async {
    final db = await _openTestDatabase();
    final docs = await _tempDirectory('schema3_docs_');
    final data = _minimalData();
    data['receipt_items'] = <Map<String, dynamic>>[];
    final zip = _zipEntries({
      'manifest.json': utf8.encode(jsonEncode({
        'backupFormat': 1,
        'schemaVersion': 3,
        'createdAt': DateTime.utc(2026, 1, 3).toIso8601String(),
        'counts': {
          'receipts': 1,
          'receipt_items': 0,
          'receipt_templates': 0,
          'products': 0,
        },
      })),
      'data.json': utf8.encode(jsonEncode(data)),
    });

    final summary = await const DatabaseBackupService().restoreBytes(
          db: db,
          zipBytes: zip,
          appDocumentsPath: docs.path,
          applyLabels: _ignoreLabels,
        );

    expect(summary.receipts, 1);
    expect(summary.receiptItems, 1);
    final items = await db.query('receipt_items', orderBy: 'id ASC');
    expect(items, hasLength(1));
    expect(items.single['product_name'], 'PERTALITE');
    expect(items.single['quantity'], 2.5);
    expect(items.single['unit_price'], 10000);
    expect(items.single['subtotal'], 25000);
    expect(items.single['unit'], 'L');
  });

  test('restore backup tanpa label memakai label saat ini dan tidak crash',
      () async {
    final db = await _openTestDatabase();
    final docs = await _tempDirectory('old_labels_docs_');
    final zip = _zipEntries({
      'manifest.json': utf8.encode(jsonEncode({
        'backupFormat': 1,
        'schemaVersion': 5,
        'createdAt': DateTime.utc(2026, 1, 3).toIso8601String(),
        'counts': {
          'receipts': 1,
          'receipt_items': 0,
          'receipt_templates': 0,
          'products': 0,
        },
      })),
      'data.json': utf8.encode(jsonEncode(_minimalData())),
    });

    var applied = false;
    UserLabels? restoredLabels;
    final summary = await const DatabaseBackupService().restoreBytes(
      db: db,
      zipBytes: zip,
      appDocumentsPath: docs.path,
      applyLabels: (labels) async {
        applied = true;
        restoredLabels = labels;
      },
    );

    expect(applied, isFalse);
        expect(restoredLabels, isNull);
        expect(summary.labelsRestored, isFalse);
        expect(summary.receipts, 1);
        expect(await _rowCount(db, 'receipts'), 1);
      });

      test('restore backup lama dengan label di data.json tetap memulihkan label',
      () async {
    final db = await _openTestDatabase();
    final docs = await _tempDirectory('legacy_labels_docs_');
    final data = _minimalData();
    data['labels'] = _customLabels.toMap();
    final zip = _zipEntries({
      'manifest.json': utf8.encode(jsonEncode({
        'backupFormat': 1,
        'schemaVersion': 5,
        'createdAt': DateTime.utc(2026, 1, 3).toIso8601String(),
        'counts': {
          'receipts': data['receipts'].length,
          'receipt_items': 0,
          'receipt_templates': 0,
          'products': 0,
        },
      })),
      'data.json': utf8.encode(jsonEncode(data)),
    });

    var applied = false;
    UserLabels? restoredLabels;
    final summary = await const DatabaseBackupService().restoreBytes(
      db: db,
      zipBytes: zip,
      appDocumentsPath: docs.path,
      applyLabels: (labels) async {
        applied = true;
        restoredLabels = labels;
      },
    );

    expect(applied, isTrue);
    expect(restoredLabels, _customLabels);
    expect(summary.labelsRestored, isTrue);
    expect(summary.receipts, 1);
    expect(await _rowCount(db, 'receipts'), 1);
  });

  test('labels.json rusak tidak menghalangi restore dan label perangkat tetap',
          () async {
        final db = await _openTestDatabase();
        final docs = await _tempDirectory('bad_labels_docs_');
        final data = _minimalData();
        data['labels'] = _customLabels.toMap();
        final zip = _zipEntries({
          'manifest.json': utf8.encode(jsonEncode({
            'backupFormat': 1,
            'schemaVersion': 5,
            'createdAt': DateTime.utc(2026, 1, 3).toIso8601String(),
            'counts': {
              'receipts': data['receipts'].length,
              'receipt_items': 0,
              'receipt_templates': 0,
              'products': 0,
            },
          })),
          'data.json': utf8.encode(jsonEncode(data)),
          'labels.json': utf8.encode('{invalid'),
        });

        var applied = false;
        UserLabels? restoredLabels;
        final summary = await const DatabaseBackupService().restoreBytes(
          db: db,
          zipBytes: zip,
          appDocumentsPath: docs.path,
          applyLabels: (labels) async {
            applied = true;
            restoredLabels = labels;
          },
        );

        expect(applied, isFalse);
        expect(restoredLabels, isNull);
        expect(summary.labelsRestored, isFalse);
        expect(summary.receipts, 1);
        expect(await _rowCount(db, 'receipts'), 1);
      });

  test('backup dan restore memulihkan storeLogoPath beserta file logo', () async {
      final db = await _openTestDatabase();
      final docs = await _tempDirectory('backup_logo_docs_');
      await _seedDatabase(db, docs.path);

      final zipDir = await _tempDirectory('backup_logo_zip_');
      final zipPath = p.join(zipDir.path, 'logo.zip');
      const service = DatabaseBackupService();
      await service.writeBackup(
        db: db,
        filePath: zipPath,
        appVersion: '1.0.0',
        buildNumber: '2',
        appDocumentsPath: docs.path,
        labels: _customLabels,
        storeLogoPath: p.join(docs.path, 'logo.png'),
      );

      final restoreDb = await _openTestDatabase();
      final restoreDocs = await _tempDirectory('restore_logo_docs_');
      String? restoredPath;
      final summary = await service.restoreBackup(
        db: restoreDb,
        zipPath: zipPath,
        appDocumentsPath: restoreDocs.path,
        applyLabels: (_) async {},
                applyStoreLogoPath: (path) async {
                  restoredPath = path;
                },
              );

              expect(restoredPath, p.join(restoreDocs.path, 'logo.png'));
      expect(await File(restoredPath!).exists(), isTrue);
      expect(summary.imagesRestored, greaterThanOrEqualTo(1));
      expect(summary.receipts, 2);
    });

    test('restore backup lama tanpa storeLogoPath tidak crash dan path null', () async {
      final db = await _openTestDatabase();
      final docs = await _tempDirectory('backup_old_docs_');
      await _seedDatabase(db, docs.path);

      final zipDir = await _tempDirectory('backup_old_zip_');
      final zipPath = p.join(zipDir.path, 'old.zip');
      const service = DatabaseBackupService();
      await service.writeBackup(
        db: db,
        filePath: zipPath,
        appVersion: '1.0.0',
        buildNumber: '1',
        appDocumentsPath: docs.path,
        labels: _customLabels,
      );

      final restoreDb = await _openTestDatabase();
      final restoreDocs = await _tempDirectory('restore_old_docs_');
      String? restoredPath = 'tidak dipakai';
      final summary = await service.restoreBackup(
        db: restoreDb,
        zipPath: zipPath,
        appDocumentsPath: restoreDocs.path,
        applyLabels: (_) async {},
                applyStoreLogoPath: (path) async {
                  restoredPath = path;
                },
              );

              expect(restoredPath, isNull);
      expect(summary.receipts, 2);
    });

    test('restore menolak ZIP rusak, manifest hilang, dan data tidak valid',
        () async {
    final db = await _openTestDatabase();
    final docs = await _tempDirectory('errors_docs_');
    const service = DatabaseBackupService();

    await expectLater(
      service.restoreBytes(
        db: db,
        zipBytes: Uint8List.fromList(utf8.encode('bukan zip')),
                appDocumentsPath: docs.path,
                applyLabels: _ignoreLabels,
      ),
      throwsFormatException,
    );

    final noManifest = _zipEntries({
      'data.json': utf8.encode(jsonEncode(_minimalData())),
    });
    await expectLater(
      service.restoreBytes(
        db: db,
        zipBytes: noManifest,
                appDocumentsPath: docs.path,
                applyLabels: _ignoreLabels,
      ),
      throwsFormatException,
    );

    final invalidData = _zipEntries({
      'manifest.json': utf8.encode(jsonEncode({
        'backupFormat': 1,
        'schemaVersion': 4,
        'createdAt': DateTime.utc(2026, 1, 3).toIso8601String(),
        'counts': {
          'receipts': 0,
          'receipt_items': 0,
          'receipt_templates': 0,
          'products': 0,
        },
      })),
      'data.json': utf8.encode('bukan json'),
    });
    await expectLater(
      service.restoreBytes(
        db: db,
        zipBytes: invalidData,
                appDocumentsPath: docs.path,
                applyLabels: _ignoreLabels,
      ),
      throwsFormatException,
    );
  });
}

Future<Database> _openTestDatabase() async {
  final directory = await Directory.systemTemp.createTemp('backup_restore_test_');
  addTearDown(() => directory.delete(recursive: true));
  final db = await databaseFactoryFfi.openDatabase(
    p.join(directory.path, 'test.db'),
    options: OpenDatabaseOptions(
        version: 7,
        onCreate: DatabaseHelper.createSchema,
      ),
        );
        addTearDown(() => db.close());
        return db;
      }

      Future<Directory> _tempDirectory(String prefix) async {
  final directory = await Directory.systemTemp.createTemp(prefix);
  addTearDown(() => directory.delete(recursive: true));
  return directory;
}

Future<void> _seedDatabase(Database db, String documentsPath) async {
  final logo = File(p.join(documentsPath, 'logo.png'));
  await logo.writeAsBytes(
    img.encodePng(img.Image(width: 800, height: 200)),
  );

  final receipt1 = Receipt(
    id: 1,
    receiptNo: '000001',
    storeName: 'SPBU TEST',
    storeAddress: 'Jl. Test 1',
    storePhone: '081234567890',
    createdAt: DateTime(2026, 1, 1, 9, 0),
    pumpNo: '01',
    grade: 'PERTALITE',
    volume: 2.5,
    unitPrice: 10000,
    amount: 25000,
    vehicleNo: 'B 123 XY',
  );
  final receipt2 = Receipt(
    id: 2,
    receiptNo: '000002',
    storeName: 'SPBU TEST',
    storeAddress: 'Jl. Test 1',
    storePhone: '081234567890',
    createdAt: DateTime(2026, 1, 2, 10, 30),
    pumpNo: '02',
    grade: 'PERTAMAX',
    volume: 2,
    unitPrice: 17500,
    amount: 35000,
    vehicleNo: 'B 456 UV',
  );

  await db.insert('receipts', _receiptRow(receipt1));
  await db.insert('receipts', _receiptRow(receipt2));
  await db.insert('receipt_items', _item(1, 1, 1, 'PERTALITE', 'L', 2, 10000, 20000));
  await db.insert('receipt_items', _item(2, 1, 1, 'PERTALITE', 'L', 0.5, 10000, 5000));
  await db.insert('receipt_items', _item(3, 2, 2, 'PERTAMAX', 'L', 2, 17500, 35000));

  await db.insert('products', _product(1, 'PERTALITE', 10000, 'L', true, 0));
  await db.insert('products', _product(2, 'PERTAMAX', 17500, 'L', true, 1));
  await db.insert('products', _product(3, 'MINYAK TANAH', 12500, 'kg', false, 2));

  final templates = ReceiptTemplateRepository(db);
  final logoTemplate = await templates.insertTemplate(
    'Dengan Logo',
    ReceiptTemplate(
      elements: [
        const TextElement('SPBU TEST'),
        ImageElement(logo.path, width: 200),
        const TextElement('Total: {{total|currency}}'),
      ],
    ),
  );
  await templates.insertTemplate(
    'Template Lain',
    const ReceiptTemplate(elements: [TextElement('Lain')]),
  );
  await templates.setActiveTemplate(logoTemplate);

  await db.insert('settings', {'key': 'store_name', 'value': 'SPBU TEST'});
  await db.insert('settings', {'key': 'store_address', 'value': 'Jl. Test 1'});
  await db.insert('settings', {'key': 'store_phone', 'value': '081234567890'});
  await db.insert('settings', {'key': 'printer_mac', 'value': 'AA:BB:CC'});
  await db.insert('settings', {'key': 'printer_name', 'value': 'Printer'});
  await db.insert('settings', {'key': 'last_receipt_no', 'value': '000002'});
}

Map<String, Object?> _receiptRow(Receipt receipt) =>
    {...receipt.toMap(), 'id': receipt.id, 'operator': null};

Map<String, Object?> _item(
  int id,
  int receiptId,
  int? productId,
  String productName,
  String unit,
  double quantity,
  int unitPrice,
  int subtotal,
) =>
    {
      'id': id,
      'receipt_id': receiptId,
      'product_id': productId,
      'product_name': productName,
      'unit': unit,
      'quantity': quantity,
      'unit_price': unitPrice,
      'subtotal': subtotal,
    };

Map<String, Object?> _product(
  int id,
  String name,
  int price,
  String unit,
  bool isActive,
  int sortOrder,
) =>
    {
      'id': id,
      'name': name,
      'price': price,
      'unit': unit,
      'is_active': isActive ? 1 : 0,
      'sort_order': sortOrder,
      'created_at': DateTime.utc(2026, 1, 1).millisecondsSinceEpoch,
      'updated_at': DateTime.utc(2026, 1, 1).millisecondsSinceEpoch,
    };

Map<String, dynamic> _minimalData() => {
      'receipts': [
        _receiptRow(
          Receipt(
            id: 1,
            receiptNo: '000001',
            storeName: 'SPBU TEST',
            storeAddress: 'Jl. Test 1',
            storePhone: '081234567890',
            createdAt: DateTime(2026, 1, 1, 9, 0),
            pumpNo: '01',
            grade: 'PERTALITE',
            volume: 2.5,
            unitPrice: 10000,
            amount: 25000,
            vehicleNo: '',
          ),
        ),
      ],
      'receipt_items': <Map<String, dynamic>>[],
      'receipt_templates': <Map<String, dynamic>>[],
      'products': <Map<String, dynamic>>[],
      'preferences': {
        'storeName': 'SPBU TEST',
        'storeAddress': 'Jl. Test 1',
        'storePhone': '081234567890',
        'printerMac': '',
        'printerName': '',
        'lastReceiptNo': '000001',
      },
    };

Future<List<Map<String, Object?>>> _rows(Database db, String table) async {
  final rows = await db.query(table, orderBy: 'id ASC');
  return rows.cast<Map<String, Object?>>();
}

Future<int> _rowCount(Database db, String table) async {
  final rows = await db.rawQuery('SELECT COUNT(*) AS count FROM $table');
  return rows.first['count'] as int;
}

Map<String, dynamic> _readJson(Uint8List zipBytes, String name) {
  final archive = ZipDecoder().decodeBytes(zipBytes);
  final file = archive.findFile(name);
  if (file == null) throw StateError('Entry tidak ditemukan: $name');
  final content = file.content;
  final bytes = content is Uint8List
      ? content
      : Uint8List.fromList(content as List<int>);
  return jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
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