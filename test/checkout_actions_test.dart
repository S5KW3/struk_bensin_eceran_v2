import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:struk_bensin_eceran/widgets/checkout_actions.dart';

void main() {
  testWidgets('tombol aksi tidak terpotong di lebar 360 dengan skala 130%',
        (tester) async {
      tester.view.physicalSize = const Size(360, 5000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(1.3),
            ),
            child: child!,
          ),
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 360,
                child: CheckoutActions(
                  enabled: true,
                  busy: false,
                  onPreview: () {},
                  onSave: () {},
                  onPrint: () {},
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

    final cases = <Map<String, Object>>[
      {'key': const Key('preview'), 'label': 'Preview'},
      {'key': const Key('save-only'), 'label': 'Simpan saja'},
      {'key': const Key('print'), 'label': 'Cetak'},
    ];
    for (final testCase in cases) {
      final button = tester.getSize(find.byKey(testCase['key'] as Key));
      final label = tester.getSize(find.text(testCase['label'] as String));
      expect(
        button.width,
        greaterThanOrEqualTo(label.width + 24),
        reason:
            '${testCase['label']} terpotong: tombol ${button.width}, '
            'label ${label.width}',
      );
    }
  });
}