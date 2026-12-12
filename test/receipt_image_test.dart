import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:struk_bensin_eceran/models/receipt_template.dart';
import 'package:struk_bensin_eceran/services/receipt_renderer.dart';
import 'package:struk_bensin_eceran/services/template_parser.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final tempDir = Directory.systemTemp.createTempSync('struk_image_test_');
  tearDownAll(() {
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  test('lebar gambar dibatasi maksimum 384 px', () {
    expect(ReceiptRenderer.targetImageWidth(null, 1000), 384);
    expect(ReceiptRenderer.targetImageWidth(200, 1000), 200);
    expect(ReceiptRenderer.targetImageWidth(0, 1000), 1);
  });

  test('renderer image membaca file, resize, dan menghasilkan bytes', () async {
    final file = File('${tempDir.path}/logo.png');
    await file.writeAsBytes(img.encodePng(img.Image(width: 800, height: 200)));

    final template = ReceiptTemplate(
      elements: [ImageElement(file.path, width: 800)],
    );
    final ops = const TemplateParser().parse(template, {});
    final bytes = await const ReceiptRenderer().render(ops, paperWidth: 32);

    expect(bytes, isNotEmpty);
  });

  test('renderer image dengan path hilang menampilkan FormatException', () async {
    final template = ReceiptTemplate(
      elements: [ImageElement('${tempDir.path}/missing.png')],
    );
    final ops = const TemplateParser().parse(template, {});

    await expectLater(
      const ReceiptRenderer().render(ops),
      throwsFormatException,
    );
  });
}