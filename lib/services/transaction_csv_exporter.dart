import 'dart:io';

import '../models/receipt.dart';
import 'transaction_csv.dart';

/// Menulis CSV transaksi ke penyimpanan eksternal.
///
/// Mengembalikan `null` bila tidak ada data sehingga pemanggil dapat
/// menampilkan pesan dan tidak membuat file kosong.
class TransactionCsvExporter {
  const TransactionCsvExporter({required this.writeFile});

  final Future<File> Function(String contents) writeFile;

  Future<File?> export(List<Receipt> receipts) async {
    if (receipts.isEmpty) return null;
    return writeFile(TransactionCsv.withBom(receipts));
  }
}