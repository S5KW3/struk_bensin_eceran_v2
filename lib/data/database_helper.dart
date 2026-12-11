import 'dart:convert';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/app_settings.dart';
import '../models/receipt.dart';
import '../services/default_receipt_template.dart';

class DatabaseHelper {
  DatabaseHelper._();

  static final DatabaseHelper instance = DatabaseHelper._();

  static const String _settingsTable = 'settings';
  static const String _receiptsTable = 'receipts';
  static const String _receiptTemplatesTable = 'receipt_templates';

  static const int databaseVersion = 2;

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
    _database = db;
    return db;
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE settings (
        key TEXT PRIMARY KEY,
        value TEXT NOT NULL
      )
    ''');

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
        vehicle_no TEXT NOT NULL
      )
    ''');

    await db.execute(
      'CREATE INDEX idx_receipts_created_at ON receipts (created_at DESC)',
    );

    await _createReceiptTemplates(db);
  }

  /// Migrasi v1 -> v2 hanya menambah tabel/index receipt_templates.
  /// Tabel receipts tidak diubah; data lama tetap utuh.
  static Future<void> onUpgrade(
    Database db,
    int oldVersion,
    int newVersion,
  ) async {
    if (oldVersion >= databaseVersion) return;
    if (oldVersion > newVersion) return;
    await _createReceiptTemplates(db);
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
  /// Dipanggil setelah skema dibuat dan aman dipanggil ulang.
  /// Template default dibangun dengan [AppSettings] default
  /// (storePhone non-empty), sehingga baris Tlp ikut disisipkan.
  static Future<void> seedDefaultTemplateIfEmpty(Database db) async {
    await db.transaction((txn) async {
      final existing = await txn.query(_receiptTemplatesTable, limit: 1);
      if (existing.isNotEmpty) return;

      final settings = const AppSettings();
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

  Future<void> insertReceipt(Receipt receipt) async {
    final db = await database;
    await db.insert(
      _receiptsTable,
      receipt.toMap(),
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
