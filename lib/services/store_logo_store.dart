import 'dart:io';

import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Abstraksi logo toko agar UI dan test tidak bergantung pada platform.
abstract class StoreLogoStore {
  /// Path absolut logo yang tersimpan, atau null bila belum dipilih.
  Future<String?> load();

  /// Memilih gambar dari galeri, menyalinnya ke folder dokumen aplikasi,
  /// lalu menyimpan path-nya.
  Future<String?> pick();

  /// Menghapus file logo dan mereset path di preferensi.
  Future<String?> clear();

  /// Menyimpan path absolut (atau null) logo ke preferensi.
  Future<void> save(String? path);
}

/// Implementasi produksi: gambar disalin ke `appDocuments/store_logo.<ext>`.
class SharedPreferencesStoreLogoStore implements StoreLogoStore {
  const SharedPreferencesStoreLogoStore();

  static const String _key = 'storeLogoPath';

  @override
  Future<String?> load() async {
    final prefs = await SharedPreferences.getInstance();
    final path = prefs.getString(_key);
    return path == null || path.trim().isEmpty ? null : path;
  }

  @override
  Future<String?> pick() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(source: ImageSource.gallery);
    if (picked == null) return null;

    final directory = await getApplicationDocumentsDirectory();
    final extension = _safeExtension(picked.name);
    final target = File('${directory.path}/store_logo$extension');
    await File(picked.path).copy(target.path);

    await save(target.path);
    return target.path;
  }

  @override
  Future<String?> clear() async {
    final current = await load();
    if (current != null) {
      try {
        await File(current).delete();
      } catch (_) {
        // File mungkin sudah hilang; path tetap dihapus di bawah.
      }
    }
    await save(null);
    return null;
  }

  @override
  Future<void> save(String? path) async {
    final prefs = await SharedPreferences.getInstance();
    if (path == null || path.trim().isEmpty) {
      await prefs.remove(_key);
      return;
    }
    final saved = await prefs.setString(_key, path);
    if (!saved) {
      throw StateError('Gagal menyimpan logo toko.');
    }
  }

  static String _safeExtension(String name) {
    final extension = p.extension(name).toLowerCase();
    if (['.jpg', '.jpeg', '.png', '.webp'].contains(extension)) {
      return extension;
    }
    return '.img';
  }
}

/// Convenience untuk produksi tanpa harus mengimpor kelas konkret.
Future<String?> loadStoreLogoPath() =>
    const SharedPreferencesStoreLogoStore().load();