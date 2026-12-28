import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:struk_bensin_eceran/models/receipt.dart';
import 'package:struk_bensin_eceran/models/receipt_template.dart';
import 'package:struk_bensin_eceran/models/template_editor_state.dart';
import 'package:struk_bensin_eceran/services/receipt_builder.dart';
import 'package:struk_bensin_eceran/services/store_logo_store.dart';
import 'package:struk_bensin_eceran/services/template_parser.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() {
    // Tidak ada plugin yang perlu diinisialisasi untuk test unit di sini.
  });

  test('StoreLogoElement menyimpan width/align dan round-trip JSON', () {
    const element = StoreLogoElement(
      width: 240,
      align: ReceiptAlign.right,
    );
    final json = element.toJson();

    expect(json['type'], 'store_logo');
    expect(json['width'], 240);
    expect(json['align'], 'right');

    final decoded = ReceiptTemplate.fromJson({
      'paperWidth': 32,
      'elements': [json],
    });

    final restored = decoded.elements.single;
    expect(restored, isA<StoreLogoElement>());
    expect((restored as StoreLogoElement).width, 240);
    expect(restored.align, ReceiptAlign.right);
  });

  test('TemplateEditorState bisa menambahkan elemen Logo Toko', () {
    final state = TemplateEditorState(
      activeTemplateId: 1,
      template: const ReceiptTemplate(elements: []),
    );

    expect(state.addElement(TemplateElementType.storeLogo), isTrue);
    final element = state.elements.last;
    expect(element, isA<StoreLogoElement>());
    expect((element as StoreLogoElement).width, isNull);
  });

  test('Parser store_logo memunculkan ImageOp bila file logo ada', () async {
    final directory = await Directory.systemTemp.createTemp('store_logo_');
    addTearDown(() => directory.delete(recursive: true));
    final logo = File(p.join(directory.path, 'logo.png'));
    await logo.writeAsBytes(img.encodePng(img.Image(width: 120, height: 80)));

    const template = ReceiptTemplate(
      elements: [
        TextElement('HEADER'),
        StoreLogoElement(width: 200, align: ReceiptAlign.center),
      ],
    );

    final ops = const TemplateParser().parse(
      template,
      const {},
      storeLogoPath: logo.path,
    );

    final images = ops.whereType<ImageOp>().toList();
    expect(images, hasLength(1));
    expect(images.single.path, logo.path);
    expect(images.single.width, 200);
    expect(images.single.align, ReceiptAlign.center);
  });

  test('Parser store_logo dilewati bila path null atau file tidak ada', () {
    const template = ReceiptTemplate(
      elements: [
        TextElement('HEADER'),
        StoreLogoElement(width: 200),
      ],
    );

    expect(
      const TemplateParser().parse(template, const {}).whereType<ImageOp>(),
      isEmpty,
    );
    expect(
      const TemplateParser()
          .parse(template, const {}, storeLogoPath: '/path/tidak/ada.png')
          .whereType<ImageOp>(),
      isEmpty,
    );
  });

  test('Parser tetap mendukung image custom path dan tidak gagal campur', () async {
    final directory = await Directory.systemTemp.createTemp('store_logo_');
    addTearDown(() => directory.delete(recursive: true));
    final logo = File(p.join(directory.path, 'logo.png'));
    await logo.writeAsBytes(img.encodePng(img.Image(width: 120, height: 80)));

    final template = ReceiptTemplate(
      elements: [
        ImageElement(logo.path, width: 120),
        const StoreLogoElement(width: 180),
      ],
    );

    final ops = const TemplateParser().parse(
      template,
      const {},
      storeLogoPath: logo.path,
    );
    expect(ops.whereType<ImageOp>(), hasLength(2));

    final tanpaLogo = const TemplateParser().parse(template, const {});
    expect(tanpaLogo.whereType<ImageOp>(), hasLength(1));
    expect((tanpaLogo.whereType<ImageOp>().single).path, logo.path);
  });

  test('Renderer menghasilkan gambar untuk elemen store_logo', () async {
    final directory = await Directory.systemTemp.createTemp('store_logo_render_');
    addTearDown(() => directory.delete(recursive: true));
    final logo = File(p.join(directory.path, 'logo.png'));
    await logo.writeAsBytes(img.encodePng(img.Image(width: 120, height: 80)));

    final receipt = Receipt(
      id: null,
      receiptNo: '000001',
      storeName: 'SPBU TEST',
      storeAddress: 'Jl. Test 1',
      storePhone: '081234567890',
      createdAt: DateTime(2026, 1, 1, 9),
      pumpNo: '01',
      grade: 'PERTALITE',
      volume: 2,
      unitPrice: 10000,
      amount: 20000,
      vehicleNo: '',
    );

    const template = ReceiptTemplate(
      elements: [StoreLogoElement(width: 120)],
    );
    final bytes = await ReceiptBuilder.build(
      receipt,
      template: template,
      storeLogoPath: logo.path,
    );

    expect(bytes, isNotEmpty);
  });

  test('StoreLogoStore simpan/load/hapus path dan file', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final directory = await Directory.systemTemp.createTemp('store_logo_store_');
    addTearDown(() => directory.delete(recursive: true));
    final logo = File(p.join(directory.path, 'logo.png'));
    await logo.writeAsBytes(img.encodePng(img.Image(width: 64, height: 64)));

    const store = SharedPreferencesStoreLogoStore();
    await store.save(logo.path);
    expect(await store.load(), logo.path);

    await store.clear();
    expect(await store.load(), isNull);
    expect(await logo.exists(), isFalse);
  });
}