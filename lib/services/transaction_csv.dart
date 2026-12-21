import '../models/receipt.dart';
import '../models/receipt_item.dart';

/// Membangun CSV transaksi satu baris per item tanpa dependency CSV eksternal.
///
/// Format:
/// - UTF-8 BOM disisipkan oleh [withBom] agar Excel membaca teks Indonesia.
/// - Koma dipakai sebagai pemisah kolom; desimal memakai titik agar tidak
///   bertabrakan dengan pemisah kolom.
/// - Nilai yang memuat koma, kutip, LF, atau CR diapit kutip ganda dan
///   kutip internal digandakan.
/// - Setiap baris berisi header transaksi yang diulang, satu item, dan total
///   transaksi. Receipt tanpa item dibuat menjadi satu baris sintetis dari
///   field legacy (grade, volume, unit_price, amount).
class TransactionCsv {
  const TransactionCsv();

  static const List<String> headers = <String>[
    'Tanggal',
    'Waktu',
    'Nomor Resi',
    'Pompa',
    'Kendaraan',
    'Operator',
    'Nama Toko',
    'Alamat Toko',
    'Telepon Toko',
    'Produk',
    'Satuan',
    'Qty',
    'Harga Satuan',
        'Subtotal',
        'Total Transaksi',
        'Pelanggan',
        'Status Pembayaran',
        'Dibayar',
        'Sisa Utang',
      ];

  static String build(List<Receipt> receipts, List<ReceiptItem> items) {
    final sorted = [...receipts]..sort(_compareReceipts);
    final itemsByReceipt = <int, List<ReceiptItem>>{};
    for (final item in items) {
      itemsByReceipt.putIfAbsent(item.receiptId, () => <ReceiptItem>[]).add(item);
    }
    for (final receiptItems in itemsByReceipt.values) {
      receiptItems.sort((a, b) => (a.id ?? 0).compareTo(b.id ?? 0));
    }

    final buffer = StringBuffer()..writeln(headers.join(','));

    for (final receipt in sorted) {
      final receiptItems = receipt.id == null
          ? <ReceiptItem>[]
          : itemsByReceipt[receipt.id!] ?? const <ReceiptItem>[];
      final rows = receiptItems.isEmpty
          ? <ReceiptItem>[_fallbackItem(receipt)]
          : receiptItems;

      for (final item in rows) {
        buffer.writeln(
          <Object?>[
            _formatDate(receipt.createdAt),
            _formatTime(receipt.createdAt),
            receipt.receiptNo,
            receipt.pumpNo,
            receipt.vehicleNo,
            receipt.operator,
            receipt.storeName,
            receipt.storeAddress,
            receipt.storePhone,
            item.productName,
            item.unit,
            item.quantity.toStringAsFixed(2),
            item.unitPrice,
            item.subtotal,
                        receipt.amount,
                        receipt.customerName ?? '',
                        _paymentLabel(receipt.paymentStatus),
                        receipt.amountPaid,
                        receipt.amountDue,
                      ].map(_escape).join(','),
        );
      }
    }

    return buffer.toString();
  }

  static String withBom(
    List<Receipt> receipts,
    List<ReceiptItem> items,
  ) =>
      '\uFEFF${build(receipts, items)}';

  static ReceiptItem _fallbackItem(Receipt receipt) => ReceiptItem(
        receiptId: receipt.id ?? 0,
        productName: receipt.grade,
        unit: '',
        quantity: receipt.volume,
        unitPrice: receipt.unitPrice,
        subtotal: receipt.amount,
      );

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

    static String _paymentLabel(String status) {
      return switch (status) {
        'paid' => 'Lunas',
        'partial' => 'Bayar Sebagian',
        'unpaid' => 'Bayar Nanti',
        _ => status,
      };
    }

  static String _two(int value) => value.toString().padLeft(2, '0');
}