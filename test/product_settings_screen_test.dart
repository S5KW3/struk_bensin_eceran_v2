import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:struk_bensin_eceran/models/product.dart';
import 'package:struk_bensin_eceran/screens/product_settings_screen.dart';
import 'package:struk_bensin_eceran/services/product_repository.dart';

class FakeProductDataSource implements ProductDataSource {
  FakeProductDataSource(List<Product> initial)
        : items = List<Product>.from(initial);

  final List<Product> items;
  int _nextId = 1;
  int insertCalls = 0;
  int updateCalls = 0;
  int deleteCalls = 0;
  int setActiveCalls = 0;

  @override
  Future<List<Product>> getAllProducts() async => List<Product>.unmodifiable(items);

  @override
  Future<int> insertProduct(Product product) async {
    insertCalls++;
    final id = _nextId++;
    items.add(product.copyWith(id: id, sortOrder: items.length));
    return id;
  }

  @override
  Future<void> updateProduct(Product product) async {
    updateCalls++;
    final index = items.indexWhere((item) => item.id == product.id);
    if (index == -1) throw StateError('Product tidak ditemukan: ${product.id}');
    final old = items[index];
    items[index] = product.copyWith(
      id: old.id,
      createdAt: old.createdAt,
      updatedAt: DateTime.now(),
    );
  }

  @override
    Future<void> deleteProduct(int id) async {
        deleteCalls++;
      items.removeWhere((product) => product.id == id);
    }

  @override
  Future<void> setProductActive(int id, bool active) async {
    setActiveCalls++;
    final index = items.indexWhere((product) => product.id == id);
    if (index == -1) throw StateError('Product tidak ditemukan: $id');
    items[index] = items[index].copyWith(
      isActive: active,
      updatedAt: DateTime.now(),
    );
  }
}

void main() {
  testWidgets('CRUD produk: edit, tambah, hapus, dan toggle aktif', (tester) async {
    final fake = FakeProductDataSource([
      Product(id: 1, name: 'Pertalite', price: 10000, unit: 'L'),
      Product(id: 2, name: 'Solar', price: 13000, unit: 'L'),
    ]);

    await tester.pumpWidget(
      MaterialApp(home: ProductSettingsScreen(dataSource: fake)),
    );
    await tester.pumpAndSettle();

    expect(find.text('Pertalite'), findsOneWidget);
    expect(find.text('Solar'), findsOneWidget);
    expect(find.byKey(const Key('edit-product')), findsNWidgets(2));
    expect(find.byKey(const Key('delete-product')), findsNWidgets(2));

    await tester.tap(find.byKey(const Key('edit-product')).first);
    await tester.pumpAndSettle();
    expect(find.text('Edit Produk'), findsOneWidget);
    final fields = find.byType(TextFormField);
    expect(fields, findsNWidgets(4));
    await tester.enterText(fields.at(0), 'Pertalite Premium');
    await tester.enterText(fields.at(1), '12500');
    await tester.enterText(fields.at(2), 'L');
    await tester.enterText(fields.at(3), 'Bensin');
    await tester.tap(find.widgetWithText(FilledButton, 'Simpan'));
    await tester.pumpAndSettle();

    expect(fake.updateCalls, 1);
    expect(fake.items.first.category, 'Bensin');
    expect(find.text('Pertalite Premium'), findsOneWidget);
    expect(find.text('Pertalite'), findsNothing);

    await tester.tap(find.byKey(const Key('add-product')));
    await tester.pumpAndSettle();
    expect(find.text('Tambah Produk'), findsOneWidget);
    final addFields = find.byType(TextFormField);
    expect(addFields, findsNWidgets(4));
    expect(
      tester.widget<TextFormField>(addFields.at(0)).controller?.text,
      isEmpty,
    );
    await tester.tap(find.widgetWithText(FilledButton, 'Simpan'));
    await tester.pumpAndSettle();
    expect(find.text('Nama produk wajib diisi'), findsOneWidget);

    await tester.enterText(addFields.at(0), 'Bensin Solar');
    await tester.enterText(addFields.at(1), '25000');
    await tester.enterText(addFields.at(2), 'L');
    await tester.enterText(addFields.at(3), 'Aditif');
    final dialogSwitch = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.byType(Switch),
    );
    await tester.ensureVisible(dialogSwitch);
    await tester.pumpAndSettle();
    await tester.tap(dialogSwitch);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Simpan'));
    await tester.pumpAndSettle();

    expect(fake.insertCalls, 1);
    expect(fake.items.last.category, 'Aditif');
    expect(fake.items.last.isFavorite, isTrue);
    expect(find.text('Bensin Solar'), findsOneWidget);

    await tester.tap(find.byKey(const Key('delete-product')).first);
            await tester.pumpAndSettle();
            expect(find.text('Hapus Produk?'), findsOneWidget);
            await tester.tap(find.widgetWithText(TextButton, 'Batal'));
            await tester.pumpAndSettle();
            expect(find.text('Pertalite Premium'), findsOneWidget);

            final switches = find.byType(Switch);
            expect(switches, findsNWidgets(3));
            await tester.tap(switches.first);
            await tester.pumpAndSettle();
            expect(fake.setActiveCalls, 1);
            expect(find.text('Nonaktif'), findsOneWidget);
          });

      testWidgets('hapus produk memanggil dataSource.deleteProduct', (tester) async {
        final fake = FakeProductDataSource([
          Product(id: 1, name: 'Pertalite', price: 10000, unit: 'L'),
          Product(id: 2, name: 'Solar', price: 13000, unit: 'L'),
        ]);

        await tester.pumpWidget(
          MaterialApp(home: ProductSettingsScreen(dataSource: fake)),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('delete-product')).first);
            await tester.pumpAndSettle();
            expect(find.text('Hapus Produk?'), findsOneWidget);
            await tester.tap(find.text('Hapus').last);
            await tester.pumpAndSettle();

            expect(fake.deleteCalls, 1);
        expect(find.text('Pertalite'), findsNothing);
        expect(find.text('Solar'), findsOneWidget);
      });

      testWidgets('bintang favorit di daftar produk tersimpan dan diperbarui',
          (tester) async {
        final fake = FakeProductDataSource([
          Product(id: 1, name: 'Pertalite', price: 10000, unit: 'L'),
        ]);

        await tester.pumpWidget(
          MaterialApp(home: ProductSettingsScreen(dataSource: fake)),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byTooltip('Favoritkan'));
        await tester.pumpAndSettle();

        expect(fake.items.first.isFavorite, isTrue);
        expect(find.byIcon(Icons.star), findsOneWidget);
      });

      testWidgets('form edit produk lama bisa mengisi kategori dan favorit',
          (tester) async {
        final fake = FakeProductDataSource([
          Product(id: 1, name: 'Pertalite', price: 10000, unit: 'L'),
        ]);

        await tester.pumpWidget(
          MaterialApp(home: ProductSettingsScreen(dataSource: fake)),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('edit-product')));
        await tester.pumpAndSettle();

        final fields = find.byType(TextFormField);
        expect(fields, findsNWidgets(4));
        expect(
          tester.widget<TextFormField>(fields.at(3)).controller?.text,
          isEmpty,
        );
        expect(find.byType(SwitchListTile), findsOneWidget);
        final favoriteSwitch = tester.widget<SwitchListTile>(
          find.byType(SwitchListTile),
        );
        expect(favoriteSwitch.value, isFalse);

        await tester.enterText(fields.at(3), 'Bensin');
        final dialogSwitch = find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(Switch),
        );
        await tester.ensureVisible(dialogSwitch);
        await tester.pumpAndSettle();
        await tester.tap(dialogSwitch);
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(FilledButton, 'Simpan'));
        await tester.pumpAndSettle();

        expect(fake.items.first.category, 'Bensin');
        expect(fake.items.first.isFavorite, isTrue);
      });
    }
