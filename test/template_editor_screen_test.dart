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

  testWidgets('memuat template, menambah, dan menghapus elemen', (tester) async {
    final db = await seededDatabase();

    await tester.pumpWidget(
      MaterialApp(home: TemplateEditorScreen(database: Future.value(db))),
    );
    await tester.pumpAndSettle();

    expect(find.text('Edit Template'), findsOneWidget);
    expect(find.textContaining('Text: {{storeName}}'), findsOneWidget);

    await tester.tap(find.text('Tambah'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Teks').last);
    await tester.pumpAndSettle();

    expect(find.textContaining('Text: (kosong)'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.delete_outline).first);
    await tester.pumpAndSettle();

    expect(find.textContaining('Text: {{storeName}}'), findsNothing);
  });

  testWidgets('menyimpan perubahan ke template aktif', (tester) async {
    final db = await seededDatabase();
    final repository = ReceiptTemplateRepository(db);

    await tester.pumpWidget(
      MaterialApp(home: TemplateEditorScreen(database: Future.value(db))),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Tambah'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Teks').last);
    await tester.pumpAndSettle();

    await tester.tap(find.textContaining('Text: (kosong)'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Baru');
    await tester.tap(find.text('Simpan'));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.check));
    await tester.pumpAndSettle();

    expect(find.text('Template disimpan.'), findsOneWidget);

    final records = await repository.getAllTemplates();
    final active = records.firstWhere((record) => record.isActive);
    expect(active.template.elements, hasLength(17));
    expect(active.template.elements.last.content, 'Baru');
  });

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