import 'dart:convert';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/app_settings.dart';
import '../models/receipt.dart';
import '../models/receipt_item.dart';
import '../models/receipt_template.dart';
import '../services/default_receipt_template.dart';
import '../services/receipt_template_repository.dart';
import '../services/receipt_writer.dart';

class DatabaseHelper {
  DatabaseHelper._();

  static final DatabaseHelper instance = DatabaseHelper._();

  /// Membuat helper untuk test dengan database yang sudah terbuka.
  factory DatabaseHelper.forTesting(Database database) {
    final helper = DatabaseHelper._();
    helper._database = database;
    return helper;
  }

  static const String _settingsTable = 'settings';
  static const String _receiptsTable = 'receipts';
  static const String _receiptTemplatesTable = 'receipt_templates';
  static const String _productsTable = 'products';
  static const String _receiptItemsTable = 'receipt_items';

  static const int databaseVersion = 8;

  Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;

    final dbPath = await getDatabasesPath();
    final path = p.join(dbPath, 'struk_bensin_eceran.db');
    final db = await openDatabase(
      path,
      version: databaseVersion,
      onCreate: _onCreate,
      onUpgrade: onUpgrade,
    );
    await seedDefaultTemplateIfEmpty(db);
    await seedDefaultProductsIfEmpty(db);
    _database = db;
    return db;
  }

  Future<void> _onCreate(Database db, int version) async {
    await createSchema(db, version);
  }

  /// Skema final untuk instalasi baru. Dipanggil oleh onCreate dan oleh
  /// test agar skema fresh dapat diverifikasi langsung.
  static Future<void> createSchema(Database db, int version) async {
    assert(version >= 3, 'Skema products membutuhkan versi 3 atau lebih.');
    await db.execute('''
      CREATE TABLE settings (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )
    ''');

    final operatorColumn = version >= 5 ? ',\n        operator TEXT NULL' : '';
        final paymentColumns = version >= 6
            ? ',\n        customerName TEXT NULL,\n'
                '        paymentStatus TEXT NOT NULL DEFAULT \'paid\',\n'
                '        amountPaid INTEGER NOT NULL DEFAULT 0,\n'
                '        amountDue INTEGER NOT NULL DEFAULT 0'
            : '';

        await db.execute('''
          CREATE TABLE receipts (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            receipt_no TEXT NOT NULL UNIQUE,
            store_name TEXT NOT NULL,
            store_address TEXT NOT NULL,
            store_phone TEXT NOT NULL,
            created_at TEXT NOT NULL,
            pump_no TEXT NOT NULL,
            grade TEXT NOT NULL,
            volume REAL NOT NULL,
            unit_price INTEGER NOT NULL,
            amount INTEGER NOT NULL,
            vehicle_no TEXT NOT NULL$operatorColumn$paymentColumns
          )
        ''');

    await db.execute(
      'CREATE INDEX idx_receipts_created_at ON receipts (created_at DESC)',
    );

    await _createReceiptTemplates(db);
        await _createProducts(db, version);
        if (version >= 4) await _createReceiptItems(db);
        if (version >= 7) await _createPayments(db);
      }

  /// Migrasi menambahkan products untuk v2 -> v3. Untuk versi lebih tua,
  /// receipt_templates tetap dibuat bila belum ada. Tabel receipts tidak
  /// diubah dan data lama tidak diubah.
  static Future<void> onUpgrade(
      Database db,
      int oldVersion,
      int newVersion,
    ) async {
      if (oldVersion >= databaseVersion) return;
      if (oldVersion > newVersion) return;
      if (oldVersion < 2) await _createReceiptTemplates(db);
      if (oldVersion < 3) await _createProducts(db, newVersion);
      if (newVersion >= 4) {
        await _createReceiptItems(db);
        await _backfillReceiptItems(db);
      }
      if (newVersion >= 5) {
        final columns = await db.rawQuery('PRAGMA table_info($_receiptsTable)');
        final names = columns.map((column) => column['name'] as String).toSet();
        if (!names.contains('operator')) {
          await db.execute(
            'ALTER TABLE $_receiptsTable ADD COLUMN operator TEXT NULL',
          );
        }
      }
      if (newVersion >= 6) {
        final columns = await db.rawQuery('PRAGMA table_info($_receiptsTable)');
        final names = columns.map((column) => column['name'] as String).toSet();
        if (!names.contains('customerName')) {
          await db.execute(
            'ALTER TABLE $_receiptsTable ADD COLUMN customerName TEXT NULL',
          );
        }
        if (!names.contains('paymentStatus')) {
          await db.execute(
            'ALTER TABLE $_receiptsTable '
            "ADD COLUMN paymentStatus TEXT NOT NULL DEFAULT 'paid'",
          );
        }
        if (!names.contains('amountPaid')) {
          await db.execute(
            'ALTER TABLE $_receiptsTable '
            'ADD COLUMN amountPaid INTEGER NOT NULL DEFAULT 0',
          );
        }
        if (!names.contains('amountDue')) {
          await db.execute(
            'ALTER TABLE $_receiptsTable '
            'ADD COLUMN amountDue INTEGER NOT NULL DEFAULT 0',
          );
        }
        await _backfillReceiptPayments(db);
      }
      if (newVersion >= 7) {
        await _createPayments(db);
      }
      if (newVersion >= 8) {
        await _ensureProductCatalogColumns(db);
      }
    }

    /// Mengisi transaksi lama sebagai lunas: dibayar sama dengan total,
    /// sisa nol, dan nama pelanggan kosong. Kondisi ini hanya cocok untuk baris
    /// yang masih menerima default migrasi (paid, 0, 0, NULL), sehingga
    /// pemanggilan ulang tidak mengubah transaksi yang sudah punya nilai.
    static Future<void> _backfillReceiptPayments(Database db) async {
      final rows = await db.rawQuery('''
        SELECT r.id AS id,
               r.amount AS amount,
               COALESCE(
                 (SELECT SUM(i.subtotal) FROM receipt_items i
                  WHERE i.receipt_id = r.id),
                 r.amount
               ) AS total
        FROM receipts r
        WHERE r.paymentStatus = 'paid'
          AND r.amountPaid = 0
          AND r.amountDue = 0
          AND r.customerName IS NULL
      ''');
      if (rows.isEmpty) return;

      final batch = db.batch();
      for (final row in rows) {
        final total = (row['total'] as num?)?.toInt() ?? 0;
        batch.update(
          'receipts',
          {'amountPaid': total, 'amountDue': 0},
          where: 'id = ?',
          whereArgs: [row['id']],
        );
      }
      await batch.commit(noResult: true);
    }

  static Future<void> _createProducts(Database db, int version) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $_productsTable (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        price INTEGER NOT NULL,
        unit TEXT NOT NULL DEFAULT 'L',
        is_active INTEGER NOT NULL DEFAULT 1,
        sort_order INTEGER NOT NULL DEFAULT 0,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL
      )
    ''');

    if (version >= 8) {
      await _ensureProductCatalogColumns(db);
    }

    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_products_active '
      'ON $_productsTable (is_active, sort_order)',
    );
  }

  static Future<void> _ensureProductCatalogColumns(Database db) async {
    final columns = await db.rawQuery('PRAGMA table_info($_productsTable)');
    final names = columns.map((column) => column['name'] as String).toSet();

    if (!names.contains('category')) {
      await db.execute('ALTER TABLE $_productsTable ADD COLUMN category TEXT NULL');
    }
    if (!names.contains('is_favorite')) {
      await db.execute(
        'ALTER TABLE $_productsTable '
        'ADD COLUMN is_favorite INTEGER NOT NULL DEFAULT 0',
      );
    }
  }

  static Future<void> _createReceiptItems(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS receipt_items (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        receipt_id INTEGER NOT NULL,
        product_id INTEGER NULL,
        product_name TEXT NOT NULL,
        unit TEXT NOT NULL DEFAULT 'L',
        quantity REAL NOT NULL,
        unit_price INTEGER NOT NULL,
        subtotal INTEGER NOT NULL,
        FOREIGN KEY(receipt_id) REFERENCES receipts(id) ON DELETE CASCADE
      )
    ''');

    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_receipt_items_receipt '
      'ON receipt_items (receipt_id)',
    );
  }

  static Future<void> _backfillReceiptItems(Database db) async {
    final rows = await db.rawQuery('''
      SELECT r.id AS receipt_id, r.grade, r.volume, r.unit_price, r.amount
      FROM receipts r
      WHERE NOT EXISTS (
        SELECT 1 FROM receipt_items i WHERE i.receipt_id = r.id
      )
    ''');

    if (rows.isEmpty) return;

    final batch = db.batch();
    for (final row in rows) {
      batch.insert('receipt_items', {
        'receipt_id': row['receipt_id'],
        'product_id': null,
        'product_name': row['grade'],
        'unit': 'L',
        'quantity': row['volume'],
        'unit_price': row['unit_price'],
        'subtotal': row['amount'],
      });
    }
    await batch.commit(noResult: true);
  }

  static Future<void> _createPayments(Database db) async {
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

  static Future<void> _createReceiptTemplates(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS $_receiptTemplatesTable (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        json TEXT NOT NULL,
        is_active INTEGER NOT NULL DEFAULT 0,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL
      )
    ''');

    await db.execute(
      'CREATE INDEX IF NOT EXISTS idx_receipt_templates_active '
      'ON $_receiptTemplatesTable (is_active)',
    );
  }

  /// Menyisipkan template default aktif bila tabel masih kosong.
  ///
  /// Dipanggil setelah skema dibuat dan aman dipanggil ulang. Setelah
  /// memastikan ada default, memanggil [syncDefaultTemplateIfNeeded] untuk
  /// memperbaiki template default lama yang masih memakai align center.
  static Future<void> seedDefaultTemplateIfEmpty(Database db) async {
    await db.transaction((txn) async {
      final existing = await txn.query(_receiptTemplatesTable, limit: 1);
      if (existing.isNotEmpty) return;

      const settings = AppSettings();
      final template = defaultReceiptTemplate({
        'storeName': settings.storeName,
        'storeAddress': settings.storeAddress,
        'storePhone': settings.storePhone,
      });
      final now = DateTime.now().millisecondsSinceEpoch;
      await txn.insert(_receiptTemplatesTable, {
        'name': 'Default',
        'json': jsonEncode(template.toJson()),
        'is_active': 1,
        'created_at': now,
        'updated_at': now,
      });
    });

    await syncDefaultTemplateIfNeeded(db);
  }

  /// Menyinkronkan template default aktif dengan [canonicalDefaultTemplate].
  ///
  /// Hanya template yang strukturnya sama dengan default (mengabaikan align)
  /// yang ditimpa, sehingga template default hasil seed lama dengan align
  /// center bisa diperbaiki. Template non-default tidak disentuh.
  static Future<void> syncDefaultTemplateIfNeeded(Database db) async {
    final repository = ReceiptTemplateRepository(db);
    final templates = await repository.getAllTemplates();
    final canonical = canonicalDefaultTemplate();

    for (final record in templates) {
      if (!record.isActive) continue;
      if (!isDefaultTemplateStructure(record.template)) continue;
      if (jsonEncode(record.template.toJson()) ==
          jsonEncode(canonical.toJson())) {
        continue;
      }
      await _updateTemplate(db, record.id, canonical);
    }
  }

  static Future<void> _updateTemplate(
    Database db,
    int id,
    ReceiptTemplate template,
  ) async {
    await db.transaction((txn) async {
      final rows = await txn.query(
        _receiptTemplatesTable,
        where: 'id = ?',
        whereArgs: [id],
      );
      if (rows.isEmpty) {
        throw StateError('Template tidak ditemukan: $id');
      }
      await txn.update(
        _receiptTemplatesTable,
        {
          'json': jsonEncode(template.toJson()),
          'updated_at': DateTime.now().millisecondsSinceEpoch,
        },
        where: 'id = ?',
        whereArgs: [id],
      );
    });
  }

  /// Menyisipkan produk default bila tabel products masih kosong.
  ///
  /// Aman dipanggil ulang dan tidak menimpa produk custom. Dipanggil setelah
  /// skema dibuat/ migrasi selesai, sesuai pola seeding receipt_templates.
  static Future<void> seedDefaultProductsIfEmpty(Database db) async {
    const defaults = <Map<String, Object?>>[
      {'name': 'PERTALITE', 'price': 13000, 'unit': 'L'},
      {'name': 'PERTAMAX', 'price': 17500, 'unit': 'L'},
      {'name': 'DEX', 'price': 27500, 'unit': 'L'},
      {'name': 'MINYAK TANAH', 'price': 12500, 'unit': 'L'},
      {'name': 'BIOSOLAR', 'price': 17500, 'unit': 'L'},
      {'name': 'ARANG BRIKET', 'price': 7500, 'unit': 'kg'},
      {'name': 'GAS LPG 3KG', 'price': 22000, 'unit': 'Tb'},
    ];

    await db.transaction((txn) async {
      final existing = await txn.query(_productsTable, limit: 1);
      if (existing.isNotEmpty) return;

      final now = DateTime.now().millisecondsSinceEpoch;
      for (var index = 0; index < defaults.length; index++) {
        final product = defaults[index];
        await txn.insert(_productsTable, {
          'name': product['name'],
          'price': product['price'],
          'unit': product['unit'],
          'is_active': 1,
          'sort_order': index,
          'created_at': now,
          'updated_at': now,
        });
      }
    });
  }

  Future<AppSettings> readSettings() async {
    final db = await database;
    final rows = await db.query(_settingsTable);
    final values = <String, String>{
      for (final row in rows) row['key'] as String: row['value'] as String,
    };
    final merged = <String, String>{
      ...const AppSettings().toMap(),
      ...values,
    };
    return AppSettings.fromMap(merged);
  }

  Future<void> writeSettings(AppSettings settings) async {
    final db = await database;
    final batch = db.batch();
    for (final entry in settings.toMap().entries) {
      batch.insert(
        _settingsTable,
        {'key': entry.key, 'value': entry.value},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await batch.commit(noResult: true);
  }

  Future<String> lastReceiptNumber() async {
      final db = await database;
      final rows = await db.query(
        _settingsTable,
        where: 'key = ?',
        whereArgs: ['last_receipt_no'],
        limit: 1,
      );
      if (rows.isEmpty) return '000000';
      return rows.first['value'] as String? ?? '000000';
    }

    Future<void> setLastReceiptNumber(String receiptNo) async {
      final db = await database;
      await db.insert(
        _settingsTable,
        {'key': 'last_receipt_no', 'value': receiptNo},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }

  Future<void> insertReceipt(Receipt receipt) async {
    final db = await database;
        await db.insert(
          _receiptsTable,
          await receiptValuesForSchema(db, receipt),
          conflictAlgorithm: ConflictAlgorithm.abort,
        );

    final batch = db.batch();
    batch.insert(
      _settingsTable,
      {'key': 'last_receipt_no', 'value': receipt.receiptNo},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    await batch.commit(noResult: true);
  }

  Future<List<Receipt>> fetchReceipts() async {
      final db = await database;
      final rows = await db.query(_receiptsTable, orderBy: 'id DESC');
      return rows.map(Receipt.fromMap).toList();
    }

    Future<List<ReceiptItem>> fetchItemsForReceipts(List<int> receiptIds) async {
      if (receiptIds.isEmpty) return const <ReceiptItem>[];
      final db = await database;
      final placeholders = List.filled(receiptIds.length, '?').join(', ');
      final rows = await db.query(
        _receiptItemsTable,
        where: 'receipt_id IN ($placeholders)',
        whereArgs: receiptIds,
        orderBy: 'receipt_id ASC, id ASC',
      );
      return rows.map(ReceiptItem.fromMap).toList();
    }

  Future<Receipt?> fetchReceipt(int id) async {
    final db = await database;
    final rows = await db.query(
      _receiptsTable,
      where: 'id = ?',
      whereArgs: [id],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return Receipt.fromMap(rows.first);
  }

  Future<void> deleteReceipt(int id) async {
    final db = await database;
    await db.delete(_receiptsTable, where: 'id = ?', whereArgs: [id]);
  }
}
