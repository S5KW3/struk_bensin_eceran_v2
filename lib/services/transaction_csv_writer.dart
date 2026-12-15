import 'dart:io';

import 'package:permission_handler/permission_handler.dart';
import 'package:path_provider/path_provider.dart';

/// Nama file CSV: transaksi_YYYYMMDD_HHmmss.csv.
String transactionCsvFileName([DateTime? now]) {
  final date = now ?? DateTime.now();
  String two(int value) => value.toString().padLeft(2, '0');

  return 'transaksi_'
      '${date.year}${two(date.month)}${two(date.day)}_'
      '${two(date.hour)}${two(date.minute)}${two(date.second)}.csv';
}

/// Menulis CSV ke folder Download pengguna.
///
/// Pada Android 5.1 (API 22), WRITE_EXTERNAL_STORAGE diberikan saat
/// instalasi. Pada API 23+, izin diminta bila belum ada; penulisan diulang
/// sekali bila percobaan pertama gagal.
class TransactionCsvWriter {
  const TransactionCsvWriter();

  static Future<File> writeToDownloads(String contents) async {
    final directory = await _downloadsDirectory();
    if (directory == null) {
      throw StateError('Folder Download tidak tersedia.');
    }

    final file = File('${directory.path}/${transactionCsvFileName()}');
    try {
      await file.writeAsString(contents, flush: true);
    } catch (_) {
      final status = await Permission.storage.request();
      if (!status.isGranted) {
        throw StateError(
          'Izin penyimpanan diperlukan untuk menulis file ke Download.',
        );
      }
      await file.writeAsString(contents, flush: true);
    }
    return file;
  }

  static Future<Directory?> _downloadsDirectory() async {
    final downloads = await getDownloadsDirectory();
    if (downloads != null) return downloads;

    final external = await getExternalStorageDirectory();
    if (external == null) return null;

    final directory = Directory('${external.path}/Download');
    if (!await directory.exists()) {
      await directory.create(recursive: true);
    }
    return directory;
  }
}