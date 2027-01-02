import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/app_settings.dart';
import '../models/payment.dart';
import '../models/product.dart';
import '../models/receipt.dart';
import '../models/receipt_item.dart';
import '../models/receipt_template.dart';
import '../models/user_labels.dart';
import 'receipt_template_repository.dart';

const int _backupFormat = 1;
const int _minSchemaVersion = 3;
const int _maxSchemaVersion = 8;

class BackupCounts {
  const BackupCounts({
    required this.receipts,
    required this.receiptItems,
    required this.receiptTemplates,
    required this.products,
    this.payments = 0,
  });

  final int receipts;
  final int receiptItems;
  final int receiptTemplates;
  final int products;
  final int payments;

  Map<String, Object?> toJson() => {
        'receipts': receipts,
        'receipt_items': receiptItems,
        'receipt_templates': receiptTemplates,
        'products': products,
        'payments': payments,
      };

  factory BackupCounts.fromJson(Map<String, Object?> json) {
    return BackupCounts(
      receipts: _count(json['receipts'], 'counts.receipts'),
      receiptItems: _count(json['receipt_items'], 'counts.receipt_items'),
      receiptTemplates: _count(
        json['receipt_templates'],
        'counts.receipt_templates',
      ),
      products: _count(json['products'], 'counts.products'),
            payments: _count(json['payments'] ?? 0, 'counts.payments'),
    );
  }
}

class BackupManifest {
  const BackupManifest({
    required this.backupFormat,
    required this.appVersion,
    required this.buildNumber,
    required this.schemaVersion,
    required this.createdAt,
    required this.counts,
    required this.images,
    required this.missingImages,
    required this.deviceInfo,
  });

  final int backupFormat;
  final String appVersion;
  final String buildNumber;
  final int schemaVersion;
  final DateTime createdAt;
  final BackupCounts counts;
  final List<String> images;
  final List<String> missingImages;
  final Map<String, Object?> deviceInfo;

  Map<String, Object?> toJson() => {
        'backupFormat': backupFormat,
        'appVersion': appVersion,
        'buildNumber': buildNumber,
        'schemaVersion': schemaVersion,
        'createdAt': createdAt.toIso8601String(),
        'counts': counts.toJson(),
        'images': images,
        'missingImages': missingImages,
        'deviceInfo': deviceInfo,
      };

  factory BackupManifest.fromJson(Map<String, Object?> json) {
    if (json['backupFormat'] != _backupFormat) {
      throw const FormatException('Format backup tidak dikenali.');
    }
    final schemaVersion = json['schemaVersion'];
    if (schemaVersion is! int) {
      throw const FormatException(
        'manifest.json harus memuat schemaVersion sebagai angka.',
      );
    }
    if (schemaVersion < _minSchemaVersion || schemaVersion > _maxSchemaVersion) {
      throw FormatException(
        'Backup dibuat dengan schemaVersion $schemaVersion; aplikasi ini '
                'hanya mendukung 3 sampai 8. Perbarui aplikasi terlebih dahulu.',
      );
    }

    final countsJson = json['counts'];
    if (countsJson is! Map) {
      throw const FormatException('manifest.json harus memuat counts.');
    }

    final images = _stringList(json['images'], 'images', required: false);
    final missingImages =
        _stringList(json['missingImages'], 'missingImages', required: false);
    final deviceInfo = json['deviceInfo'];
    if (deviceInfo != null && deviceInfo is! Map) {
      throw const FormatException('deviceInfo pada manifest harus object.');
    }

    final createdAtRaw = json['createdAt']?.toString();
    if (createdAtRaw == null) {
      throw const FormatException('manifest.json harus memuat createdAt.');
    }
    final createdAt = DateTime.tryParse(createdAtRaw);
    if (createdAt == null) {
      throw const FormatException('createdAt pada manifest tidak valid.');
    }

    return BackupManifest(
      backupFormat: _backupFormat,
      appVersion: json['appVersion']?.toString() ?? '',
      buildNumber: json['buildNumber']?.toString() ?? '',
      schemaVersion: schemaVersion,
      createdAt: createdAt,
      counts: BackupCounts.fromJson(Map<String, Object?>.from(countsJson)),
      images: images,
      missingImages: missingImages,
      deviceInfo: deviceInfo is Map
          ? Map<String, Object?>.from(deviceInfo)
          : <String, Object?>{},
    );
  }
}

class BackupRestoreSummary {
  const BackupRestoreSummary({
    required this.receipts,
    required this.receiptItems,
    required this.receiptTemplates,
    required this.products,
    required this.imagesRestored,
    required this.imagesMissing,
    this.missingImages = const <String>[],
    this.labelsRestored = false,
    this.payments = 0,
  });

  final int receipts;
  final int receiptItems;
  final int receiptTemplates;
  final int products;
  final int payments;
  final int imagesRestored;
  final int imagesMissing;
  final List<String> missingImages;
  final bool labelsRestored;

  String get summaryText =>
      'Restore selesai.\n'
      '$receipts receipt\n'
      '$receiptItems item\n'
      '$receiptTemplates template\n'
      '$products produk\n'
      '$payments payment\n'
      '$imagesRestored gambar terpulihkan';

  String get detailedSummaryText => [
        'Restore selesai.',
        '$receipts receipt',
        '$receiptItems item',
        '$receiptTemplates template',
        '$products produk',
        '$payments payment',
        '$imagesRestored gambar terpulihkan',
        if (labelsRestored) 'Label struk dipulihkan',
        if (imagesMissing > 0) '$imagesMissing gambar tidak ditemukan',
      ].join('\n');
}

class DatabaseBackupService {
  const DatabaseBackupService();

  Future<File> writeBackup({
        required Database db,
        required String filePath,
        required String appVersion,
        required String buildNumber,
        required String appDocumentsPath,
        required UserLabels labels,
        String? storeLogoPath,
      }) async {
        final bytes = await buildBackupBytes(
          db: db,
          appVersion: appVersion,
          buildNumber: buildNumber,
          appDocumentsPath: appDocumentsPath,
          labels: labels,
          storeLogoPath: storeLogoPath,
        );
      final file = File(filePath);
      await file.writeAsBytes(bytes, flush: true);
      return file;
    }

    Future<Uint8List> buildBackupBytes({
          required Database db,
          required String appVersion,
          required String buildNumber,
          required String appDocumentsPath,
          required UserLabels labels,
          String? storeLogoPath,
        }) async {
    final receipts = await _readReceipts(db);
    final items = await _readReceiptItems(db);
    final templates = await ReceiptTemplateRepository(db).getAllTemplates();
    final products = await _readProducts(db);
        final payments = await _readPayments(db);
        final settingsRows = await db.query('settings');
    final settingsValues = <String, String>{
      for (final row in settingsRows) row['key'] as String: row['value'] as String,
    };
    final settings = AppSettings.fromMap(settingsValues);
    final lastReceiptNo = settingsValues['last_receipt_no'] ?? '000000';

    final imageBackups = <_ImageBackup>[];
    final missingImages = <String>{};

    for (final record in templates) {
      for (final element in record.template.elements) {
        if (element is! ImageElement) continue;
        final oldPath = element.path;
        final filename = _basename(oldPath);
        if (filename.isEmpty) {
          missingImages.add(oldPath);
          continue;
        }

        final candidates = <File>[
          File(oldPath),
          File(p.join(appDocumentsPath, filename)),
        ];
        File? source;
        for (final candidate in candidates) {
          if (await candidate.exists()) {
            source = candidate;
            break;
          }
        }
        if (source == null) {
          missingImages.add(oldPath);
          continue;
        }

        final existing = imageBackups.where(
          (image) => image.filename == filename,
        );
        if (existing.isNotEmpty) continue;
        imageBackups.add(_ImageBackup(filename, source));
              }
            }

            if (storeLogoPath != null && storeLogoPath.trim().isNotEmpty) {
      final logoFilename = _basename(storeLogoPath);
      final logoSource = _imageSource(
        storeLogoPath,
        appDocumentsPath,
        logoFilename,
      );
      if (logoSource == null) {
        missingImages.add(storeLogoPath);
      } else if (imageBackups
          .map((image) => image.filename)
          .contains(logoFilename) == false) {
        imageBackups.add(_ImageBackup(logoFilename, logoSource));
      }
    }

    final data = <String, Object?>{
          'receipts': [
            for (final receipt in receipts) {...receipt.toMap(), 'id': receipt.id},
          ],
          'receipt_items': items.map((item) => item.toMap()).toList(),
          'receipt_templates': [
            for (final record in templates)
              {
                'id': record.id,
                'name': record.name,
                'json': record.template.toJson(),
                'is_active': record.isActive ? 1 : 0,
                'created_at': record.createdAt.millisecondsSinceEpoch,
                'updated_at': record.updatedAt.millisecondsSinceEpoch,
              },
          ],
          'products': products.map((product) => product.toMap()).toList(),
                    'payments': payments.map((payment) => payment.toMap()).toList(),
                    'preferences': {
                      'storeName': settings.storeName,
                      'storeAddress': settings.storeAddress,
                      'storePhone': settings.storePhone,
                      'printerMac': settings.printerMac,
                      'printerName': settings.printerName,
                      'lastReceiptNo': lastReceiptNo,
                      if (storeLogoPath != null) 'storeLogoPath': storeLogoPath,
                    },
                  };

    final versionRows = await db.rawQuery('PRAGMA user_version');
    final schemaVersion =
        (versionRows.first['user_version'] as int?) ?? 7;
    final manifest = BackupManifest(
      backupFormat: _backupFormat,
      appVersion: appVersion,
      buildNumber: buildNumber,
      schemaVersion: schemaVersion,
            createdAt: DateTime.now(),
            counts: BackupCounts(
              receipts: receipts.length,
              receiptItems: items.length,
              receiptTemplates: templates.length,
              products: products.length,
              payments: payments.length,
            ),
      images: imageBackups.map((image) => image.filename).toList()
        ..sort(),
      missingImages: missingImages.toList()..sort(),
      deviceInfo: {
        'platform': Platform.operatingSystem,
        'osVersion': Platform.operatingSystemVersion,
        'appVersion': appVersion,
        'buildNumber': buildNumber,
      },
    );

    final archive = Archive()
          ..addFile(_archiveFile('manifest.json', manifest))
          ..addFile(_archiveFile('data.json', data))
          ..addFile(_archiveFile('labels.json', labels.toMap()));

    for (final image in imageBackups) {
      archive.addFile(
        _archiveFileBytes(
          'images/${image.filename}',
          await image.file.readAsBytes(),
        ),
      );
    }

    final encoded = ZipEncoder().encode(archive);
    return Uint8List.fromList(encoded!);
  }

  Future<BackupRestoreSummary> restoreBackup({
        required Database db,
        required String zipPath,
        required String appDocumentsPath,
        required Future<void> Function(UserLabels labels) applyLabels,
        Future<void> Function(String? path)? applyStoreLogoPath,
      }) async {
        final bytes = await File(zipPath).readAsBytes();
        return restoreBytes(
          db: db,
          zipBytes: bytes,
          appDocumentsPath: appDocumentsPath,
          applyLabels: applyLabels,
          applyStoreLogoPath: applyStoreLogoPath,
        );
      }

      Future<BackupRestoreSummary> restoreBytes({
        required Database db,
        required Uint8List zipBytes,
        required String appDocumentsPath,
        required Future<void> Function(UserLabels labels) applyLabels,
        Future<void> Function(String? path)? applyStoreLogoPath,
      }) async {
    final Archive archive;
    try {
      archive = ZipDecoder().decodeBytes(zipBytes);
    } catch (_) {
      throw const FormatException('ZIP tidak valid atau rusak.');
    }

    final manifestEntry = archive.findFile('manifest.json');
        final dataEntry = archive.findFile('data.json');
        final labelsEntry = archive.findFile('labels.json');
        if (manifestEntry == null || dataEntry == null) {
          throw const FormatException(
            'ZIP tidak lengkap: manifest.json atau data.json tidak ditemukan.',
          );
        }

        final manifest = BackupManifest.fromJson(
              _decodeObject(_fileBytes(manifestEntry), 'manifest.json'),
            );
        final data = _parseData(_fileBytes(dataEntry), manifest);
        if (manifest.schemaVersion >= 7) {
          await _ensurePaymentsTable(db);
        }

        UserLabels? labelsToApply;
        var labelsRestored = false;
        if (labelsEntry != null) {
          labelsToApply = _labelsFromZip(_fileBytes(labelsEntry));
          labelsRestored = labelsToApply != null;
        } else if (data.labels != null) {
          // Format lama: label tersimpan di data.json (sebelum labels.json).
          labelsToApply = data.labels;
          labelsRestored = true;
        }

    final restoredImages = <String>[];
    final missingImages = <String>{...manifest.missingImages};
    for (final entry in archive) {
      if (!entry.isFile || !entry.name.startsWith('images/')) continue;
      final relative = entry.name.substring('images/'.length);
      if (relative.isEmpty ||
          relative.contains('/') ||
          relative.contains('\\')) {
        continue;
      }
      final filename = p.basename(relative);
      if (filename.isEmpty || filename == '.' || filename == '..') continue;
      try {
        final target = File(p.join(appDocumentsPath, filename));
        await target.parent.create(recursive: true);
        await target.writeAsBytes(_fileBytes(entry), flush: true);
        restoredImages.add(filename);
      } catch (_) {
        missingImages.add(filename);
      }
    }

    final replacements = <String, String>{
      for (final filename in restoredImages)
        filename: p.join(appDocumentsPath, filename),
    };
    for (final template in data.templates) {
      _replaceImagePaths(template.json, replacements);
    }

    final receiptRows = [
      for (final receipt in data.receipts)
        {...receipt.toMap(), 'id': receipt.id},
    ];
    final itemRows = data.receiptItems.map((item) => item.toMap()).toList();
    final productRows = data.products.map((product) => product.toMap()).toList();
    final paymentRows = data.payments.map((payment) => payment.toMap()).toList();
    final templateRows = [
      for (final template in data.templates)
        {
          'id': template.id,
          'name': template.name,
          'json': jsonEncode(template.json),
          'is_active': template.isActive ? 1 : 0,
          'created_at': template.createdAt,
          'updated_at': template.updatedAt,
        },
    ];

    final hasPayments = manifest.schemaVersion >= 7;

        await db.transaction((txn) async {
          await txn.delete('receipt_items');
          await txn.delete('receipts');
          await txn.delete('receipt_templates');
          await txn.delete('products');
          if (hasPayments) {
            await txn.delete('payments');
          }
          await txn.delete('settings');

          for (final row in receiptRows) {
            await txn.insert('receipts', row);
          }
          for (final row in productRows) {
            await txn.insert('products', row);
          }
          if (hasPayments) {
            for (final row in paymentRows) {
              await txn.insert('payments', row);
            }
          }
          for (final row in templateRows) {
            await txn.insert('receipt_templates', row);
          }
          for (final row in itemRows) {
            await txn.insert('receipt_items', row);
          }

          await _resetSequences(txn);

      final settings = _settingsFromPreferences(data.preferences);
      final settingsMap = settings.toMap()
        ..['last_receipt_no'] =
            _prefString(data.preferences, 'lastReceiptNo', 'last_receipt_no');
      for (final entry in settingsMap.entries) {
        await txn.insert('settings', {
          'key': entry.key,
          'value': entry.value,
        });
      }
    });
            if (labelsToApply != null) {
                      await applyLabels(labelsToApply);
                    }

                    final storedLogoPath = data.preferences['storeLogoPath']?.toString();
                    final restoredLogoPath = storedLogoPath == null
                        ? null
                        : restoredImages.contains(_basename(storedLogoPath))
                            ? p.join(appDocumentsPath, _basename(storedLogoPath))
                            : null;
                    if (applyStoreLogoPath != null) {
                      await applyStoreLogoPath(restoredLogoPath);
                    }

                    final missing = missingImages
                      ..removeWhere((filename) => restoredImages.contains(filename));
                    final uniqueMissing = missing.toList()..sort();

                    return BackupRestoreSummary(
                      receipts: data.receipts.length,
                      receiptItems: data.receiptItems.length,
                      receiptTemplates: data.templates.length,
                      products: data.products.length,
                      payments: data.payments.length,
                      imagesRestored: restoredImages.length,
                      imagesMissing: uniqueMissing.length,
                      missingImages: uniqueMissing,
                      labelsRestored: labelsRestored,
                    );
      }
    }

class _ImageBackup {
  _ImageBackup(this.filename, this.file);

  final String filename;
  final File file;
}

class _ParsedBackup {
  _ParsedBackup({
    required this.receipts,
    required this.receiptItems,
    required this.templates,
    required this.products,
    required this.payments,
        required this.preferences,
    this.labels,
      });

      final List<Receipt> receipts;
      final List<ReceiptItem> receiptItems;
      final List<_ParsedTemplate> templates;
      final List<Product> products;
      final List<Payment> payments;
      final Map<String, Object?> preferences;
  final UserLabels? labels;
}

class _ParsedTemplate {
  _ParsedTemplate({
    required this.id,
    required this.name,
    required this.json,
    required this.isActive,
    required this.createdAt,
    required this.updatedAt,
  });

  final int id;
  final String name;
  final Map<String, dynamic> json;
  final bool isActive;
  final int createdAt;
  final int updatedAt;
}

_ParsedBackup _parseData(Uint8List bytes, BackupManifest manifest) {
  final decoded = jsonDecode(utf8.decode(bytes));
  if (decoded is! Map) {
    throw const FormatException('data.json harus berupa object JSON.');
  }

  final receiptsRaw = _stringListMap(
    decoded['receipts'],
    'receipts',
    required: true,
  );
  final itemsRaw = _stringListMap(
    decoded['receipt_items'],
    'receipt_items',
    required: false,
  );
  final templatesRaw = _stringListMap(
    decoded['receipt_templates'],
    'receipt_templates',
    required: true,
  );
  final productsRaw = _stringListMap(
      decoded['products'],
      'products',
      required: true,
    );
    final paymentsRaw = _stringListMap(
      decoded['payments'],
      'payments',
      required: false,
    );
    final preferences = decoded['preferences'];
    if (preferences is! Map) {
      throw const FormatException('data.json harus memuat preferensi.');
    }
    final labels = _labelsFromData(decoded['labels']);

  if (manifest.counts.receipts != receiptsRaw.length ||
      manifest.counts.receiptItems != itemsRaw.length ||
      manifest.counts.receiptTemplates != templatesRaw.length ||
      manifest.counts.products != productsRaw.length) {
    throw const FormatException(
      'Jumlah data pada manifest tidak sesuai dengan data.json.',
    );
  }

  final receipts = <Receipt>[
    for (var index = 0; index < receiptsRaw.length; index++)
      _parseReceipt(receiptsRaw[index], index),
  ];
  final items = <ReceiptItem>[
    for (var index = 0; index < itemsRaw.length; index++)
      _parseReceiptItem(itemsRaw[index], index),
  ];
  final products = <Product>[
      for (var index = 0; index < productsRaw.length; index++)
        _parseProduct(productsRaw[index], index),
    ];
    final payments = <Payment>[
      for (var index = 0; index < paymentsRaw.length; index++)
        _parsePayment(paymentsRaw[index], index),
    ];
  final templates = <_ParsedTemplate>[
    for (var index = 0; index < templatesRaw.length; index++)
      _parseTemplate(templatesRaw[index], index),
  ];

  final effectiveItems = items.isEmpty && receipts.isNotEmpty
      ? _deriveItems(receipts)
      : items;

  return _ParsedBackup(
        receipts: receipts,
        receiptItems: effectiveItems,
        templates: templates,
        products: products,
        payments: payments,
        preferences: Map<String, Object?>.from(preferences),
        labels: labels,
      );
}

Receipt _parseReceipt(Map<String, Object?> row, int index) {
  try {
    return Receipt.fromMap(row);
  } catch (error) {
    throw FormatException('Data receipt ke-$index tidak valid: ${_message(error)}');
  }
}

ReceiptItem _parseReceiptItem(Map<String, Object?> row, int index) {
  try {
    return ReceiptItem.fromMap(row);
  } catch (error) {
    throw FormatException(
      'Data receipt_items ke-$index tidak valid: ${_message(error)}',
    );
  }
}

Product _parseProduct(Map<String, Object?> row, int index) {
  try {
    return Product.fromMap(row);
  } catch (error) {
    throw FormatException(
      'Data products ke-$index tidak valid: ${_message(error)}',
    );
  }
}

Payment _parsePayment(Map<String, Object?> row, int index) {
  try {
    return Payment.fromMap(row);
  } catch (error) {
    throw FormatException(
      'Data payments ke-$index tidak valid: ${_message(error)}',
    );
  }
}

_ParsedTemplate _parseTemplate(Map<String, Object?> row, int index) {
  final json = _decodeTemplateJson(row['json'], 'receipt_templates ke-$index');
  try {
    ReceiptTemplate.fromJson(json);
  } catch (error) {
    throw FormatException(
      'Template ke-$index tidak valid: ${_message(error)}',
    );
  }

  final id = _int(row['id'], 'receipt_templates ke-$index id');
  final createdAt = _int(
    row['created_at'],
    'receipt_templates ke-$index created_at',
  );
  final updatedAt = _int(
    row['updated_at'],
    'receipt_templates ke-$index updated_at',
  );
  final name = row['name'];
  if (name is! String) {
    throw FormatException('receipt_templates ke-$index name harus string.');
  }

  return _ParsedTemplate(
    id: id,
    name: name,
    json: json,
    isActive: row['is_active'] == 1 || row['is_active'] == true,
    createdAt: createdAt,
    updatedAt: updatedAt,
  );
}

List<ReceiptItem> _deriveItems(List<Receipt> receipts) {
  final result = <ReceiptItem>[];
  var nextId = 1;
  for (final receipt in receipts) {
    final id = receipt.id;
    if (id == null) continue;
    result.add(
      ReceiptItem(
        id: nextId++,
        receiptId: id,
        productId: null,
        productName: receipt.grade,
        unit: 'L',
        quantity: receipt.volume,
        unitPrice: receipt.unitPrice,
        subtotal: receipt.amount,
      ),
    );
  }
  return result;
}

void _replaceImagePaths(
  Map<String, dynamic> json,
  Map<String, String> replacements,
) {
  final elements = json['elements'];
  if (elements is! List) return;
  for (final raw in elements) {
    if (raw is! Map) continue;
    final element = Map<String, dynamic>.from(raw);
    if (element['type'] != 'image') continue;
    final path = element['path'] ?? element['content'];
    if (path is! String) continue;
    final filename = _basename(path);
    if (replacements.containsKey(filename)) {
      element['path'] = replacements[filename];
    } else {
      element['path'] = '';
    }
    raw['path'] = element['path'];
    if (element['content'] is String) raw['content'] = element['path'];
  }
}

Future<void> _resetSequences(Transaction txn) async {
  for (final table in [
    'receipts',
    'receipt_items',
    'receipt_templates',
        'products',
        'payments',
      ]) {
          final exists = await txn.rawQuery(
            "SELECT 1 FROM sqlite_master WHERE type = 'table' AND name = ?",
            [table],
          );
          if (exists.isEmpty) continue;
          final rows = await txn.rawQuery('SELECT COALESCE(MAX(id), 0) AS maxId FROM $table');
    final maxId = rows.first['maxId'] as int? ?? 0;
    await txn.delete('sqlite_sequence', where: 'name = ?', whereArgs: [table]);
    await txn.insert('sqlite_sequence', {'name': table, 'seq': maxId});
  }
}

File? _imageSource(String path, String appDocumentsPath, String filename) {
    final candidates = <File>[
      File(path),
      File(p.join(appDocumentsPath, filename)),
    ];
    for (final candidate in candidates) {
      if (candidate.existsSync()) return candidate;
    }
    return null;
  }

  AppSettings _settingsFromPreferences(Map<String, Object?> preferences) {
  return AppSettings(
    storeName: _prefString(
      preferences,
      'storeName',
      'store_name',
    ),
    storeAddress: _prefString(
      preferences,
      'storeAddress',
      'store_address',
    ),
    storePhone: _prefString(preferences, 'storePhone', 'store_phone'),
    printerMac: _prefString(preferences, 'printerMac', 'printer_mac'),
    printerName: _prefString(
      preferences,
      'printerName',
      'printer_name',
    ),
  );
}

String _prefString(
  Map<String, Object?> preferences,
  String camelCase,
  String snakeCase,
) {
  final value = preferences[camelCase] ?? preferences[snakeCase];
  return value?.toString() ?? '';
}

UserLabels? _labelsFromData(Object? value) {
  if (value is! Map) return null;
  final map = <String, String>{};
  for (final entry in value.entries) {
    if (entry.key is! String || entry.value is! String) return null;
    map[entry.key as String] = entry.value as String;
  }
  final pump = _labelValue(map, 'label_pump', 'labelPump');
  final operator = _labelValue(map, 'label_operator', 'labelOperator');
  final vehicle = _labelValue(map, 'label_vehicle', 'labelVehicle');
  if (pump == null && operator == null && vehicle == null) return null;
  return UserLabels(
    pump: pump ?? UserLabels.pumpDefault,
    operator: operator ?? UserLabels.operatorDefault,
    vehicle: vehicle ?? UserLabels.vehicleDefault,
  );
}

String? _labelValue(Map<String, String> map, String snake, String camel) {
  final value = map[snake] ?? map[camel];
  if (value == null) return null;
  final trimmed = value.trim();
  return trimmed.isEmpty ? null : trimmed;
}

UserLabels? _labelsFromZip(Uint8List bytes) {
  try {
    final decoded = jsonDecode(utf8.decode(bytes));
    if (decoded is! Map) {
      throw const FormatException('labels.json harus berupa object JSON.');
    }
    final map = <String, String>{};
    for (final key in const [
      'label_pump',
      'label_operator',
      'label_vehicle',
    ]) {
      final value = decoded[key];
      if (value is! String) {
        throw FormatException('labels.json harus memuat $key sebagai string.');
      }
      map[key] = value;
    }
    return UserLabels.fromMap(map);
  } catch (error) {
    debugPrint('Gagal membaca labels.json: ${_message(error)}');
    return null;
  }
}

String _message(Object error) {
  if (error is FormatException) return error.message;
  return error.toString();
}

String _basename(String path) =>
    p.basename(path.replaceAll('\\', '/'));

List<Map<String, Object?>> _stringListMap(
  Object? value,
  String name, {
  bool required = false,
}) {
  if (value == null) {
    if (required) {
      throw FormatException('data.json harus memuat $name.');
    }
    return <Map<String, Object?>>[];
  }
  if (value is! List) {
    throw FormatException('$name harus berupa array.');
  }
  return [
    for (var index = 0; index < value.length; index++)
      _stringMap(value[index], '$name ke-$index'),
  ];
}

Map<String, Object?> _stringMap(Object? value, String name) {
  if (value is! Map) {
    throw FormatException('$name harus berupa object.');
  }
  return Map<String, Object?>.from(value);
}

Map<String, dynamic> _decodeTemplateJson(Object? value, String name) {
  final decoded = value is String ? jsonDecode(value) : value;
  if (decoded is! Map) {
    throw FormatException('$name harus berupa object JSON.');
  }
  final json = Map<String, dynamic>.from(decoded);
  ReceiptTemplate.fromJson(json);
  return json;
}

ArchiveFile _archiveFile(String name, Object? json) {
  final bytes = utf8.encode(jsonEncode(json));
  return ArchiveFile(name, bytes.length, bytes);
}

ArchiveFile _archiveFileBytes(String name, Uint8List bytes) =>
    ArchiveFile(name, bytes.length, bytes);

Uint8List _fileBytes(ArchiveFile file) {
  final content = file.content;
  if (content is Uint8List) return content;
  if (content is List<int>) return Uint8List.fromList(content);
  throw const FormatException('Isi entry ZIP tidak valid.');
}

Map<String, Object?> _decodeObject(Uint8List bytes, String name) {
  try {
    final decoded = jsonDecode(utf8.decode(bytes));
    if (decoded is! Map) {
      throw FormatException('$name harus berupa object JSON.');
    }
    return Map<String, Object?>.from(decoded);
  } on FormatException catch (error) {
    throw FormatException('$name tidak valid: ${error.message}');
  }
}

int _int(Object? value, String name) {
  if (value is! int) {
    throw FormatException('$name harus angka.');
  }
  return value;
}

int _count(Object? value, String name) {
  if (value is! int) {
    throw FormatException('$name harus angka.');
  }
  return value;
}

List<String> _stringList(
  Object? value,
  String name, {
  required bool required,
}) {
  if (value == null) {
    if (required) throw FormatException('manifest.json harus memuat $name.');
    return <String>[];
  }
  if (value is! List) {
    throw FormatException('$name harus berupa array.');
  }
  return [
    for (var index = 0; index < value.length; index++)
      _string(value[index], '$name ke-$index'),
  ];
}

String _string(Object? value, String name) {
  if (value is! String) throw FormatException('$name harus string.');
  return value;
}

Future<List<Receipt>> _readReceipts(Database db) async => db
    .query('receipts', orderBy: 'id ASC')
    .then((rows) => rows.map(Receipt.fromMap).toList());

Future<List<ReceiptItem>> _readReceiptItems(Database db) async => db
    .query('receipt_items', orderBy: 'id ASC')
    .then((rows) => rows.map(ReceiptItem.fromMap).toList());

Future<List<Product>> _readProducts(Database db) async => db
    .query('products', orderBy: 'id ASC')
    .then((rows) => rows.map(Product.fromMap).toList());

Future<List<Payment>> _readPayments(Database db) async {
    try {
      final rows = await db.query('payments', orderBy: 'id ASC');
      return rows.map(Payment.fromMap).toList();
    } on DatabaseException {
      return const <Payment>[];
    }
  }

  Future<void> _ensurePaymentsTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS payments (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        receipt_id INTEGER NOT NULL,
        amount INTEGER NOT NULL,
        paid_at INTEGER NOT NULL,
        note TEXT NULL,
        created_at INTEGER NOT NULL,
        FOREIGN KEY(receipt_id) REFERENCES receipts(id) ON DELETE CASCADE
      )
    ''');
    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_payments_receipt '
      'ON payments (receipt_id)',
    );
  }