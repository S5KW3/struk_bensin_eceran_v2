import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:struk_bensin_eceran/models/receipt_reset_settings.dart';
import 'package:struk_bensin_eceran/screens/receipt_number_screen.dart';
import 'package:struk_bensin_eceran/services/receipt_number_reset_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Nomor Resi menyimpan mode dan nilai awal', (tester) async {
    SharedPreferences.setMockInitialValues(<String, String>{});
    String? savedLast;

    await tester.pumpWidget(
      MaterialApp(
        home: ReceiptNumberScreen(
          loadLastNumber: () async => '000050',
          setLastReceiptNumber: (value) async => savedLast = value,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Nomor berikutnya: 000051'), findsOneWidget);

    await tester.tap(find.text('Tidak pernah (naik terus)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reset tiap hari'));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField), '000100');
    await tester.tap(find.widgetWithText(FilledButton, 'Simpan Pengaturan'));
    await tester.pumpAndSettle();

    final settings = await const ReceiptNumberResetStore().load();
    expect(settings.mode, ReceiptResetMode.daily);
    expect(settings.startNumber, '000100');
    expect(savedLast, '000099');
    expect(find.text('Nomor berikutnya: 000100'), findsOneWidget);
  });

  testWidgets('Nomor Resi menandai reset sekarang dan memperbarui periode', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues(<String, String>{
      'receipt_reset_mode': 'daily',
      'receipt_reset_start': '000100',
      'receipt_reset_last_date': '2026-12-01',
      'receipt_reset_last_month': '202612',
    });
    final savedLasts = <String>[];

    await tester.pumpWidget(
      MaterialApp(
        home: ReceiptNumberScreen(
          loadLastNumber: () async => '000050',
          setLastReceiptNumber: (value) async => savedLasts.add(value),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Nomor berikutnya: 000100'), findsOneWidget);

    await tester.ensureVisible(find.text('Reset sekarang').first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Reset sekarang').first);
        await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Reset sekarang'));
    await tester.pumpAndSettle();

    expect(savedLasts, contains('000099'));
    final settings = await const ReceiptNumberResetStore().load();
    expect(settings.mode, ReceiptResetMode.daily);
    expect(settings.startNumber, '000100');
    expect(settings.lastResetDate, ReceiptResetSettings.dateKey(DateTime.now()));
    expect(find.text('Nomor berikutnya: 000100'), findsOneWidget);
  });
}