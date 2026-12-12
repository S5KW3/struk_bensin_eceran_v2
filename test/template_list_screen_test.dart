import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:struk_bensin_eceran/models/receipt_template.dart';
import 'package:struk_bensin_eceran/screens/template_list_screen.dart';
import 'package:struk_bensin_eceran/services/receipt_template_repository.dart';

import 'database_test_utils.dart';

void main() {
  setUpAll(sqfliteFfiInit);

  late Directory directory;
  late Database db;
  late ReceiptTemplateRepository repository;
  late int activeId;
  late int otherId;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('template_list_screen_');
    db = await openV2Database(directory.path);
    repository = ReceiptTemplateRepository(db);
    activeId = await repository.insertTemplate('Struk Mini', _template('mini'));
    await repository.setActiveTemplate(activeId);
    otherId = await repository.insertTemplate('Struk Grosir', _template('grosir'));
  });

  tearDown(() async {
    await db.close();
    if (directory.existsSync()) {
      await directory.delete(recursive: true);
    }
  });

  Future<void> pumpList(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(home: TemplateListScreen(database: Future.value(db))),
    );
    await tester.runAsync(
      () async {
        await Future<void>.delayed(const Duration(seconds: 2));
      },
    );
    await tester.pumpAndSettle();
  }

  Future<List<ReceiptTemplateRecord>> dbTemplates(
    WidgetTester tester,
  ) async {
    final records = await tester.runAsync(() => repository.getAllTemplates());
    if (records == null) fail('Gagal membaca database test');
    return records;
  }

  Future<ReceiptTemplate?> dbActive(WidgetTester tester) async {
    return tester.runAsync<ReceiptTemplate?>(() => repository.getActiveTemplate());
  }

  Future<void> openMenu(WidgetTester tester, String name) async {
    await tester.tap(find.byTooltip('Opsi $name').first);
    await tester.pumpAndSettle();
  }

  Future<void> settleDatabase(WidgetTester tester) async {
    await tester.runAsync(
      () async {
        await Future<void>.delayed(const Duration(seconds: 2));
      },
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
  }

  testWidgets('menampilkan semua template dan status aktif', (WidgetTester tester) async {
    await pumpList(tester);

    expect(find.text('Struk Mini'), findsOneWidget);
    expect(find.text('Struk Grosir'), findsOneWidget);
    expect(find.text('Aktif'), findsOneWidget);
  });

  testWidgets('menjadikan template lain sebagai aktif', (WidgetTester tester) async {
    await pumpList(tester);

    await openMenu(tester, 'Struk Grosir');
    await tester.tap(find.text('Jadikan Aktif').last);
    await settleDatabase(tester);

    final active = await dbActive(tester);
    expect(active?.elements.single.content, 'grosir');
    expect(find.text('Aktif'), findsOneWidget);
  });

  testWidgets('mengubah nama template', (WidgetTester tester) async {
    await pumpList(tester);

    await openMenu(tester, 'Struk Grosir');
    await tester.tap(find.text('Ganti Nama').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Struk Grosir Baru');
    await tester.tap(find.widgetWithText(FilledButton, 'Simpan').last);
    await settleDatabase(tester);

    expect(find.text('Struk Grosir Baru'), findsOneWidget);
    final record = (await dbTemplates(tester)).firstWhere(
      (template) => template.id == otherId,
    );
    expect(record.name, 'Struk Grosir Baru');
  });

  testWidgets('mengduplikat template menjadi nonaktif', (WidgetTester tester) async {
    await pumpList(tester);

    await openMenu(tester, 'Struk Grosir');
    await tester.tap(find.text('Duplikat').last);
    await settleDatabase(tester);

    await tester.scrollUntilVisible(
      find.text('Copy of Struk Grosir'),
      300,
    );
    expect(find.text('Copy of Struk Grosir'), findsOneWidget);
    final copy = (await dbTemplates(tester)).firstWhere(
      (template) => template.name == 'Copy of Struk Grosir',
    );
    expect(copy.isActive, isFalse);
    expect(copy.template.elements.single.content, 'grosir');
    final active = await dbActive(tester);
    expect(active?.elements.single.content, 'mini');
  });

  testWidgets('menghapus template nonaktif', (WidgetTester tester) async {
    await pumpList(tester);

    await openMenu(tester, 'Struk Grosir');
    await tester.tap(find.text('Hapus').last);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Hapus').last);
    await settleDatabase(tester);

    expect(find.text('Struk Grosir'), findsNothing);
    expect(await dbTemplates(tester), hasLength(1));
  });

  testWidgets('menonaktifkan aksi hapus untuk template aktif', (WidgetTester tester) async {
    await pumpList(tester);

    await openMenu(tester, 'Struk Mini');
    expect(find.text('Hapus (Aktif)'), findsOneWidget);
    expect(find.text('Hapus'), findsNothing);
  });

  testWidgets('FAB membuat template kosong baru', (WidgetTester tester) async {
    await pumpList(tester);

    await tester.tap(find.text('Tambah Template'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Template Kosong'));
    await settleDatabase(tester);

    await tester.scrollUntilVisible(find.text('Template Baru'), 300);
    expect(find.text('Template Baru'), findsOneWidget);
    final created = (await dbTemplates(tester)).firstWhere(
      (template) => template.name == 'Template Baru',
    );
    expect(created.isActive, isFalse);
    expect(created.template.elements, isEmpty);
  });

  testWidgets('FAB membuat salinan template default', (WidgetTester tester) async {
    await pumpList(tester);

    await tester.tap(find.text('Tambah Template'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Salin Template Default'));
    await settleDatabase(tester);

    await tester.scrollUntilVisible(find.text('Copy of Default'), 300);
    expect(find.text('Copy of Default'), findsOneWidget);
    final created = (await dbTemplates(tester)).firstWhere(
      (template) => template.name == 'Copy of Default',
    );
    expect(created.isActive, isFalse);
    expect(created.template.elements, isNotEmpty);
  });

  testWidgets('edit layout membuka editor dengan nama template', (WidgetTester tester) async {
    await pumpList(tester);

    await openMenu(tester, 'Struk Grosir');
    await tester.tap(find.text('Edit Layout').last);
    await settleDatabase(tester);

    expect(find.text('Edit: Struk Grosir'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(find.text('Struk Grosir'), findsOneWidget);
  });
}

ReceiptTemplate _template(String content) {
  return ReceiptTemplate(elements: [TextElement(content)]);
}