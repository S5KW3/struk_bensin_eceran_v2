import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:struk_bensin_eceran/screens/settings_hub_screen.dart';

void main() {
  testWidgets('SettingsHubScreen menampilkan delapan kartu dan membuka target', (
    tester,
  ) async {
    final opened = <SettingsHubTarget>[];
    await tester.pumpWidget(
      MaterialApp(
        home: SettingsHubScreen(
          onOpen: opened.add,
        ),
      ),
    );

    for (final label in const [
      'Produk',
      'Toko',
      'Printer',
      'Template Struk',
      'Database',
      'Daftar Utang',
      'Nomor Resi',
      'Setelan',
    ]) {
      expect(find.text(label), findsOneWidget, reason: 'kartu $label');
    }

    expect(find.byTooltip('Kembali'), findsOneWidget);

    for (final target in SettingsHubTarget.values) {
      final label = switch (target) {
        SettingsHubTarget.product => 'Produk',
        SettingsHubTarget.store => 'Toko',
        SettingsHubTarget.printer => 'Printer',
        SettingsHubTarget.templates => 'Template Struk',
        SettingsHubTarget.database => 'Database',
        SettingsHubTarget.debts => 'Daftar Utang',
        SettingsHubTarget.receiptNumber => 'Nomor Resi',
        SettingsHubTarget.settings => 'Setelan',
      };
      await tester.ensureVisible(find.text(label));
      await tester.tap(find.text(label), warnIfMissed: false);
      await tester.pumpAndSettle();
    }

    expect(
      opened,
      [
        SettingsHubTarget.product,
        SettingsHubTarget.store,
        SettingsHubTarget.printer,
        SettingsHubTarget.templates,
        SettingsHubTarget.database,
        SettingsHubTarget.debts,
        SettingsHubTarget.receiptNumber,
        SettingsHubTarget.settings,
      ],
    );
  });
}