import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:struk_bensin_eceran/widgets/checkout_actions.dart';

void main() {
  testWidgets('tombol aksi tidak terpotong di lebar 360 dengan skala 150%',
      (tester) async {
    tester.view.physicalSize = const Size(360, 5000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(textScaler: TextScaler.linear(1.5)),
          child: Scaffold(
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
      ),
    );
    await tester.pump();

    final cases = <Map<String, Object>>[
      {'key': const Key('preview'), 'label': 'Preview'},
      {'key': const Key('save-only'), 'label': 'Simpan saja'},
      {'key': const Key('print'), 'label': 'Cetak'},
    ];
    final previewButton = tester.getSize(find.byKey(const Key('preview')));
    expect(
      previewButton.width,
      greaterThanOrEqualTo(105),
      reason: 'Preview perlu ruang label pada layar 360 dengan skala 150%',
    );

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
