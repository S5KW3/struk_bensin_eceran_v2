import 'dart:convert';

import 'package:sqflite/sqflite.dart';

import '../models/receipt_template.dart';

/// Abstraksi repository template, dipakai untuk mengisolasi UI dan test.
abstract class TemplateRepository {
  Future<ReceiptTemplate?> getActiveTemplate();
  Future<int> insertTemplate(String name, ReceiptTemplate template);
  Future<void> setActiveTemplate(int id);
  Future<List<ReceiptTemplateRecord>> getAllTemplates();
  Future<void> deleteTemplate(int id);
  Future<void> renameTemplate(int id, String name);
}

/// Akses template receipt di tabel `receipt_templates`.
///
/// Repository tidak membuka koneksi database; caller harus memberi
/// [Database] yang sudah terbuka (mis. database helper aplikasi).
class ReceiptTemplateRepository implements TemplateRepository {
  ReceiptTemplateRepository(this._db);

  final Database _db;

  static const String _table = 'receipt_templates';

  /// Mengembalikan template yang aktif, atau null bila belum ada.
  @override
  Future<ReceiptTemplate?> getActiveTemplate() async {
    final rows = await _db.query(
      _table,
      where: 'is_active = ?',
      whereArgs: [1],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return _recordFromRow(rows.first).template;
  }

  /// Menyimpan template sebagai nonaktif.
  ///
  /// Gunakan [setActiveTemplate] untuk mengaktifkan template; ini
  /// menjaga invariant "hanya satu template aktif".
  @override
  Future<int> insertTemplate(String name, ReceiptTemplate template) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw const FormatException('Nama template tidak boleh kosong.');
    }

    final now = DateTime.now().millisecondsSinceEpoch;
    return _db.insert(_table, {
      'name': trimmed,
      'json': jsonEncode(template.toJson()),
      'is_active': 0,
      'created_at': now,
      'updated_at': now,
    });
  }

  /// Mengaktifkan [id] dan menonaktifkan template lain dalam satu transaksi.
  ///
  /// Menolak [id] yang tidak ada.
  @override
  Future<void> setActiveTemplate(int id) async {
    final now = DateTime.now().millisecondsSinceEpoch;

    await _db.transaction((txn) async {
      final existing = await txn.query(
        _table,
        where: 'id = ?',
        whereArgs: [id],
        limit: 1,
      );
      if (existing.isEmpty) {
        throw StateError('Template tidak ditemukan: $id');
      }

      await txn.update(
        _table,
        {'is_active': 0},
        where: 'is_active = ?',
        whereArgs: [1],
      );
      await txn.update(
        _table,
        {'is_active': 1, 'updated_at': now},
        where: 'id = ?',
        whereArgs: [id],
      );
    });
  }

  /// Semua template, urut dari yang paling awal dibuat.
  @override
  Future<List<ReceiptTemplateRecord>> getAllTemplates() async {
    final rows = await _db.query(_table, orderBy: 'id ASC');
    return rows.map(_recordFromRow).toList();
  }

  /// Menghapus template nonaktif.
  ///
  /// Template aktif ditolak agar alur cetak kehilangan sumber aktif;
  /// aktifkan template lain dulu. Pilihan sederhana ini sengaja dipilih
  /// dibanding otomatis mengaktifkan template lain.
  @override
  Future<void> deleteTemplate(int id) async {
    await _db.transaction((txn) async {
      final active = await txn.query(
        _table,
        where: 'id = ? AND is_active = 1',
        whereArgs: [id],
        limit: 1,
      );
      if (active.isNotEmpty) {
        throw StateError(
          'Tidak dapat menghapus template aktif. Aktifkan template lain dulu.',
        );
      }

      final deleted = await txn.delete(
        _table,
        where: 'id = ?',
        whereArgs: [id],
      );
      if (deleted == 0) {
        throw StateError('Template tidak ditemukan: $id');
      }
    });
  }

  /// Mengubah nama [id] tanpa mengubah isi template atau status aktif.
  ///
  /// Menolak nama kosong dan id yang tidak ada.
  @override
  Future<void> renameTemplate(int id, String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw const FormatException('Nama template tidak boleh kosong.');
    }

    final now = DateTime.now().millisecondsSinceEpoch;
    await _db.transaction((txn) async {
      final updated = await txn.update(
        _table,
        {'name': trimmed, 'updated_at': now},
        where: 'id = ?',
        whereArgs: [id],
      );
      if (updated == 0) {
        throw StateError('Template tidak ditemukan: $id');
      }
    });
  }

  /// Memperbarui [template] untuk [id] dan memperbarui `updated_at`.
  ///
  /// Perubahan dijalankan dalam satu transaksi. Menolak [id] yang tidak ada.
  Future<void> updateTemplate(int id, ReceiptTemplate template) async {
    final now = DateTime.now().millisecondsSinceEpoch;

    await _db.transaction((txn) async {
      final existing = await txn.query(
        _table,
        where: 'id = ?',
        whereArgs: [id],
        limit: 1,
      );
      if (existing.isEmpty) {
        throw StateError('Template tidak ditemukan: $id');
      }

      final updated = await txn.update(
        _table,
        {
          'json': jsonEncode(template.toJson()),
          'updated_at': now,
        },
        where: 'id = ?',
        whereArgs: [id],
      );
      if (updated == 0) {
        throw StateError('Template tidak ditemukan: $id');
      }
    });
  }

  ReceiptTemplateRecord _recordFromRow(Map<String, Object?> row) {
    final json = row['json'];
    if (json is! String) {
      throw const FormatException('Data JSON template tidak valid.');
    }

    final decoded = jsonDecode(json);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Data JSON template harus berupa object.');
    }

    return ReceiptTemplateRecord(
      id: row['id'] as int,
      name: row['name'] as String,
      template: ReceiptTemplate.fromJson(decoded),
      isActive: (row['is_active'] as int) == 1,
      createdAt: DateTime.fromMillisecondsSinceEpoch(row['created_at'] as int),
      updatedAt: DateTime.fromMillisecondsSinceEpoch(row['updated_at'] as int),
    );
  }
}

/// Template hasil pembacaan database, beserta metadata dan status aktif.
class ReceiptTemplateRecord {
  const ReceiptTemplateRecord({
    required this.id,
    required this.name,
    required this.template,
    required this.isActive,
    required this.createdAt,
    required this.updatedAt,
  });

  final int id;
  final String name;
  final ReceiptTemplate template;
  final bool isActive;
  final DateTime createdAt;
  final DateTime updatedAt;
}