import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:struk_bensin_eceran/models/receipt_template.dart';
import 'package:struk_bensin_eceran/screens/preview_screen.dart';
import 'package:struk_bensin_eceran/screens/template_editor_screen.dart';
import 'package:struk_bensin_eceran/services/default_receipt_template.dart';
import 'package:struk_bensin_eceran/services/receipt_template_repository.dart';

import 'database_test_utils.dart';

void main() {
  setUpAll(sqfliteFfiInit);

  late Directory testDirectory;
  late Database testDatabase;

  setUpAll(() async {
    testDirectory = await Directory.systemTemp.createTemp('template_editor_screen_');
    testDatabase = await openV2Database(testDirectory.path);

    final repository = ReceiptTemplateRepository(testDatabase);
    final template = defaultReceiptTemplate({
      'storeName': 'SPBU CONTOH',
      'storeAddress': 'Jl. Contoh 1',
      'storePhone': '081234567890',
    });
    final id = await repository.insertTemplate('Default', template);
    await repository.setActiveTemplate(id);
  });

  tearDownAll(() async {
    await testDatabase.close();
    if (testDirectory.existsSync()) {
      await testDirectory.delete(recursive: true);
    }
  });

  testWidgets(
    'memuat template, menambah, dan menghapus elemen',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: TemplateEditorScreen(database: Future.value(testDatabase)),
        ),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(seconds: 2)),
      );
      await tester.pumpAndSettle();

      expect(find.text('Edit Template'), findsOneWidget);
      expect(find.textContaining('Text: {{storeName}}'), findsOneWidget);

      await tester.tap(find.text('Tambah'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Teks').last);
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.textContaining('Text: (kosong)'),
        200,
      );

      expect(find.textContaining('Text: (kosong)'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.delete_outline).first);
      await tester.pumpAndSettle();

      expect(find.textContaining('Text: {{storeName}}'), findsNothing);
    },
    timeout: const Timeout(Duration(seconds: 30)),
  );

  testWidgets(
    'menyimpan perubahan ke template aktif',
    (tester) async {
      final repository = ReceiptTemplateRepository(testDatabase);

      await tester.pumpWidget(
        MaterialApp(
          home: TemplateEditorScreen(database: Future.value(testDatabase)),
        ),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(seconds: 2)),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Tambah'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Teks').last);
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.textContaining('Text: (kosong)'),
        200,
      );

      await tester.tap(find.textContaining('Text: (kosong)'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'Baru');
      final editableBefore = find
          .byType(EditableText)
          .evaluate()
          .map((element) => (element.widget as EditableText).controller.text)
          .toList();
      debugPrint('editable before save: $editableBefore');
      debugPrint(
        'filled buttons: '
        '${find.byType(FilledButton).evaluate().map((element) { final button = element.widget as FilledButton; final child = button.child; return child is Text ? child.data : null; }).toList()}',
      );
      debugPrint('simpan texts: ${find.text('Simpan').evaluate().length}');
      await tester.ensureVisible(find.widgetWithText(FilledButton, 'Simpan'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Simpan'));
      await tester.pumpAndSettle();
      debugPrint('after save: batal=${find.text('Batal').evaluate().length}');
      await tester.scrollUntilVisible(
        find.textContaining('Text: Baru'),
        200,
      );
      final textsAfterSave = find
          .byType(Text)
          .evaluate()
          .map((element) => (element.widget as Text).data)
          .where((data) => data != null && data.toString().contains('Text:'))
          .toList();
      debugPrint('texts after save: $textsAfterSave');
      expect(find.textContaining('Text: Baru'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.check));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(seconds: 2)),
      );
      await tester.pumpAndSettle();

      final records =
          await tester.runAsync(() => repository.getAllTemplates());
      if (records == null) fail('Gagal membaca database test');
      final active = records.firstWhere((record) => record.isActive);
      expect(active.template.elements, hasLength(17));
      expect(active.template.elements.last.content, 'Baru');
    },
    timeout: const Timeout(Duration(seconds: 30)),
  );

  testWidgets('PreviewScreen menampilkan teks dan placeholder QR', (tester) async {
    const template = ReceiptTemplate(
      elements: [
        TextElement('Halo'),
        QrCodeElement('ABC123'),
        SpacerElement('2'),
      ],
    );

    await tester.pumpWidget(
      const MaterialApp(home: PreviewScreen(template: template)),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Halo'), findsOneWidget);
    expect(find.textContaining('[QR: ABC123]'), findsOneWidget);
  });
}
