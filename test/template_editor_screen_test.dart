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
      await tester.tap(find.text('Baris 1 kolom'));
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
                    final imageTile = find.text('Gambar / Logo');
                    await tester.pumpAndSettle();
                    await tester.tap(imageTile);
                    await tester.pumpAndSettle();

              expect(fake.pickCount, 1);
      },
      timeout: const Timeout(Duration(seconds: 30)),
    );

    testWidgets('menu tambah elemen menampilkan semua opsi', (tester) async {
      tester.view.physicalSize = const Size(800, 600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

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

      const titles = [
        'Baris 1 kolom',
        'Divider',
        'Spacer',
        'QR Code',
        'Gambar / Logo',
        'Baris 2 kolom berdampingan',
        'Baris 3 kolom berdampingan',
      ];
      for (final title in titles) {
        expect(find.text(title), findsOneWidget, reason: title);
        final rect = tester.getRect(find.text(title));
        expect(rect.left, greaterThanOrEqualTo(0));
        expect(rect.top, greaterThanOrEqualTo(0));
        expect(rect.right, lessThanOrEqualTo(800));
        expect(rect.bottom, lessThanOrEqualTo(600));
      }
    });

    testWidgets(
          'menu teks 2/3 kolom dan simpan state',
          (tester) async {
            tester.view.physicalSize = const Size(800, 1600);
            tester.view.devicePixelRatio = 1.0;
            addTearDown(tester.view.reset);

            await tester.pumpWidget(
              MaterialApp(
                home: TemplateEditorScreen(
                  database: Future.value(testDatabase),
                ),
              ),
            );
            await tester.runAsync(
              () => Future<void>.delayed(const Duration(seconds: 2)),
            );
            await tester.pumpAndSettle();

            await tester.tap(find.text('Tambah'));
            await tester.pumpAndSettle();

            final tile2 = find.text('Baris 2 kolom berdampingan');
            await tester.pumpAndSettle();
            await tester.tap(tile2);
            await tester.pumpAndSettle();

            expect(find.text('Teks 2 Kolom'), findsOneWidget);
            await tester.enterText(find.byType(TextField).at(0), 'Busa');
            await tester.enterText(find.byType(TextField).at(1), '10.000');
            await tester.ensureVisible(
              find.widgetWithText(FilledButton, 'Simpan'),
            );
            await tester.pumpAndSettle();
            await tester.tap(find.widgetWithText(FilledButton, 'Simpan'));
            await tester.pumpAndSettle();

            await tester.scrollUntilVisible(
              find.textContaining('Busa | 10.000'),
              300,
            );
            expect(find.textContaining('Busa | 10.000'), findsOneWidget);

            await tester.tap(find.text('Tambah'));
            await tester.pumpAndSettle();
            final tile3 = find.text('Baris 3 kolom berdampingan');
            await tester.pumpAndSettle();
            await tester.tap(tile3);
            await tester.pumpAndSettle();

            expect(find.text('Teks 3 Kolom'), findsOneWidget);
            await tester.enterText(find.byType(TextField).at(0), 'Bensin');
            await tester.enterText(find.byType(TextField).at(1), 'Aditif');
            await tester.enterText(find.byType(TextField).at(2), '1.000');
            await tester.ensureVisible(find.widgetWithText(FilledButton, 'Simpan'));
            await tester.tap(find.widgetWithText(FilledButton, 'Simpan'));
            await tester.pumpAndSettle();

            await tester.scrollUntilVisible(
              find.textContaining('Bensin | Aditif | 1.000'),
              300,
            );
            expect(
              find.textContaining('Bensin | Aditif | 1.000'),
              findsOneWidget,
            );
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
      await tester.tap(find.text('Baris 1 kolom'));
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
      expect(active.template.elements, hasLength(16));
      expect(active.template.elements.last.content, 'Baru');
    },
    timeout: const Timeout(Duration(seconds: 30)),
  );

  testWidgets('menu tambah elemen memuat Tanda Tangan', (tester) async {
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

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

    expect(find.text('Tanda Tangan'), findsOneWidget);
  });

  testWidgets('menambah dan mengedit tanda tangan', (tester) async {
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
    await tester.tap(find.text('Tanda Tangan'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Signature: Tanda Tangan'), findsOneWidget);

    await tester.tap(find.textContaining('Signature: Tanda Tangan'));
    await tester.pumpAndSettle();
    expect(find.text('Edit Tanda Tangan'), findsOneWidget);

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Tanda Tangan Utang');
    await tester.enterText(fields.at(1), 'Pelanggan');
    await tester.tap(find.text('Hanya tampil belum lunas'));
    await tester.pumpAndSettle();
    await tester.enterText(fields.at(2), '20');

    await tester.tap(find.text('Rata'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tengah'));
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.widgetWithText(FilledButton, 'Simpan'));
    await tester.tap(find.widgetWithText(FilledButton, 'Simpan'));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('Signature: Tanda Tangan Utang • Pelanggan'),
      findsOneWidget,
    );

    await tester.tap(find.byIcon(Icons.check));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(seconds: 2)),
    );
    await tester.pumpAndSettle();

    final records = await tester.runAsync(() => repository.getAllTemplates());
    if (records == null) fail('Gagal membaca database test');
    final active = records.firstWhere((record) => record.isActive);
    final signature =
        active.template.elements.whereType<SignatureLineElement>().last;
    expect(signature.label, 'Tanda Tangan Utang');
    expect(signature.subtitle, 'Pelanggan');
    expect(signature.showOnlyWhenUnpaid, isTrue);
    expect(signature.width, 20);
    expect(signature.align, ReceiptAlign.center);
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
