import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:struk_bensin_eceran/models/receipt_template.dart';
import 'package:struk_bensin_eceran/screens/preview_screen.dart';
import 'package:struk_bensin_eceran/screens/template_editor_screen.dart';
import 'package:struk_bensin_eceran/services/default_receipt_template.dart';
import 'package:struk_bensin_eceran/services/logo_image_store.dart';
import 'package:struk_bensin_eceran/services/receipt_template_repository.dart';

import 'database_test_utils.dart';

class _FakeLogoImageStore implements LogoImageStore {
  _FakeLogoImageStore();

  int pickCount = 0;

  @override
  Future<ImageElement?> pickImage() async {
    pickCount++;
    return null;
  }
}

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
      'tombol gambar memanggil pemilih galeri',
      (tester) async {
        final fake = _FakeLogoImageStore();

        await tester.pumpWidget(
          MaterialApp(
            home: TemplateEditorScreen(
              database: Future.value(testDatabase),
              imageStore: fake,
            ),
          ),
        );
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(seconds: 2)),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Tambah'));
              await tester.pumpAndSettle();
              expect(find.text('Tambah Elemen'), findsOneWidget);
                    final imageTile = find.widgetWithText(ListTile, 'Gambar / Logo');
                    await tester.ensureVisible(imageTile);
                    await tester.pumpAndSettle();
                    await tester.tap(imageTile);
                    await tester.pumpAndSettle();

              expect(fake.pickCount, 1);
      },
      timeout: const Timeout(Duration(seconds: 30)),
    );

    testWidgets(
      'menyimpan perubahan ke template aktif',
    (tester) async {
      tester.view.physicalSize = const Size(1200, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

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
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Simpan'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.textContaining('Text: Baru'),
        200,
      );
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

  testWidgets('templateId menyimpan ke template nonaktif dan tidak mengubah aktif', (tester) async {
    tester.view.physicalSize = const Size(1200, 2400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final repository = ReceiptTemplateRepository(testDatabase);
    const template = ReceiptTemplate(
      elements: [TextElement('grosir')],
    );
    final id = await repository.insertTemplate('Struk Grosir', template);

    await tester.pumpWidget(
      MaterialApp(
        home: TemplateEditorScreen(
          database: Future.value(testDatabase),
          templateId: id,
        ),
      ),
    );
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(seconds: 2)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Edit: Struk Grosir'), findsOneWidget);
    await tester.tap(find.textContaining('Text: grosir'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'grosir baru');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Simpan'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Text: grosir baru'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.check));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(seconds: 2)),
    );
    await tester.pumpAndSettle();

    final records = await tester.runAsync(() => repository.getAllTemplates());
    if (records == null) fail('Gagal membaca database test');
    final edited = records.singleWhere((record) => record.id == id);
    final active = records.firstWhere((record) => record.isActive);
    expect(edited.template.elements.single.content, 'grosir baru');
    expect(active.name, 'Default');
    expect(active.template.elements.single.content, '{{storeName}}');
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
