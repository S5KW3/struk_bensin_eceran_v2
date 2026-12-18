import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:struk_bensin_eceran/data/database_helper.dart';

Future<void> createV1Schema(Database db, int version) async {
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
}

String databasePathIn(String directoryPath) => p.join(directoryPath, 'test.db');

Future<Database> openV2Database(String directoryPath) async {
  final path = p.join(directoryPath, 'test.db');
  final v1 = await databaseFactoryFfi.openDatabase(
    path,
    options: OpenDatabaseOptions(
      version: 1,
      onCreate: createV1Schema,
    ),
  );
  await v1.close();

  return databaseFactoryFfi.openDatabase(
    path,
    options: OpenDatabaseOptions(
      version: 2,
      onCreate: _createEmpty,
      onUpgrade: DatabaseHelper.onUpgrade,
    ),
  );
}

Future<Database> openV3Database(String directoryPath) async {
  final v2 = await openV2Database(directoryPath);
  await v2.close();

  return databaseFactoryFfi.openDatabase(
    databasePathIn(directoryPath),
    options: OpenDatabaseOptions(
      version: 3,
      onCreate: _createEmpty,
      onUpgrade: DatabaseHelper.onUpgrade,
    ),
  );
}

Future<Database> openV4Database(String directoryPath) async {
  final v3 = await openV3Database(directoryPath);
  await v3.close();

  return databaseFactoryFfi.openDatabase(
    databasePathIn(directoryPath),
    options: OpenDatabaseOptions(
      version: 4,
      onCreate: _createEmpty,
      onUpgrade: DatabaseHelper.onUpgrade,
    ),
  );
}

Future<Database> openV5Database(String directoryPath) async {
  final v4 = await openV4Database(directoryPath);
  await v4.close();

  return databaseFactoryFfi.openDatabase(
    databasePathIn(directoryPath),
    options: OpenDatabaseOptions(
      version: 5,
      onCreate: _createEmpty,
      onUpgrade: DatabaseHelper.onUpgrade,
    ),
  );
}

Future<int> insertReceipt(
  Database db, {
  String receiptNo = '000001',
  String grade = 'Pertalite',
  double volume = 2.5,
  int unitPrice = 10000,
  int amount = 25000,
}) async {
  return db.insert('receipts', {
    'receipt_no': receiptNo,
    'store_name': 'Toko Test',
    'store_address': 'Jl. Test 1',
    'store_phone': '081234567890',
    'created_at': DateTime.utc(2026, 1, 1).toIso8601String(),
    'pump_no': '1',
    'grade': grade,
    'volume': volume,
    'unit_price': unitPrice,
    'amount': amount,
    'vehicle_no': '',
  });
}

Future<void> _createEmpty(Database db, int version) async {}

Future<bool> tableExists(Database db, String tableName) async {
  final rows = await db.rawQuery(
    "SELECT name FROM sqlite_master WHERE type = 'table' AND name = ?",
    [tableName],
  );
  return rows.isNotEmpty;
}

Future<bool> indexExists(Database db, String indexName) async {
  final rows = await db.rawQuery(
    "SELECT name FROM sqlite_master WHERE type = 'index' AND name = ?",
    [indexName],
  );
  return rows.isNotEmpty;
}

Future<int> countRows(Database db, String tableName) async {
  final rows = await db.rawQuery('SELECT COUNT(*) AS count FROM $tableName');
  return rows.first['count'] as int;
}

Future<List<String>> columnNames(Database db, String tableName) async {
  final rows = await db.rawQuery('PRAGMA table_info($tableName)');
  return rows.map((row) => row['name'] as String).toList();
}