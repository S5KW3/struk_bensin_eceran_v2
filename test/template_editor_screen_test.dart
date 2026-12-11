import 'dart:async';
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

  Future<Database> seededDatabase() async {
    debugPrint('seed: temp');
    final directory = await Directory.systemTemp.createTemp('template_editor_screen_');
    debugPrint('seed: temp ready');
    final db = await openV2Database(directory.path);
    debugPrint('seed: v2 ready');
    addTearDown(() async {
      await db.close();
      if (directory.existsSync()) {
        await directory.delete(recursive: true);
      }
    });
    final repository = ReceiptTemplateRepository(db);
    final template = defaultReceiptTemplate({
      'storeName': 'SPBU CONTOH',
      'storeAddress': 'Jl. Contoh 1',
      'storePhone': '081234567890',
    });
    debugPrint('seed: repo ready');
    final id = await repository.insertTemplate('Default', template);
    debugPrint('seed: inserted');
    await repository.setActiveTemplate(id);
    debugPrint('seed: active');
    return db;
  }

  testWidgets(
    'memuat template, menambah, dan menghapus elemen',
    (tester) async {
      debugPrint('stage: seed');
            final watchdog = Timer(const Duration(seconds: 45), () => fail('test watchdog'));
            addTearDown(watchdog.cancel);
            final db = await seededDatabase();
      debugPrint('stage: db ready');

      await tester.pumpWidget(
              MaterialApp(
                home: TemplateEditorScreen(database: Future.value(db)),
              ),
            );
      debugPrint('stage: pumped');
      await tester.pumpAndSettle();
      debugPrint('stage: loaded');

      expect(find.text('Edit Template'), findsOneWidget);
      expect(find.textContaining('Text: {{storeName}}'), findsOneWidget);

      await tester.tap(find.text('Tambah'));
      debugPrint('stage: add sheet opened');
      await tester.pumpAndSettle();
      debugPrint('stage: add sheet settled');

      await tester.tap(find.text('Teks').last);
      debugPrint('stage: text sheet opened');
      await tester.pumpAndSettle();
      debugPrint('stage: text sheet settled');

      expect(find.textContaining('Text: (kosong)'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.delete_outline).first);
      debugPrint('stage: delete tapped');
      await tester.pumpAndSettle();
      debugPrint('stage: delete settled');

      expect(find.textContaining('Text: {{storeName}}'), findsNothing);
    },
    timeout: const Timeout(Duration(seconds: 30)),
  );

  testWidgets(
    'menyimpan perubahan ke template aktif',
    (tester) async {
      debugPrint('stage: seed save');
      final db = await seededDatabase();
      final watchdog = Timer(const Duration(seconds: 45), () => fail('test watchdog'));
      addTearDown(watchdog.cancel);
      final repository = ReceiptTemplateRepository(db);
      debugPrint('stage: db ready save');

      await tester.pumpWidget(
              MaterialApp(
                home: TemplateEditorScreen(database: Future.value(db)),
              ),
            );
      debugPrint('stage: pumped save');
      await tester.pumpAndSettle();
      debugPrint('stage: loaded save');

      await tester.tap(find.text('Tambah'));
      debugPrint('stage: add sheet opened save');
      await tester.pumpAndSettle();
      debugPrint('stage: add sheet settled save');

      await tester.tap(find.text('Teks').last);
      debugPrint('stage: text sheet opened save');
      await tester.pumpAndSettle();
      debugPrint('stage: text sheet settled save');

      await tester.tap(find.textContaining('Text: (kosong)'));
      debugPrint('stage: edit sheet opened save');
      await tester.pumpAndSettle();
      debugPrint('stage: edit sheet settled save');

      await tester.enterText(find.byType(TextField).first, 'Baru');
      debugPrint('stage: text entered save');
      await tester.tap(find.text('Simpan'));
      debugPrint('stage: sheet save tapped');
      await tester.pumpAndSettle();
      debugPrint('stage: sheet save settled');

      await tester.tap(find.byIcon(Icons.check));
      debugPrint('stage: appbar save tapped');
      await tester.pumpAndSettle();
      debugPrint('stage: appbar save settled');

      expect(find.text('Template disimpan.'), findsOneWidget);

      final records = await repository.getAllTemplates();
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