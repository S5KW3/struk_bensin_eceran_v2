import 'package:shared_preferences/shared_preferences.dart';

import '../models/receipt_reset_settings.dart';

/// Pembaca/penulis pengaturan reset nomor resi di SharedPreferences.
class ReceiptNumberResetStore {
  const ReceiptNumberResetStore();

  static const String _modeKey = 'receipt_reset_mode';
  static const String _startKey = 'receipt_reset_start';
  static const String _lastDateKey = 'receipt_reset_last_date';
  static const String _lastMonthKey = 'receipt_reset_last_month';

  Future<ReceiptResetSettings> load() async {
    final prefs = await SharedPreferences.getInstance();
    return ReceiptResetSettings.fromMap(
      <String, String?>{
        'mode': prefs.getString(_modeKey),
        'startNumber': prefs.getString(_startKey),
        'lastResetDate': prefs.getString(_lastDateKey),
        'lastResetMonth': prefs.getString(_lastMonthKey),
      },
    );
  }

  Future<void> save(ReceiptResetSettings settings) async {
    final prefs = await SharedPreferences.getInstance();
    final results = await Future.wait<bool>([
      prefs.setString(_modeKey, settings.mode.name),
      prefs.setString(_startKey, settings.startNumber),
      prefs.setString(
        _lastDateKey,
        settings.lastResetDate ?? '',
      ),
      prefs.setString(
        _lastMonthKey,
        settings.lastResetMonth ?? '',
      ),
    ]);
    if (results.any((saved) => !saved)) {
      throw StateError('Gagal menyimpan pengaturan reset nomor resi.');
    }
  }
}