import '../models/receipt.dart';
import '../models/receipt_item.dart';
import 'format.dart';

/// Ringkasan satu transaksi untuk layar Riwayat.
///
/// Unit diambil dari item pertama `receipt_items` (urut id ASC), bukan dari
/// field lama `receipts.volume`; transaksi tanpa item tetap memakai "L".
class HistorySummary {
  const HistorySummary({required this.receipt, required this.unit});

  final Receipt receipt;
  final String unit;

  String get operatorName => receipt.operator.trim();

  String get line {
    final parts = <String>[
      receipt.grade,
      '${formatVolume(receipt.volume)} $unit',
      formatRupiah(receipt.amount),
      if (receipt.vehicleNo.trim().isNotEmpty) receipt.vehicleDisplay,
      if (operatorName.isNotEmpty) operatorName,
    ];
    return parts.join(' · ');
  }
}

/// Mengurutkan ringkasan mengikuti urutan [receipts] dan memilih unit dari
/// item pertama setiap transaksi (id item terkecil).
List<HistorySummary> buildHistorySummaries(
  List<Receipt> receipts,
  List<ReceiptItem> items,
) {
  final firstItems = <int, ReceiptItem>{};
  for (final item in items) {
    final current = firstItems[item.receiptId];
    if (current == null || _itemOrder(item) < _itemOrder(current)) {
      firstItems[item.receiptId] = item;
    }
  }

  return receipts.map((receipt) {
    final id = receipt.id;
    final unit = id == null ? 'L' : _unitFor(firstItems[id]);
    return HistorySummary(receipt: receipt, unit: unit);
  }).toList();
}

String _unitFor(ReceiptItem? item) {
  final unit = item?.unit.trim() ?? '';
  return unit.isEmpty ? 'L' : unit;
}

int _itemOrder(ReceiptItem item) => item.id ?? 0;