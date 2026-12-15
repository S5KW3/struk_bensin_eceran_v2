import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:struk_bensin_eceran/models/receipt_template.dart';
import 'package:struk_bensin_eceran/services/receipt_template_repository.dart';
import 'package:struk_bensin_eceran/services/template_json.dart';
import 'package:struk_bensin_eceran/services/template_export_writer.dart';

class FakeTemplateRepository implements TemplateRepository {
  final List<ReceiptTemplateRecord> templates = <ReceiptTemplateRecord>[];
  int _nextId = 100;

  @override
  Future<ReceiptTemplate?> getActiveTemplate() async => null;

  @override
  Future<int> insertTemplate(String name, ReceiptTemplate template) async {
    final id = _nextId++;
    templates.add(
      ReceiptTemplateRecord(
        id: id,
        name: name,
        template: template,
        isActive: false,
        createdAt: DateTime.utc(2026, 1, 1),
        updatedAt: DateTime.utc(2026, 1, 1),
      ),
    );
    return id;
  }

  @override
  Future<void> setActiveTemplate(int id) async {}

  @override
  Future<List<ReceiptTemplateRecord>> getAllTemplates() async =>
      List<ReceiptTemplateRecord>.unmodifiable(templates);

  @override
  Future<void> deleteTemplate(int id) async {}

  @override
  Future<void> renameTemplate(int id, String name) async {}
}

ReceiptTemplateRecord _record(String name, ReceiptTemplate template) =>
    ReceiptTemplateRecord(
      id: templatesId++,
      name: name,
      template: template,
      isActive: false,
      createdAt: DateTime.utc(2026, 1, 1),
      updatedAt: DateTime.utc(2026, 1, 1),
    );

var templatesId = 1;

void main() {
  test('ekspor/impor memakai nama + isi template dan round-trip', () {
    const first = ReceiptTemplate(
      elements: [TextElement('Header')],
      paperWidth: 32,
    );
    const second = ReceiptTemplate(
      elements: [
        TextElement('Baris'),
        TextElement('Footer'),
      ],
      paperWidth: 48,
    );

    final encoded = TemplateJsonCodec.encode([
      _record('Default', first),
      _record('Custom', second),
    ]);

    final parsed = TemplateJsonCodec.parse(encoded);
    expect(parsed.fatalError, isNull);
    expect(parsed.errors, isEmpty);
    expect(parsed.entries.map((entry) => entry.name), ['Default', 'Custom']);
    expect(jsonEncode(parsed.entries[0].template.toJson()),
        jsonEncode(first.toJson()));
    expect(jsonEncode(parsed.entries[1].template.toJson()),
        jsonEncode(second.toJson()));
  });

  test('nama file memakai format template_struk_YYYYMMDD_HHmmss.json', () {
    expect(
      templateExportFileName(DateTime(2026, 12, 15, 7, 8, 9)),
      'template_struk_20261215_070809.json',
    );
  });

  test('impor valid menambahkan semua template sebagai non-aktif', () async {
    final repository = FakeTemplateRepository();
    final json = TemplateJsonCodec.encode([
      _record('Imported A', const ReceiptTemplate(elements: [TextElement('A')])),
      _record('Imported B', const ReceiptTemplate(elements: [TextElement('B')])),
    ]);

    final summary = await TemplateImporter(repository).importText(json);

    expect(summary.importedNames, ['Imported A', 'Imported B']);
    expect(summary.skipped, isEmpty);
    expect(repository.templates, hasLength(2));
    expect(repository.templates.every((template) => !template.isActive), isTrue);
  });

  test('impor JSON rusak tidak menambahkan template', () async {
    final repository = FakeTemplateRepository();

    await expectLater(
      TemplateImporter(repository).importText('{"not":"an array"}'),
      throwsFormatException,
    );
    expect(repository.templates, isEmpty);
  });

  test('item rusak ditolak tapi template valid tetap diimpor', () async {
    final repository = FakeTemplateRepository();
    const json = '''
      [
        {"name": "Good", "template": {"paperWidth": 32, "elements": [
          {"type": "text", "content": "Hello"}
        ]}},
        {"name": "Bad", "template": {"paperWidth": 32, "elements": "not-a-list"}}
      ]
    ''';

    final summary = await TemplateImporter(repository).importText(json);

    expect(summary.importedNames, ['Good']);
    expect(summary.skipped, isNotEmpty);
    expect(repository.templates, hasLength(1));
  });

  test('nama bentrok mendapat akhiran otomatis', () async {
    final repository = FakeTemplateRepository()
      ..templates.add(
        _record('Existing', const ReceiptTemplate(elements: [TextElement('Old')])),
      );

    final json = TemplateJsonCodec.encode([
      _record('New', const ReceiptTemplate(elements: [TextElement('One')])),
      _record('New', const ReceiptTemplate(elements: [TextElement('Two')])),
    ]);

    final summary = await TemplateImporter(repository).importText(json);

    expect(summary.importedNames, ['New', 'New (Imported)']);
    expect(
      repository.templates.map((template) => template.name).toList(),
      contains('Existing'),
    );
  });
}