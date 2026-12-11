import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:struk_bensin_eceran/models/receipt_template.dart';
import 'package:struk_bensin_eceran/services/receipt_template_repository.dart';

import 'database_test_utils.dart';

void main() {
  setUpAll(sqfliteFfiInit);

  late Directory directory;
  late Database db;
  late ReceiptTemplateRepository repository;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('receipt_repository_');
    addTearDown(() => directory.delete(recursive: true));

    db = await openV2Database(directory.path);
    addTearDown(() => db.close());
    repository = ReceiptTemplateRepository(db);
  });

  test('getActiveTemplate null saat kosong', () async {
    expect(await repository.getActiveTemplate(), isNull);
  });

  test('insertTemplate menambahkan template nonaktif dan mem-parse JSON', () async {
    final id = await repository.insertTemplate(
      'Toko Lama',
      _template('{{storeName}}'),
    );

    expect(id, greaterThan(0));
    final all = await repository.getAllTemplates();
    expect(all, hasLength(1));
    expect(all.single.id, id);
    expect(all.single.name, 'Toko Lama');
    expect(all.single.isActive, isFalse);
    expect(all.single.template.paperWidth, 32);
    expect(all.single.template.elements, hasLength(1));
    expect(all.single.template.elements.single.content, '{{storeName}}');
    expect(all.single.createdAt, isNotNull);
    expect(all.single.updatedAt, isNotNull);
  });

  test('insertTemplate memotong nama dan menolak nama kosong', () async {
    final id = await repository.insertTemplate('  Toko  ', _template('x'));

    expect(id, greaterThan(0));
    expect((await repository.getAllTemplates()).single.name, 'Toko');

    await expectLater(
      repository.insertTemplate('   ', _template('x')),
      throwsFormatException,
    );
    expect(await repository.getAllTemplates(), hasLength(1));
  });

  test('setActiveTemplate hanya menyisakan satu template aktif', () async {
    final a = await repository.insertTemplate('A', _template('A'));
    final b = await repository.insertTemplate('B', _template('B'));

    await repository.setActiveTemplate(a);
    expect((await repository.getActiveTemplate())?.elements.single.content, 'A');
    expect(
      (await repository.getAllTemplates()).where((template) => template.isActive).single.id,
      a,
    );

    await repository.setActiveTemplate(b);
    expect((await repository.getActiveTemplate())?.elements.single.content, 'B');

    final active = await repository.getAllTemplates();
    expect(active.where((template) => template.isActive).toList(), hasLength(1));
    expect(active.where((template) => template.isActive).single.id, b);
  });

  test('setActiveTemplate menolak id yang tidak ada', () async {
    final a = await repository.insertTemplate('A', _template('A'));
    await repository.setActiveTemplate(a);

    await expectLater(repository.setActiveTemplate(999), throwsStateError);
    expect((await repository.getActiveTemplate())?.elements.single.content, 'A');
  });

  test('deleteTemplate menolak template aktif', () async {
    final id = await repository.insertTemplate('Aktif', _template('A'));
    await repository.setActiveTemplate(id);

    await expectLater(repository.deleteTemplate(id), throwsStateError);
    expect(await repository.getAllTemplates(), hasLength(1));
    expect((await repository.getActiveTemplate())?.elements.single.content, 'A');
  });

  test('deleteTemplate boleh menghapus template nonaktif', () async {
    final a = await repository.insertTemplate('A', _template('A'));
    final b = await repository.insertTemplate('B', _template('B'));
    await repository.setActiveTemplate(b);

    await repository.deleteTemplate(a);

    final remaining = await repository.getAllTemplates();
    expect(remaining, hasLength(1));
    expect(remaining.single.id, b);
  });

  test('deleteTemplate menolak id yang tidak ada', () async {
    await expectLater(repository.deleteTemplate(999), throwsStateError);
  });
}

ReceiptTemplate _template(String content) {
  return ReceiptTemplate(elements: [TextElement(content)]);
}