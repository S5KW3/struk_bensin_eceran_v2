import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:struk_bensin_eceran/models/receipt_template.dart';
import 'package:struk_bensin_eceran/screens/template_list_screen.dart';
import 'package:struk_bensin_eceran/services/receipt_template_repository.dart';


void main() {
  late FakeTemplateRepository fakeRepository;
  late int otherId;

  setUp(() {
    fakeRepository = FakeTemplateRepository();
    otherId = 2;
  });

  Future<void> pumpList(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(home: TemplateListScreen(repository: fakeRepository)),
    );
    await tester.pumpAndSettle();
  }

  Future<List<ReceiptTemplateRecord>> dbTemplates() async =>
      fakeRepository.snapshot();

  Future<ReceiptTemplate?> dbActive() async => fakeRepository.activeTemplate();

  Future<void> openMenu(WidgetTester tester, String name) async {
    await tester.tap(find.byTooltip('Opsi $name').first);
    await tester.pumpAndSettle();
  }

  Future<void> settleDatabase(WidgetTester tester) async {
    await tester.pumpAndSettle();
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

    final active = await dbActive();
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
    final record = (await dbTemplates()).firstWhere(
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
    final copy = (await dbTemplates()).firstWhere(
      (template) => template.name == 'Copy of Struk Grosir',
    );
    expect(copy.isActive, isFalse);
    expect(copy.template.elements.single.content, 'grosir');
    final active = await dbActive();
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
    expect(await dbTemplates(), hasLength(1));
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
    final created = (await dbTemplates()).firstWhere(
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
    final created = (await dbTemplates()).firstWhere(
      (template) => template.name == 'Copy of Default',
    );
    expect(created.isActive, isFalse);
    expect(created.template.elements, isNotEmpty);
  });

}

class FakeTemplateRepository implements TemplateRepository {
  final List<_FakeRecord> _records = [];
  int _nextId = 1;

  FakeTemplateRepository() {
    _add('Struk Mini', _template('mini'), isActive: true);
    _add('Struk Grosir', _template('grosir'), isActive: false);
  }

  void _add(String name, ReceiptTemplate template, {bool isActive = false}) {
    _records.add(
      _FakeRecord(
        id: _nextId++,
        name: name,
        template: template,
        isActive: isActive,
      ),
    );
  }

  List<ReceiptTemplateRecord> snapshot() {
    final sorted = [..._records]..sort((a, b) => a.id.compareTo(b.id));
    return sorted.map((record) => record.toRecord()).toList();
  }

  ReceiptTemplate? activeTemplate() {
    for (final record in _records) {
      if (record.isActive) return record.template;
    }
    return null;
  }

  _FakeRecord? _byId(int id) {
    for (final record in _records) {
      if (record.id == id) return record;
    }
    return null;
  }

  @override
  Future<ReceiptTemplate?> getActiveTemplate() async => activeTemplate();

  @override
  Future<int> insertTemplate(String name, ReceiptTemplate template) async {
    _add(name, template);
    return _nextId - 1;
  }

  @override
  Future<void> setActiveTemplate(int id) async {
    final target = _byId(id);
    if (target == null) throw StateError('Template tidak ditemukan: $id');
    for (final record in _records) {
      record.isActive = record.id == id;
    }
  }

  @override
  Future<List<ReceiptTemplateRecord>> getAllTemplates() async => snapshot();

  @override
  Future<void> deleteTemplate(int id) async {
    final index = _records.indexWhere((record) => record.id == id);
    if (index < 0) throw StateError('Template tidak ditemukan: $id');
    if (_records[index].isActive) {
      throw StateError('Tidak dapat menghapus template aktif.');
    }
    _records.removeAt(index);
  }

  @override
  Future<void> renameTemplate(int id, String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) throw const FormatException('Nama template tidak boleh kosong.');
    final record = _byId(id);
    if (record == null) throw StateError('Template tidak ditemukan: $id');
    record.name = trimmed;
  }
}

class _FakeRecord {
  _FakeRecord({
    required this.id,
    required this.name,
    required this.template,
    required this.isActive,
  });

  int id;
  String name;
  ReceiptTemplate template;
  bool isActive;

  ReceiptTemplateRecord toRecord() => ReceiptTemplateRecord(
        id: id,
        name: name,
        template: template,
        isActive: isActive,
        createdAt: DateTime.utc(2026),
        updatedAt: DateTime.utc(2026),
      );
}

ReceiptTemplate _template(String content) {
  return ReceiptTemplate(elements: [TextElement(content)]);
}
