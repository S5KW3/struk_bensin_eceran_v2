import 'package:flutter_test/flutter_test.dart';
import 'package:struk_bensin_eceran/models/receipt_reset_settings.dart';
import 'package:struk_bensin_eceran/utils/receipt_no.dart';

void main() {
  group('ReceiptResetSettings', () {
    test('default tidak pernah reset dan mulai dari 000001', () {
      const settings = ReceiptResetSettings.defaults;
      expect(settings.mode, ReceiptResetMode.never);
      expect(settings.startNumber, '000001');
      expect(settings.lastResetDate, isNull);
      expect(settings.lastResetMonth, isNull);
      expect(settings.isEnabled, isFalse);
    });

    test('mode tidak pernah tidak mereset meski ganti hari/bulan', () {
      final settings = const ReceiptResetSettings(
        mode: ReceiptResetMode.never,
        startNumber: '000100',
        lastResetDate: '2026-12-01',
        lastResetMonth: '202612',
      );
      final tomorrow = DateTime(2026, 12, 24);
      expect(settings.needsReset(tomorrow), isFalse);

      final result = nextReceiptNumberFor(
        lastReceiptNo: '000050',
        settings: settings,
        now: tomorrow,
      );
      expect(result.number, '000051');
      expect(result.reset, isFalse);
    });

    test('mode harian reset sekali di tanggal baru', () {
      final settings = const ReceiptResetSettings(
        mode: ReceiptResetMode.daily,
        startNumber: '000100',
        lastResetDate: '2026-12-23',
      );
      final today = DateTime(2026, 12, 24);

      final result = nextReceiptNumberFor(
        lastReceiptNo: '000050',
        settings: settings,
        now: today,
      );
      expect(result.number, '000100');
      expect(result.reset, isTrue);
      expect(result.settings.lastResetDate, '2026-12-24');

      final nextAfterReset = nextReceiptNumberFor(
        lastReceiptNo: previousReceiptNumber(result.settings.startNumber),
        settings: result.settings,
        now: today,
      );
      expect(nextAfterReset.number, '000100');
      expect(nextAfterReset.reset, isFalse);
    });

    test('mode harian tidak mereset di hari yang sama', () {
      final settings = const ReceiptResetSettings(
        mode: ReceiptResetMode.daily,
        startNumber: '000100',
        lastResetDate: '2026-12-24',
      );
      final result = nextReceiptNumberFor(
        lastReceiptNo: '000050',
        settings: settings,
        now: DateTime(2026, 12, 24, 23, 59),
      );
      expect(result.number, '000051');
      expect(result.reset, isFalse);
    });

    test('mode bulanan reset saat berganti bulan', () {
      final settings = const ReceiptResetSettings(
        mode: ReceiptResetMode.monthly,
        startNumber: '000100',
        lastResetMonth: '202612',
      );
      final result = nextReceiptNumberFor(
        lastReceiptNo: '000050',
        settings: settings,
        now: DateTime(2027, 1, 1),
      );
      expect(result.number, '000100');
      expect(result.reset, isTrue);
      expect(result.settings.lastResetMonth, '202701');
    });

    test('mode bulanan tidak mereset di bulan yang sama', () {
      final settings = const ReceiptResetSettings(
        mode: ReceiptResetMode.monthly,
        startNumber: '000100',
        lastResetMonth: '202612',
      );
      final result = nextReceiptNumberFor(
        lastReceiptNo: '000050',
        settings: settings,
        now: DateTime(2026, 12, 31, 23, 59),
      );
      expect(result.number, '000051');
      expect(result.reset, isFalse);
    });

    test('nilai awal kustom dipakai setelah reset', () {
      final settings = const ReceiptResetSettings(
        mode: ReceiptResetMode.daily,
        startNumber: '000100',
      );
      final result = nextReceiptNumberFor(
        lastReceiptNo: '999999',
        settings: settings,
        now: DateTime(2026, 12, 24),
      );
      expect(result.number, '000100');
      expect(result.reset, isTrue);
    });

    test('serialisasi dan normalisasi nilai awal', () {
      final settings = const ReceiptResetSettings(
        mode: ReceiptResetMode.daily,
        startNumber: '100',
        lastResetDate: '2026-12-24',
        lastResetMonth: '202612',
      );
      final map = settings.toMap();
      final decoded = ReceiptResetSettings.fromMap(map);
      expect(decoded.mode, ReceiptResetMode.daily);
      expect(decoded.startNumber, '000100');
      expect(decoded.lastResetDate, '2026-12-24');
      expect(decoded.lastResetMonth, '202612');
    });

    test('nilai invalid jatuh ke default', () {
      final decoded = ReceiptResetSettings.fromMap(
        <String, String?>{
          'mode': 'yearly',
          'startNumber': 'bukan-angka',
          'lastResetDate': '2026-13-40',
          'lastResetMonth': '202613',
        },
      );
      expect(decoded.mode, ReceiptResetMode.never);
      expect(decoded.startNumber, '000001');
      expect(decoded.lastResetDate, isNull);
      expect(decoded.lastResetMonth, isNull);
    });
  });

  group('previousReceiptNumber', () {
    test('menurunkan nomor dan menjaga lebar minimal 6', () {
      expect(previousReceiptNumber('000100'), '000099');
      expect(previousReceiptNumber('000001'), '000000');
      expect(previousReceiptNumber('000000'), '000000');
      expect(previousReceiptNumber('ABC'), '000000');
    });
  });
}