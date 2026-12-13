import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:struk_bensin_eceran/models/receipt_template.dart';
import 'package:struk_bensin_eceran/screens/preview_screen.dart';

void main() {
  testWidgets('Preview menampilkan gambar asli', (tester) async {
    final directory = await Directory.systemTemp.createTemp('preview_image_');
    addTearDown(() => directory.delete(recursive: true));

    final image = File('${directory.path}/logo.png')
      ..writeAsBytesSync(
        base64Decode(
          'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=',
        ),
      );

    await tester.pumpWidget(
      MaterialApp(
        home: PreviewScreen(
          template: ReceiptTemplate(
            elements: [
              ImageElement(
                image.path,
                width: 120,
                align: ReceiptAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(find.byType(Image), findsOneWidget);
    expect(find.textContaining('[Gambar'), findsNothing);
  });
}