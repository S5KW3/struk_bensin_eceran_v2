import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:struk_bensin_eceran/models/receipt_reset_settings.dart';
import 'package:struk_bensin_eceran/services/receipt_number_reset_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ReceiptNumberResetStore', () {
    test('memakai default saat SharedPreferences kosong', () async {
      SharedPreferences.setMockInitialValues(<String, String>{});
      final settings = await const ReceiptNumberResetStore().load();
      expect(settings, ReceiptResetSettings.defaults);
    });

    test('menyimpan dan memuat mode, nilai awal, dan periode reset', () async {
      SharedPreferences.setMockInitialValues(<String, String>{});
      const store = ReceiptNumberResetStore();
      const settings = ReceiptResetSettings(
        mode: ReceiptResetMode.monthly,
        startNumber: '000100',
        lastResetDate: '2026-12-01',
        lastResetMonth: '202612',
      );

      await store.save(settings);
      expect(await store.load(), settings);
    });

    test('nilai kosong di SharedPreferences jatuh ke default', () async {
      SharedPreferences.setMockInitialValues(<String, String>{
        'receipt_reset_mode': '',
        'receipt_reset_start': '',
        'receipt_reset_last_date': '   ',
        'receipt_reset_last_month': 'bukan-bulan',
      });

      final settings = await const ReceiptNumberResetStore().load();
      expect(settings, ReceiptResetSettings.defaults);
    });
  });
}