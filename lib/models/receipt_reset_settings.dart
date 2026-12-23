/// Mode reset nomor resi.
enum ReceiptResetMode { never, daily, monthly }

/// Pengaturan reset berkala nomor resi.
///
/// [lastResetDate] dan [lastResetMonth] disimpan sebagai string agar serialisasi
/// SharedPreferences sederhana. Mode [ReceiptResetMode.never] tidak pernah
/// mereset dan selalu memakai nomor terakhir yang ada.
class ReceiptResetSettings {
  const ReceiptResetSettings({
    this.mode = ReceiptResetMode.never,
    this.startNumber = '000001',
    this.lastResetDate,
    this.lastResetMonth,
  });

  static const ReceiptResetSettings defaults = ReceiptResetSettings();

  final ReceiptResetMode mode;
  final String startNumber;

  /// Kunci tanggal terakhir reset, format `yyyy-MM-dd`.
  final String? lastResetDate;

  /// Kunci bulan terakhir reset, format `yyyyMM`.
  final String? lastResetMonth;

  bool get isEnabled => mode != ReceiptResetMode.never;

  @override
  bool operator ==(Object other) {
    return other is ReceiptResetSettings &&
        other.mode == mode &&
        other.startNumber == startNumber &&
        other.lastResetDate == lastResetDate &&
        other.lastResetMonth == lastResetMonth;
  }

  @override
  int get hashCode => Object.hash(mode, startNumber, lastResetDate, lastResetMonth);

  bool needsReset(DateTime now) {
    if (!isEnabled) return false;
    if (mode == ReceiptResetMode.daily) {
      return lastResetDate != dateKey(now);
    }
    return lastResetMonth != monthKey(now);
  }

  ReceiptResetSettings markReset(DateTime now) {
    return copyWith(
      lastResetDate: dateKey(now),
      lastResetMonth: monthKey(now),
    );
  }

  ReceiptResetSettings copyWith({
    ReceiptResetMode? mode,
    String? startNumber,
    String? lastResetDate,
    String? lastResetMonth,
  }) {
    return ReceiptResetSettings(
      mode: mode ?? this.mode,
      startNumber: startNumber ?? this.startNumber,
      lastResetDate: lastResetDate ?? this.lastResetDate,
      lastResetMonth: lastResetMonth ?? this.lastResetMonth,
    );
  }

  Map<String, String?> toMap() {
    return {
      'mode': mode.name,
      'startNumber': startNumber,
      'lastResetDate': lastResetDate,
      'lastResetMonth': lastResetMonth,
    };
  }

  factory ReceiptResetSettings.fromMap(Map<String, String?> map) {
    return ReceiptResetSettings(
      mode: _parseMode(map['mode']),
      startNumber: _normalizeStart(map['startNumber']),
      lastResetDate: _parseDate(map['lastResetDate']),
      lastResetMonth: _parseMonth(map['lastResetMonth']),
    );
  }

  static String dateKey(DateTime value) {
    final year = value.year.toString().padLeft(4, '0');
    final month = value.month.toString().padLeft(2, '0');
    final day = value.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }

  static String monthKey(DateTime value) {
    final year = value.year.toString().padLeft(4, '0');
    final month = value.month.toString().padLeft(2, '0');
    return '$year$month';
  }

  static ReceiptResetMode _parseMode(String? value) {
    return switch (value) {
      'daily' => ReceiptResetMode.daily,
      'monthly' => ReceiptResetMode.monthly,
      _ => ReceiptResetMode.never,
    };
  }

  static String _normalizeStart(String? value) {
    final trimmed = value?.trim() ?? '';
    final digits = RegExp(r'^\d+$').hasMatch(trimmed)
        ? trimmed
        : '000001';
    final width = digits.length < 6 ? 6 : digits.length;
    return digits.padLeft(width, '0');
  }

  static String normalizeStart(String? value) => _normalizeStart(value);

  static String? _parseDate(String? value) {
    final trimmed = value?.trim() ?? '';
    if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(trimmed)) return null;
    final parts = trimmed.split('-');
    final year = int.tryParse(parts[0]);
    final month = int.tryParse(parts[1]);
    final day = int.tryParse(parts[2]);
    if (year == null || month == null || day == null) return null;
    if (month < 1 || month > 12 || day < 1 || day > 31) return null;
    return trimmed;
  }

  static String? _parseMonth(String? value) {
    final trimmed = value?.trim() ?? '';
    if (!RegExp(r'^\d{6}$').hasMatch(trimmed)) return null;
    final year = int.tryParse(trimmed.substring(0, 4));
    final month = int.tryParse(trimmed.substring(4, 6));
    if (year == null || month == null || month < 1 || month > 12) return null;
    return trimmed;
  }
}