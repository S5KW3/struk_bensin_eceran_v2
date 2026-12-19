import 'package:intl/intl.dart';

/// Memformat nilai placeholder saat diparse.
///
/// Format tanpa pipa menjaga perilaku lama (nilai mentah dari [data]).
/// Format dengan pipa mendukung tanggal dan Rupiah.
class PlaceholderFormatter {
  const PlaceholderFormatter();

  static const Map<String, String> _aliases = {
    'table': 'pump',
    'cashier': 'operator',
    'customer': 'vehicle',
  };

  static String? resolve({
    required String key,
    String? format,
    required Map<String, String> data,
  }) {
    final formatText = format?.trim();
    final effectiveKey = _aliases[key.trim()] ?? key.trim();

    // Tanpa format: perilaku tetap seperti sebelumnya.
    if (formatText == null || formatText.isEmpty) return data[effectiveKey];

    switch (effectiveKey) {
      case 'dateTime':
        final raw = data['dateTimeIso'];
        final parsed = raw == null ? null : DateTime.tryParse(raw);
        if (parsed == null) return data[key];
        return _formatDate(parsed, formatText);
      case 'amount':
      case 'unitPrice':
      case 'total':
        final value = _parseMoney(data[key]);
        if (value == null) return data[key];
        return _formatRupiah(value);
      default:
        return data[key];
    }
  }

  static String _formatDate(DateTime value, String format) {
    try {
      final pattern = switch (format) {
        'dd/MM/yyyy' => 'dd/MM/yyyy',
        'dd/MM/yy' => 'dd/MM/yy',
        'HH:mm' => 'HH:mm',
        'HH:mm:ss' => 'HH:mm:ss',
        _ => format,
      };
      return DateFormat(pattern).format(value);
    } catch (_) {
      return value.toString();
    }
  }

  static String _formatRupiah(int value) {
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

  static int? _parseMoney(String? raw) {
    final cleaned = (raw ?? '')
        .replaceAll('Rp', '')
        .replaceAll('.', '')
        .replaceAll(',', '')
        .trim();
    return int.tryParse(cleaned);
  }
}