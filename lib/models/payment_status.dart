/// Status pembayaran transaksi.
///
/// Nilai yang disimpan di SQLite sama dengan [value], agar kode database
/// dan CSV tetap sederhana.
enum PaymentStatus {
  paid('paid', 'Lunas'),
  partial('partial', 'Bayar Sebagian'),
  unpaid('unpaid', 'Bayar Nanti');

  const PaymentStatus(this.value, this.label);

  final String value;
  final String label;

  static PaymentStatus parse(String? value) {
    for (final status in PaymentStatus.values) {
      if (status.value == value) return status;
    }
    return PaymentStatus.paid;
  }
}