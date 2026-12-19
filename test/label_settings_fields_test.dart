import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:struk_bensin_eceran/models/user_labels.dart';
import 'package:struk_bensin_eceran/widgets/label_settings_fields.dart';

void main() {
  testWidgets('LabelSettingsFields menampilkan label default dan kustom',
      (tester) async {
    final defaultLabels = const UserLabels();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LabelSettingsFields(
            initialLabels: defaultLabels,
            onChanged: (_) {},
          ),
        ),
      ),
    );

    final fields = tester.widgetList<TextField>(find.byType(TextField)).toList();
    expect(fields, hasLength(3));
    expect(fields[0].controller?.text, 'Pompa/Meja');
    expect(fields[1].controller?.text, 'Operator/Kasir');
    expect(fields[2].controller?.text, 'Nopol/Pembeli');
    expect(find.text('Label Pompa/Meja'), findsOneWidget);
    expect(find.text('Label Operator/Kasir'), findsOneWidget);
    expect(find.text('Label Nopol/Pembeli'), findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: LabelSettingsFields(
            initialLabels: const UserLabels(
              pump: 'Meja Kasir',
              operator: 'Kasir',
              vehicle: 'Pembeli',
            ),
            onChanged: (_) {},
          ),
        ),
      ),
    );

    final customFields =
        tester.widgetList<TextField>(find.byType(TextField)).toList();
    expect(customFields[0].controller?.text, 'Meja Kasir');
    expect(customFields[1].controller?.text, 'Kasir');
    expect(customFields[2].controller?.text, 'Pembeli');
  });
}