import '../models/receipt.dart';

/// Ringkasan harian untuk kartu di layar utama.
class TodaySummary {
  const TodaySummary({
    required this.salesTotal,
    required this.transactionCount,
    required this.totalDebt,
  });

  /// Jumlah `amountPaid` transaksi hari ini.
  final int salesTotal;

  /// Jumlah transaksi hari ini.
  final int transactionCount;

  /// Jumlah `amountDue` seluruh transaksi belum lunas.
  final int totalDebt;
}

/// Menghitung ringkasan dari daftar transaksi.
///
/// Penjualan dan jumlah transaksi hanya untuk hari ini; total utang
/// mencakup semua transaksi berstatus `partial`/`unpaid`.
TodaySummary computeTodaySummary(List<Receipt> receipts, DateTime now) {
  final today = _datePrefix(now);
  var salesTotal = 0;
  var transactionCount = 0;
  var totalDebt = 0;

  for (final receipt in receipts) {
    if (_datePrefix(receipt.createdAt) == today) {
      salesTotal += receipt.amountPaid;
      transactionCount++;
    }
    if (receipt.paymentStatus != 'paid') {
      totalDebt += receipt.amountDue;
    }
  }

  return TodaySummary(
    salesTotal: salesTotal,
    transactionCount: transactionCount,
    totalDebt: totalDebt,
  );
}

String _datePrefix(DateTime value) {
  String two(int value) => value.toString().padLeft(2, '0');
  return '${two(value.day)}/${two(value.month)}/${value.year}';
}