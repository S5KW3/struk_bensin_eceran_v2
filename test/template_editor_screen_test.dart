import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:struk_bensin_eceran/data/database_helper.dart';
import 'package:struk_bensin_eceran/models/receipt_template.dart';
import 'package:struk_bensin_eceran/screens/preview_screen.dart';
import 'package:struk_bensin_eceran/screens/template_editor_screen.dart';
import 'package:struk_bensin_eceran/services/receipt_template_repository.dart';

import 'database_test_utils.dart';

void main() {
  setUpAll(sqfliteFfiInit);

  Future<Database> seededDatabase() async {
    final directory = await Directory.systemTemp.createTemp('template_editor_screen_');
    final db = await openV2Database(directory.path);
    addTearDown(() async {
      await db.close();
      if (directory.existsSync()) {
        await directory.delete(recursive: true);
      }
    });
    await DatabaseHelper.seedDefaultTemplateIfEmpty(db);
    return db;
  }

  testWidgets(
    'memuat template, menambah, dan menghapus elemen',
    (tester) async {
      print('stage: seed');
      final db = await seededDatabase();
      print('stage: db ready');

      await tester.pumpWidget(
        MaterialApp(home: TemplateEditorScreen(database: Future.value(db))),
      );
      print('stage: pumped');
      await tester.pumpAndSettle(const Duration(seconds: 10));
      print('stage: loaded');

      expect(find.text('Edit Template'), findsOneWidget);
      expect(find.textContaining('Text: {{storeName}}'), findsOneWidget);

      await tester.tap(find.text('Tambah'));
      print('stage: add sheet opened');
      await tester.pumpAndSettle(const Duration(seconds: 10));
      print('stage: add sheet settled');

      await tester.tap(find.text('Teks').last);
      print('stage: text sheet opened');
      await tester.pumpAndSettle(const Duration(seconds: 10));
      print('stage: text sheet settled');

      expect(find.textContaining('Text: (kosong)'), findsOneWidget);

      await tester.tap(find.byIcon(Icons.delete_outline).first);
      print('stage: delete tapped');
      await tester.pumpAndSettle(const Duration(seconds: 10));
      print('stage: delete settled');

      expect(find.textContaining('Text: {{storeName}}'), findsNothing);
    },
    timeout: const Duration(seconds: 60),
  );

  testWidgets(
    'menyimpan perubahan ke template aktif',
    (tester) async {
      print('stage: seed save');
      final db = await seededDatabase();
      final repository = ReceiptTemplateRepository(db);
      print('stage: db ready save');

      await tester.pumpWidget(
        MaterialApp(home: TemplateEditorScreen(database: Future.value(db))),
      );
      print('stage: pumped save');
      await tester.pumpAndSettle(const Duration(seconds: 10));
      print('stage: loaded save');

      await tester.tap(find.text('Tambah'));
      print('stage: add sheet opened save');
      await tester.pumpAndSettle(const Duration(seconds: 10));
      print('stage: add sheet settled save');

      await tester.tap(find.text('Teks').last);
      print('stage: text sheet opened save');
      await tester.pumpAndSettle(const Duration(seconds: 10));
      print('stage: text sheet settled save');

      await tester.tap(find.textContaining('Text: (kosong)'));
      print('stage: edit sheet opened save');
      await tester.pumpAndSettle(const Duration(seconds: 10));
      print('stage: edit sheet settled save');

      await tester.enterText(find.byType(TextField).first, 'Baru');
      print('stage: text entered save');
      await tester.tap(find.text('Simpan'));
      print('stage: sheet save tapped');
      await tester.pumpAndSettle(const Duration(seconds: 10));
      print('stage: sheet save settled');

      await tester.tap(find.byIcon(Icons.check));
      print('stage: appbar save tapped');
      await tester.pumpAndSettle(const Duration(seconds: 10));
      print('stage: appbar save settled');

      expect(find.text('Template disimpan.'), findsOneWidget);

      final records = await repository.getAllTemplates();
      final active = records.firstWhere((record) => record.isActive);
      expect(active.template.elements, hasLength(17));
      expect(active.template.elements.last.content, 'Baru');
    },
    timeout: const Duration(seconds: 60),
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