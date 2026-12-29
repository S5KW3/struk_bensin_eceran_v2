import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:struk_bensin_eceran/screens/about_settings_screen.dart';
import 'package:struk_bensin_eceran/services/build_info.dart';

void main() {
  testWidgets('AboutSettingsScreen menampilkan badge BETA dan hint versi beta',
      (tester) async {
    const buildInfo = BuildInfo(
      version: '1.1.0-beta',
      buildNumber: '3',
      commit: 'abcdef1',
      date: '2026-12-28',
    );

    await tester.pumpWidget(
      const MaterialApp(
        home: AboutSettingsScreen(buildInfo: buildInfo),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('BETA'), findsOneWidget);
    expect(
      find.text(
        'Versi Beta — fitur dapat berubah. Laporkan bug ke pengembang.',
      ),
      findsOneWidget,
    );
    expect(find.text('1.1.0-beta'), findsOneWidget);
        expect(find.textContaining('abankPOS'), findsOneWidget);
        expect(find.textContaining('Struk Bensin Eceran'), findsNothing);
      });
}