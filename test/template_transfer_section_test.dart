import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:struk_bensin_eceran/models/receipt_template.dart';
import 'package:struk_bensin_eceran/services/receipt_template_repository.dart';
import 'package:struk_bensin_eceran/services/template_json.dart';
import 'package:struk_bensin_eceran/widgets/template_transfer_section.dart';

class FakeTemplateRepository implements TemplateRepository {
  final List<ReceiptTemplateRecord> templates = <ReceiptTemplateRecord>[];
  int _nextId = 1;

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

void main() {
  testWidgets('Impor Template memvalidasi JSON dan menyimpan non-aktif', (
    tester,
  ) async {
    final repository = FakeTemplateRepository();

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TemplateTransferSection(
            repositoryFactory: () async => repository,
          ),
        ),
      ),
    );

    await tester.tap(find.text('Impor Template'));
    await tester.pumpAndSettle();

    final json = TemplateJsonCodec.encode([
      ReceiptTemplateRecord(
        id: 10,
        name: 'Imported',
        template: const ReceiptTemplate(
          elements: [TextElement('Hello')],
        ),
        isActive: false,
        createdAt: DateTime.utc(2026, 1, 1),
        updatedAt: DateTime.utc(2026, 1, 1),
      ),
    ]);

    await tester.enterText(find.byType(TextField), json);
    await tester.tap(find.widgetWithText(FilledButton, 'Impor'));
    await tester.pumpAndSettle();

    expect(repository.templates, hasLength(1));
    expect(repository.templates.single.name, 'Imported');
    expect(repository.templates.single.isActive, isFalse);
  });
}