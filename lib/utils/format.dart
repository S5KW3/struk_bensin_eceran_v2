

double calculateVolume({required int amount, required int unitPrice}) {
  if (amount <= 0 || unitPrice <= 0) return 0;
  return double.parse((amount / unitPrice).toStringAsFixed(2));
}

String formatVolume(double volume) {
  return volume.toStringAsFixed(2).replaceAll('.', ',');
}

String formatRupiah(int value) {
  final negative = value < 0;
  final digits = value.abs().toString();
  final buffer = StringBuffer();
  for (var index = 0; index < digits.length; index++) {
    if (index > 0 && (digits.length - index) % 3 == 0) {
      buffer.write('.');
    }
    buffer.write(digits[index]);
  }
  final prefix = negative ? '-Rp ' : 'Rp ';
  return '$prefix$buffer';
}
