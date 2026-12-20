import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:struk_bensin_eceran/widgets/placeholder_picker.dart';

void main() {
  const canonicalPlaceholders = [
    '{{storeName}}',
    '{{storeAddress}}',
    '{{storePhone}}',
    '{{dateTime}}',
    '{{receiptNo}}',
    '{{pump}}',
    '{{grade}}',
    '{{volume}}',
    '{{unitPrice}}',
    '{{amount}}',
    '{{total}}',
    '{{vehicle}}',
    '{{operator}}',
  ];

  const aliasPlaceholders = [
    '{{table}}',
    '{{cashier}}',
    '{{customer}}',
  ];

  testWidgets('PlaceholderPicker menampilkan chip kanonik dan alias',
      (tester) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: PlaceholderPicker(controller: controller),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    for (final placeholder in canonicalPlaceholders) {
      expect(
        find.widgetWithText(ActionChip, placeholder),
        findsOneWidget,
        reason: 'chip kanonik $placeholder hilang',
      );
    }

    expect(find.text('Alias'), findsOneWidget);
    for (final placeholder in aliasPlaceholders) {
      expect(
        find.widgetWithText(ActionChip, placeholder),
        findsOneWidget,
        reason: 'chip alias $placeholder hilang',
      );
    }
  });

  for (final alias in aliasPlaceholders) {
    testWidgets('tap alias $alias menyisipkan token', (tester) async {
      final controller = TextEditingController(text: 'Nama: ');
      controller.selection = TextSelection.collapsed(offset: controller.text.length);
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: PlaceholderPicker(controller: controller),
            ),
          ),
        ),
      );

      await tester.tap(find.widgetWithText(ActionChip, alias));
      await tester.pump();

      expect(controller.text, 'Nama: $alias');
    });
  }
}