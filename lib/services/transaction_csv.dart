import '../models/receipt.dart';

/// Membangun CSV transaksi tanpa dependency CSV eksternal.
///
/// Format:
/// - UTF-8 BOM disisipkan oleh [withBom] agar Excel membaca teks Indonesia.
/// - Koma dipakai sebagai pemisah kolom; desimal memakai titik agar tidak
///   bertabrakan dengan pemisah kolom.
/// - Nilai yang memuat koma, kutip, LF, atau CR diapit kutip ganda dan
///   kutip internal digandakan.
class TransactionCsv {
  const TransactionCsv();

  static const List<String> headers = <String>[
    'Tanggal',
    'Waktu',
    'Nomor Resi',
    'Pompa',
    'Grade/Produk',
    'Volume',
    'Harga per Liter',
    'Total',
    'Kendaraan',
    'Operator',
    'Nama Toko',
    'Alamat Toko',
    'Telepon Toko',
  ];

  static String build(List<Receipt> receipts) {
    final sorted = [...receipts]..sort(_compareReceipts);
    final buffer = StringBuffer()
      ..writeln(headers.join(','));

    for (final receipt in sorted) {
      buffer.writeln(
        <Object?>[
          _formatDate(receipt.createdAt),
          _formatTime(receipt.createdAt),
          receipt.receiptNo,
          receipt.pumpNo,
          receipt.grade,
          receipt.volume.toStringAsFixed(2),
          receipt.unitPrice,
          receipt.amount,
          receipt.vehicleNo,
          receipt.operator,
          receipt.storeName,
          receipt.storeAddress,
          receipt.storePhone,
        ].map(_escape).join(','),
      );
    }

    return buffer.toString();
  }

  static String withBom(List<Receipt> receipts) =>
      '\uFEFF${build(receipts)}';

  static int _compareReceipts(Receipt a, Receipt b) {
    final byDate = a.createdAt.compareTo(b.createdAt);
    if (byDate != 0) return byDate;
    return (a.id ?? 0).compareTo(b.id ?? 0);
  }

  static String _escape(Object? value) {
    final text = value?.toString() ?? '';
    if (text.contains(',') ||
        text.contains('"') ||
        text.contains('\n') ||
        text.contains('\r')) {
      return '"${text.replaceAll('"', '""')}"';
    }
    return text;
  }

  static String _formatDate(DateTime value) =>
      '${_two(value.day)}/${_two(value.month)}/${value.year}';

  static String _formatTime(DateTime value) =>
      '${_two(value.hour)}:${_two(value.minute)}';

  static String _two(int value) => value.toString().padLeft(2, '0');
}